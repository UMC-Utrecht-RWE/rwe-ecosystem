#' Run the shared CI checks before you push
#'
#' Runs, on your machine, the checks that the shared CI runs on GitHub, with
#' the same settings, so problems show up before the push:
#'
#' - `air_toml`: `air.toml` is identical to the managed copy at the
#'   standards version;
#' - `air_format`: `air format . --check` (Air from the PATH, or from the VS
#'   Code, Positron or Cursor extension);
#' - `lint`: [lintr::lint_package()] finds no lints;
#' - `check`: R CMD check with CI's arguments, failing at the package's
#'   `error-on` level (default: warnings);
#' - `coverage`: test coverage at or above the package's `threshold`
#'   (default: 85%).
#'
#' The package's own settings are read from `.github/workflows/ci.yaml`.
#' Every check runs, even after one fails. Nothing in the package is changed.
#'
#' Unlike GitHub, this runs on one machine only (CI also checks on Windows,
#' macOS, Linux and the previous R version), with the packages and the Air
#' version installed on it.
#'
#' @param path The package's folder.
#' @param steps The checks to run, by name (see above). Defaults to all.
#' @param quiet If `FALSE`, show the tools' own output, such as the progress
#'   of R CMD check.
#' @return A data frame, invisibly, with one row per check: `step`, `status`
#'   (`"pass"`, `"fail"` or `"skip"`) and `detail`.
#' @export
#' @examples
#' \dontrun{
#' rwe_local_ci()
#' rwe_local_ci(steps = c("air_format", "lint"))
#' }
rwe_local_ci <- function(path = ".", steps = names(ci_steps), quiet = TRUE) {
  steps <- match.arg(steps, names(ci_steps), several.ok = TRUE)
  if (!file.exists(file.path(path, "DESCRIPTION"))) {
    stop(sprintf("'%s' is not an R package folder.", path), call. = FALSE)
  }
  path <- normalizePath(path, winslash = "/")
  settings <- read_ci_settings(path)

  results <- lapply(steps, function(step) {
    label <- ci_steps[[step]]
    say(c(i = "{label} ..."))
    run <- get(paste0("ci_", step), mode = "function")
    res <- tryCatch(
      run(path, settings, quiet),
      error = function(e) ci_result("fail", conditionMessage(e))
    )
    report_step(label, res)
    res
  })

  out <- data.frame(
    step = steps,
    status = vapply(results, `[[`, "", "status"),
    detail = vapply(results, `[[`, "", "detail"),
    stringsAsFactors = FALSE
  )
  failed <- out$step[out$status == "fail"]
  skipped <- out$step[out$status == "skip"]
  if (length(failed) == 0L && length(skipped) == 0L) {
    say(c(v = "All {length(steps)} check{?s} pass."))
  } else {
    say(c(
      x = if (length(failed)) "Fail: {.val {failed}}.",
      "!" = if (length(skipped)) "Not run: {.val {skipped}}."
    ))
  }
  invisible(out)
}

# The checks, in the order CI's jobs report them, with their labels.
ci_steps <- c(
  air_toml = "air.toml matches rwe-ecosystem",
  air_format = "Air formatting",
  lint = "lintr",
  check = "R CMD check",
  coverage = "Test coverage"
)

ci_result <- function(status, detail, report = character()) {
  list(status = status, detail = detail, report = report)
}

report_step <- function(label, res) {
  detail <- res$detail
  mark <- c(pass = "v", fail = "x", skip = "!")[[res$status]]
  bullet <- "{label}: {detail}"
  names(bullet) <- mark
  say(bullet)
  if (res$status == "fail" && length(res$report) && !is_quiet()) {
    cat(paste0("    ", res$report), sep = "\n")
  }
}

# The package's inputs to the shared workflows, from its ci.yaml. Without an
# input, the shared workflow's default applies: 85 and "warning" at v2.
read_ci_settings <- function(path) {
  settings <- list(threshold = 85, error_on = "warning")
  file <- file.path(path, ".github", "workflows", "ci.yaml")
  if (!file.exists(file)) {
    return(settings)
  }
  jobs <- yaml::read_yaml(file)$jobs
  input <- function(workflow, name) {
    for (job in jobs) {
      uses <- if (is.null(job$uses)) "" else job$uses
      if (grepl(workflow, uses, fixed = TRUE) && !is.null(job$with[[name]])) {
        return(job$with[[name]])
      }
    }
    NULL
  }
  threshold <- input("test_coverage.yaml", "threshold")
  error_on <- input("r_cmd_check.yaml", "error-on")
  if (!is.null(threshold)) {
    settings$threshold <- as.numeric(threshold)
  }
  if (!is.null(error_on)) {
    # ci.yaml writes it as '"warning"', quotes included
    settings$error_on <- gsub("[\"']", "", error_on)
  }
  settings
}

