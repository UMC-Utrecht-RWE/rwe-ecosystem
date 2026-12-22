#' Bring a package up to the RWE standards
#'
#' Compares a package with the RWE starter kit at the standards version and
#' says what it would change. Nothing changes until you run it again with
#' `dry_run = FALSE`.
#'
#' For each file of the kit:
#'
#' - **missing:** added from the kit;
#' - **`air.toml` and the other managed files, when different:** replaced,
#'   since CI fails on any difference;
#' - **`.Rbuildignore` and `.gitignore`:** only the kit's missing lines are
#'   added at the end; the package's own lines stay. `^.github$` and
#'   `^\.github$` count as the same line;
#' - **other starter files that differ** (such as `ci.yaml`, `NEWS.md`,
#'   `_pkgdown.yml`): kept and listed, since packages adapt them. Compare them
#'   with the kit by hand.
#'
#' In DESCRIPTION, `Config/rwe/standards` is added when it is missing.
#' `Authors@R` (one person with role `cre`) and the licence are reported,
#' never changed.
#'
#' @param path The package's folder.
#' @param dry_run If `TRUE` (the default), only report what would change.
#' @return A data frame, invisibly, with one row per kit file and DESCRIPTION
#'   item: `file`, `action` (`"add"`, `"replace"`, `"append"`, `"set"`,
#'   `"keep"`, `"same"`, `"note"` for something to look at, or `"info"`) and
#'   `detail`.
#' @export
#' @examples
#' \dontrun{
#' use_rwe_standards() # see what would change
#' use_rwe_standards(dry_run = FALSE) # change it
#' }
use_rwe_standards <- function(path = ".", dry_run = TRUE) {
  if (!file.exists(file.path(path, "DESCRIPTION"))) {
    stop(sprintf("'%s' is not an R package folder.", path), call. = FALSE)
  }
  plan <- plan_rwe_standards(path)
  run_plan(path, plan, dry_run)

  same <- sum(vapply(
    plan,
    function(x) x$action == "same" && x$file != "DESCRIPTION",
    logical(1)
  ))
  changes <- sum(vapply(plan, is_change, logical(1)))
  if (same > 0L) {
    say(c(i = "{same} file{?s} already match{?es/} the kit."))
  }
  if (changes == 0L) {
    say(c(v = "Nothing to change."))
  } else if (dry_run) {
    say(c(
      i = "Dry run: nothing changed. To apply:
        {.code use_rwe_standards(dry_run = FALSE)}"
    ))
  }
  invisible(data.frame(
    file = vapply(plan, `[[`, "", "file"),
    action = vapply(plan, `[[`, "", "action"),
    detail = vapply(plan, `[[`, "", "detail"),
    stringsAsFactors = FALSE
  ))
}

# One planned step. `content` is what gets written: the file's text, the
# lines to append, or the field's value.
plan_item <- function(file, action, detail, content = NULL) {
  list(file = file, action = action, detail = detail, content = content)
}

is_change <- function(item) {
  item$action %in% c("add", "replace", "append", "set")
}

plan_rwe_standards <- function(path) {
  package <- desc::desc_get_field("Package", file = path)
  kit <- rwe_kit_files()
  files <- lapply(seq_len(nrow(kit)), function(i) {
    plan_kit_file(path, kit$file[i], kit$kind[i], kit$path[i], package)
  })
  c(files, plan_description(path))
}

# Files whose missing lines are added, rather than the file being kept.
line_files <- c(".Rbuildignore", ".gitignore")

plan_kit_file <- function(path, file, kind, source, package) {
  text <- kit_text(source, kind, package)
  target <- file.path(path, file)
  if (!file.exists(target)) {
    return(plan_item(file, "add", "missing.", text))
  }
  local <- read_no_cr(target)
  if (identical(local, gsub("\r", "", text, fixed = TRUE))) {
    return(plan_item(file, "same", "matches the kit."))
  }
  if (kind == "managed") {
    return(plan_item(file, "replace", "differs from the managed copy.", text))
  }
  if (file %in% line_files) {
    lines <- missing_lines(local, text)
    if (length(lines) == 0L) {
      return(plan_item(file, "same", "has every line of the kit."))
    }
    detail <- sprintf("missing: %s.", paste(lines, collapse = " "))
    return(plan_item(file, "append", detail, lines))
  }
  plan_item(file, "keep", "differs from the kit; kept.")
}

