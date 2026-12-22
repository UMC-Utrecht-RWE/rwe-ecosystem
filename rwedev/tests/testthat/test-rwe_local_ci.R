# A minimal package folder; `ci` is written as its .github/workflows/ci.yaml.
local_pkg <- function(ci = NULL, env = parent.frame()) {
  path <- withr::local_tempdir(.local_envir = env)
  writeLines(
    c("Package: tinypkg", "Version: 0.0.1"),
    file.path(path, "DESCRIPTION")
  )
  dir.create(file.path(path, "R"))
  if (!is.null(ci)) {
    dir.create(file.path(path, ".github", "workflows"), recursive = TRUE)
    writeLines(ci, file.path(path, ".github", "workflows", "ci.yaml"))
  }
  path
}

defaults <- list(threshold = 85, error_on = "warning")

# read_ci_settings() ----------------------------------------------------------

test_that("read_ci_settings() uses the shared workflows' defaults", {
  expect_identical(read_ci_settings(local_pkg()), defaults)
  expect_identical(read_ci_settings(local_pkg(ci = "jobs: {}")), defaults)
})

test_that("read_ci_settings() reads the package's inputs from ci.yaml", {
  ci <- c(
    "on: push",
    "jobs:",
    "  my-check:",
    "    uses: UMC-Utrecht-RWE/rwe-ecosystem/.github/workflows/r_cmd_check.yaml@v2",
    "    with:",
    "      error-on: '\"error\"'",
    "  coverage:",
    "    uses: UMC-Utrecht-RWE/rwe-ecosystem/.github/workflows/test_coverage.yaml@v2",
    "    with:",
    "      threshold: 95",
    "  local:",
    "    runs-on: ubuntu-latest"
  )
  expect_identical(
    read_ci_settings(local_pkg(ci = ci)),
    list(threshold = 95, error_on = "error")
  )
})

# air_toml --------------------------------------------------------------------

test_that("ci_air_toml() compares air.toml with the managed copy", {
  local_fake_download(local_fake_kit_tarball())
  path <- local_pkg()

  expect_identical(ci_air_toml(path)$status, "fail")
  expect_match(ci_air_toml(path)$detail, "missing")

  writeLines("[format]", file.path(path, "air.toml"))
  expect_identical(ci_air_toml(path)$status, "pass")

  # Windows line endings don't count, as in CI
  writeBin(charToRaw("[format]\r\n"), file.path(path, "air.toml"))
  expect_identical(ci_air_toml(path)$status, "pass")

  writeLines(c("[format]", "line-width = 100"), file.path(path, "air.toml"))
  expect_identical(ci_air_toml(path)$status, "fail")
  expect_match(ci_air_toml(path)$detail, "differs from rwe-ecosystem at v2")
})

# air_format ------------------------------------------------------------------

test_that("ci_air_format() is skipped without Air", {
  local_mocked_bindings(find_air = function() NULL)

  res <- ci_air_format(local_pkg())

  expect_identical(res$status, "skip")
  expect_match(res$detail, "Air not found")
})

test_that("ci_air_format() passes or lists the files to reformat", {
  status <- 0L
  local_mocked_bindings(
    find_air = function() "air",
    run_air = function(air, args) {
      if (identical(args, "--version")) {
        return("air 0.13.0")
      }
      structure("R/a.R", status = if (status) status)
    }
  )
  path <- local_pkg()

  expect_identical(ci_air_format(path)$status, "pass")
  expect_match(ci_air_format(path)$detail, "air 0.13.0")

  status <- 1L
  res <- ci_air_format(path)
  expect_identical(res$status, "fail")
  expect_identical(res$report, structure("R/a.R", status = 1L))
})

test_that("run_air() runs Air and returns its output", {
  air <- find_air()
  skip_if(is.null(air), "Air is not installed")

  expect_match(run_air(air, "--version")[1], "^air ")
})

# lint ------------------------------------------------------------------------

test_that("ci_lint() passes a clean package and lists lints", {
  path <- local_pkg()
  writeLines("f <- function(x) x", file.path(path, "R", "f.R"))
  expect_identical(ci_lint(path)$status, "pass")

  writeLines("f = function(x) x", file.path(path, "R", "f.R"))
  res <- ci_lint(path)
  expect_identical(res$status, "fail")
  expect_identical(res$detail, "1 lint(s).")
  expect_true(any(grepl("assignment", res$report)))
})

# check -----------------------------------------------------------------------