ci_air_toml <- function(path, settings, quiet) {
  kit <- rwe_kit_files()
  managed <- kit$path[kit$kind == "managed" & kit$file == "air.toml"]
  local <- file.path(path, "air.toml")
  ref <- rwe_standards_version()
  if (!file.exists(local)) {
    return(ci_result("fail", "air.toml is missing: add the managed copy."))
  }
  if (identical(read_no_cr(local), read_no_cr(managed))) {
    ci_result("pass", sprintf("identical to rwe-ecosystem at %s.", ref))
  } else {
    msg <- "differs from rwe-ecosystem at %s: replace it with the managed copy."
    ci_result("fail", sprintf(msg, ref))
  }
}

read_no_cr <- function(file) {
  gsub("\r", "", readChar(file, file.size(file), useBytes = TRUE), fixed = TRUE)
}

ci_air_format <- function(path, settings, quiet) {
  air <- find_air()
  if (is.null(air)) {
    msg <- "Air not found. Install it: https://posit-dev.github.io/air/cli.html"
    return(ci_result("skip", msg))
  }
  version <- run_air(air, "--version")
  out <- run_air(air, c("format", shQuote(path), "--check"))
  status <- attr(out, "status")
  if (is.null(status) || status == 0L) {
    ci_result("pass", sprintf("formatted (%s).", version[1]))
  } else {
    msg <- "Air reports problems (%s); `air format .` fixes formatting."
    ci_result("fail", sprintf(msg, version[1]), out)
  }
}

# A separate function so tests can replace Air.
run_air <- function(air, args) {
  suppressWarnings(system2(air, args, stdout = TRUE, stderr = TRUE))
}

ci_lint <- function(path, settings, quiet) {
  need("lintr")
  lints <- lintr::lint_package(path)
  if (length(lints) == 0L) {
    return(ci_result("pass", "no lints."))
  }
  report <- utils::capture.output(print(lints))
  ci_result("fail", sprintf("%d lint(s).", length(lints)), report)
}

ci_check <- function(path, settings, quiet) {
  need("rcmdcheck")
  # The arguments r-lib/actions/check-r-package uses in the shared workflow
  res <- rcmdcheck::rcmdcheck(
    path,
    args = c("--no-manual", "--as-cran"),
    build_args = "--no-manual",
    error_on = "never",
    quiet = quiet
  )
  found <- list(error = res$errors, warning = res$warnings, note = res$notes)
  counts <- lengths(found)
  detail <- sprintf(
    "%d error(s), %d warning(s), %d note(s); fails at %s.",
    counts[["error"]],
    counts[["warning"]],
    counts[["note"]],
    settings$error_on
  )
  failing <- found[seq_len(match(settings$error_on, names(found)))]
  if (sum(lengths(failing)) == 0L) {
    ci_result("pass", detail)
  } else {
    ci_result("fail", detail, unlist(failing, use.names = FALSE))
  }
}

ci_coverage <- function(path, settings, quiet) {
  need("covr")
  cov <- covr::package_coverage(path, quiet = quiet)
  pct <- covr::percent_coverage(cov)
  threshold <- settings$threshold
  if (is.nan(pct)) {
    return(ci_result("pass", "no code to measure yet."))
  }
  detail <- sprintf("%.2f%%; threshold %s%%.", pct, format(threshold))
  if (pct >= threshold) {
    return(ci_result("pass", detail))
  }
  files <- covr::coverage_to_list(cov)$filecoverage
  low <- files[files < threshold]
  ci_result("fail", detail, sprintf("%s: %.2f%%", names(low), low))
}

need <- function(package) {
  if (!requireNamespace(package, quietly = TRUE)) {
    msg <- "needs the %s package: install.packages(\"%s\")."
    stop(sprintf(msg, package, package), call. = FALSE)
  }
}