# The kit's lines (not comments or blank lines) the package doesn't have.
# Backslashes are ignored, so ^.github$ and ^\.github$ count as the same.
missing_lines <- function(local, kit) {
  split <- function(text) trimws(strsplit(text, "\n", fixed = TRUE)[[1]])
  same_form <- function(x) gsub("\\", "", x, fixed = TRUE)
  wanted <- split(kit)
  wanted <- wanted[nzchar(wanted) & !startsWith(wanted, "#")]
  wanted[!same_form(wanted) %in% same_form(split(local))]
}

plan_description <- function(path) {
  field <- "Config/rwe/standards"
  want <- rwe_standards_version()
  have <- desc::desc_get_field(field, default = NA, file = path)
  standards <- if (is.na(have)) {
    plan_item("DESCRIPTION", "set", sprintf("%s: %s.", field, want), want)
  } else if (have == want) {
    plan_item("DESCRIPTION", "same", sprintf("%s: %s.", field, want))
  } else {
    msg <- "%s is %s; rwedev implements %s. Moving to %s is a migration."
    plan_item("DESCRIPTION", "note", sprintf(msg, field, have, want, want))
  }

  authors <- tryCatch(desc::desc_get_authors(file = path), error = function(e) {
    NULL
  })
  n_cre <- sum(vapply(
    seq_along(authors),
    function(i) "cre" %in% authors[[i]]$role,
    logical(1)
  ))
  cre <- if (is.null(authors)) {
    msg <- paste(
      "no Authors@R field; the standards ask for one,",
      "with one person as 'cre'."
    )
    plan_item("DESCRIPTION", "note", msg)
  } else if (n_cre != 1L) {
    msg <- "%d people have role 'cre' in Authors@R; the standards ask for one."
    plan_item("DESCRIPTION", "note", sprintf(msg, n_cre))
  }

  license <- desc::desc_get_field("License", default = "none", file = path)
  msg <- "licence: %s (not checked yet)."
  licence <- plan_item("DESCRIPTION", "info", sprintf(msg, license))

  Filter(Negate(is.null), list(standards, cre, licence))
}

# Reports each item and, unless `dry_run`, makes the change.
run_plan <- function(path, plan, dry_run) {
  for (item in plan) {
    if (!dry_run && is_change(item)) {
      apply_item(path, item)
    }
    # Used by the messages below
    file <- item$file
    detail <- item$detail
    n <- length(item$content)
    text <- switch(
      item$action,
      add = c("*" = "Would add {.path {file}}.", v = "Writing {.path {file}}."),
      replace = c(
        "*" = "Would replace {.path {file}} with the managed copy.",
        v = "Replacing {.path {file}} with the managed copy."
      ),
      append = c(
        "*" = "Would add {n} line{?s} to {.path {file}}:
          {.val {item$content}}.",
        v = "Adding {n} line{?s} to {.path {file}}: {.val {item$content}}."
      ),
      set = c(
        "*" = "Would set {.field Config/rwe/standards} to {.val {item$content}}
          in {.path {file}}.",
        v = "Setting {.field Config/rwe/standards} to {.val {item$content}}
          in {.path {file}}."
      ),
      keep = c(
        i = "{.path {file}} differs from the kit: kept, compare by hand."
      ),
      note = c("!" = "{.path {file}}: {detail}"),
      info = c(i = "{.path {file}}: {detail}"),
      same = NULL
    )
    if (length(text) == 2L) {
      text <- text[if (dry_run) 1L else 2L]
    }
    if (length(text)) {
      say(text)
    }
  }
}

apply_item <- function(path, item) {
  target <- file.path(path, item$file)
  switch(
    item$action,
    add = ,
    replace = {
      dir.create(dirname(target), recursive = TRUE, showWarnings = FALSE)
      writeChar(item$content, target, eos = NULL, useBytes = TRUE)
    },
    append = {
      old <- readChar(target, file.size(target), useBytes = TRUE)
      start <- if (nzchar(old) && !endsWith(old, "\n")) "\n" else ""
      header <- sprintf(
        "# Added by rwedev::use_rwe_standards() (RWE standards %s)",
        rwe_standards_version()
      )
      new <- paste0(start, paste0(c(header, item$content), "\n", collapse = ""))
      cat(new, file = target, append = TRUE)
    },
    set = desc::desc_set("Config/rwe/standards" = item$content, file = path)
  )
}