test_that("ci_check() fails at the package's error-on level", {
  local_mocked_bindings(
    rcmdcheck = function(path, ...) {
      list(errors = character(), warnings = "W1", notes = c("N1", "N2"))
    },
    .package = "rcmdcheck"
  )
  path <- local_pkg()

  res <- ci_check(path, defaults)
  expect_identical(res$status, "fail")
  expect_identical(res$report, "W1")
  expect_match(res$detail, "0 error(s), 1 warning(s), 2 note(s)", fixed = TRUE)

  res <- ci_check(path, list(error_on = "error"))
  expect_identical(res$status, "pass")

  res <- ci_check(path, list(error_on = "note"))
  expect_identical(res$report, c("W1", "N1", "N2"))
})

# coverage --------------------------------------------------------------------

test_that("ci_coverage() compares with the threshold", {
  pct <- 90
  local_mocked_bindings(
    package_coverage = function(path, ...) "cov",
    percent_coverage = function(cov) pct,
    coverage_to_list = function(cov) {
      list(filecoverage = c("R/a.R" = 40, "R/b.R" = 100))
    },
    .package = "covr"
  )
  path <- local_pkg()

  res <- ci_coverage(path, defaults)
  expect_identical(res$status, "pass")
  expect_identical(res$detail, "90.00%; threshold 85%.")

  pct <- 70
  res <- ci_coverage(path, defaults)
  expect_identical(res$status, "fail")
  expect_identical(res$report, "R/a.R: 40.00%")

  pct <- NaN
  res <- ci_coverage(path, defaults)
  expect_identical(res$status, "pass")
  expect_match(res$detail, "no code")
})

test_that("need() names the package to install", {
  expect_silent(need("utils"))
  expect_error(
    need("notapackage.rwedev"),
    "install.packages\\(\"notapackage.rwedev\"\\)"
  )
})

# rwe_local_ci() --------------------------------------------------------------

test_that("rwe_local_ci() refuses a folder that isn't a package", {
  expect_error(rwe_local_ci(withr::local_tempdir()), "not an R package")
})

test_that("rwe_local_ci() runs every step chosen, even after a failure", {
  withr::local_options(usethis.quiet = TRUE)
  local_mocked_bindings(
    ci_air_toml = function(...) ci_result("pass", "same."),
    ci_air_format = function(...) ci_result("skip", "no Air."),
    ci_lint = function(...) stop("lintr broke"),
    ci_check = function(...) ci_result("fail", "1 warning.", "W1"),
    ci_coverage = function(...) ci_result("pass", "90%.")
  )

  res <- rwe_local_ci(local_pkg())

  expect_identical(res$step, names(ci_steps))
  expect_identical(res$status, c("pass", "skip", "fail", "fail", "pass"))
  expect_identical(res$detail[3], "lintr broke")

  res <- rwe_local_ci(local_pkg(), steps = c("coverage", "air_toml"))
  expect_identical(res$step, c("coverage", "air_toml"))
})

test_that("rwe_local_ci() reports each step and a summary", {
  withr::local_options(usethis.quiet = FALSE)
  local_mocked_bindings(
    ci_air_toml = function(...) ci_result("pass", "same."),
    ci_air_format = function(...) ci_result("skip", "no {Air}."),
    ci_lint = function(...) ci_result("fail", "1 lint(s).", "R/f.R:1:3 lint")
  )
  path <- local_pkg()

  out <- capture.output(
    msgs <- capture_messages(rwe_local_ci(path, steps = "air_toml"))
  )
  expect_true(any(grepl("All 1 check pass", msgs)))

  steps <- c("air_toml", "air_format", "lint")
  out <- capture.output(msgs <- capture_messages(rwe_local_ci(path, steps)))
  expect_true(any(grepl("no {Air}", msgs, fixed = TRUE)))
  expect_true(any(grepl("Fail: .*lint", msgs)))
  expect_true(any(grepl("Not run: .*air_format", msgs)))
  expect_identical(out, "    R/f.R:1:3 lint")
})

# find_air() ------------------------------------------------------------------

test_that("find_air() prefers Air on the PATH", {
  expect_identical(find_air(on_path = c(air = "/usr/bin/air")), "/usr/bin/air")
})

test_that("find_air() takes the newest Air from the editors' extensions", {
  home <- withr::local_tempdir()
  exe <- if (.Platform$OS.type == "windows") "air.exe" else "air"
  expect_null(find_air(on_path = "", home = home))

  add_air <- function(editor, version) {
    bin <- file.path(
      home,
      editor,
      "extensions",
      paste0("posit.air-vscode-", version, "-darwin-arm64"),
      "bundled",
      "bin"
    )
    dir.create(bin, recursive = TRUE)
    file.create(file.path(bin, exe))
    file.path(bin, exe)
  }
  add_air(".vscode", "0.9.0")
  newest <- add_air(".positron", "0.28.0")

  expect_identical(find_air(on_path = "", home = home), newest)
})

test_that("home_dir() is the user's home folder", {
  expect_true(dir.exists(home_dir()))
})
