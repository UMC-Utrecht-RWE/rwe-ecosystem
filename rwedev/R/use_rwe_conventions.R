#' Give AI coding tools the RWE norms
#'
#' Writes the "Summary of the norms" from the private UMC-Documentation
#' repository into `AGENTS.md`, the instructions file AI coding tools (Codex,
#' Copilot, Cursor and others) read, and creates a `CLAUDE.md` holding
#' `@AGENTS.md` for Claude Code if there is none. Run it again to update the
#' copy.
#'
#' The summary is private and most of our repositories are public, so the
#' copy must never be committed: rwedev hides `AGENTS.md` (and a `CLAUDE.md`
#' it creates) from git in `.git/info/exclude`, which applies to this clone
#' only and changes no shared file. In a package, both are also listed in
#' `.Rbuildignore`.
#'
#' The summary covers packages and study projects. A package gets it without
#' the study folder structure (the repo_template section); a study gets the
#' whole page. A line on top says which kind of repository it is.
#'
#' Reading UMC-Documentation needs a GitHub login with access to it (see
#' [gh::gh_whoami()]). Without access, nothing is written and rwedev says so.
#' An `AGENTS.md` that rwedev didn't write is never changed.
#'
#' @param path The repository's folder.
#' @param kind `"package"`, `"study"`, or `"auto"` (the default): a package if
#'   there is a DESCRIPTION file, a study if there is a `transformations/`
#'   folder.
#' @return `TRUE`, invisibly, if `AGENTS.md` was written; otherwise `FALSE`.
#' @export
#' @examples
#' \dontrun{
#' use_rwe_conventions()
#' }
use_rwe_conventions <- function(
  path = ".",
  kind = c("auto", "package", "study")
) {
  kind <- repo_kind(path, match.arg(kind))
  agents <- file.path(path, "AGENTS.md")
  if (file.exists(agents) && !written_by_rwedev(agents)) {
    say(c(
      x = "{.path AGENTS.md} exists and wasn't written by rwedev: left alone.",
      i = "Rename it, or merge it into the copy rwedev writes."
    ))
    return(invisible(FALSE))
  }
  if (is_tracked(path, "AGENTS.md")) {
    stop(
      "AGENTS.md is committed in git, but it holds the private norms. ",
      "Remove it from git first: git rm --cached AGENTS.md",
      call. = FALSE
    )
  }
  summary <- fetch_norms()
  if (is.null(summary)) {
    return(invisible(FALSE))
  }

  parts <- drop_sections(summary, skip_sections[[kind]])
  writeChar(norms_header(kind, parts), agents, eos = NULL, useBytes = TRUE)
  say(c(v = "Writing {.path AGENTS.md}: the RWE norms for a {kind}."))
  for (pattern in parts$missing) {
    say(c(
      "!" = "The summary has no section {.val {pattern}} any more:
        installed it whole."
    ))
  }
  version <- norms_version(summary)
  if (!is.na(version) && version != rwe_standards_version()) {
    say(c(
      "!" = "The summary describes standards {.val {version}};
        rwedev implements {.val {rwe_standards_version()}}."
    ))
  }

  claude <- file.path(path, "CLAUDE.md")
  created_claude <- !file.exists(claude)
  if (created_claude) {
    writeLines("@AGENTS.md", claude)
    say(c(v = "Writing {.path CLAUDE.md}: {.code @AGENTS.md}."))
  } else if (!any(trimws(readLines(claude, warn = FALSE)) == "@AGENTS.md")) {
    say(c(
      i = "Add the line {.code @AGENTS.md} to {.path CLAUDE.md}, so Claude Code
        reads the norms."
    ))
  }

  hide_from_git(path, c("/AGENTS.md", if (created_claude) "/CLAUDE.md"))
  if (kind == "package") {
    add_lines(
      file.path(path, ".Rbuildignore"),
      c("^AGENTS\\.md$", "^CLAUDE\\.md$")
    )
  }
  invisible(TRUE)
}

# Where the summary lives.
norms_source <- list(
  owner = "UMC-Utrecht-RWE",
  repo = "UMC-Documentation",
  path = paste0(
    "Common Norms for Scripting and Versioning control/",
    "Summary of the norms.md"
  ),
  ref = "main"
)

# Sections of the summary a kind of repository doesn't get, by a piece of
# their "## " heading. Studies get the whole page.
skip_sections <- list(package = "repo_template", study = character())

# The first line of every AGENTS.md rwedev writes.
norms_marker <- "<!-- Written by rwedev::use_rwe_conventions()"

repo_kind <- function(path, kind) {
  if (kind != "auto") {
    return(kind)
  }
  if (file.exists(file.path(path, "DESCRIPTION"))) {
    return("package")
  }
  if (dir.exists(file.path(path, "transformations"))) {
    return("study")
  }
  msg <- paste0(
    "Can't tell whether '%s' is a package (no DESCRIPTION) or a study ",
    "(no transformations/ folder). Set kind = \"package\" or \"study\"."
  )
  stop(sprintf(msg, path), call. = FALSE)
}

written_by_rwedev <- function(file) {
  first <- readLines(file, n = 1L, warn = FALSE)
  length(first) == 1L && startsWith(first, norms_marker)
}

is_tracked <- function(path, file) {
  repo <- tryCatch(gert::git_find(path), error = function(e) NULL)
  !is.null(repo) && file %in% gert::git_ls(repo = repo)$path
}

# The summary's text, or NULL (with a message) when it can't be read.
fetch_norms <- function() {
  res <- tryCatch(read_norms_file(), error = function(e) e)
  if (inherits(res, "error")) {
    reason <- strsplit(conditionMessage(res), "\n", fixed = TRUE)[[1]][1]
    say(c(
      x = "Can't read the norms from UMC-Documentation: {reason}",
      i = "It is private: you need a GitHub login with access to
        {.url https://github.com/UMC-Utrecht-RWE/UMC-Documentation}.
        {.code gh::gh_whoami()} shows yours."
    ))
    return(NULL)
  }
  text <- rawToChar(jsonlite::base64_dec(res$content))
  Encoding(text) <- "UTF-8"
  gsub("\r", "", text, fixed = TRUE)
}

# A separate function so tests can replace GitHub.
read_norms_file <- function() {
  gh::gh(
    "GET /repos/{owner}/{repo}/contents/{path}",
    owner = norms_source$owner,
    repo = norms_source$repo,
    path = norms_source$path,
    ref = norms_source$ref
  )
}

# Leaves out each "## " section whose heading contains one of `skip`.
# Headings inside ``` code blocks don't count.
drop_sections <- function(text, skip) {
  lines <- strsplit(text, "\n", fixed = TRUE)[[1]]
  in_code <- cumsum(grepl("^\\s*```", lines)) %% 2L == 1L
  heading <- grepl("^## ", lines) & !in_code
  section <- cumsum(heading)
  drop <- integer()
  missing <- character()
  for (pattern in skip) {
    hit <- heading & grepl(pattern, lines, fixed = TRUE)
    if (any(hit)) {
      drop <- c(drop, section[hit])
    } else {
      missing <- c(missing, pattern)
    }
  }
  keep <- !(section %in% drop)
  list(text = paste(lines[keep], collapse = "\n"), missing = missing)
}

norms_header <- function(kind, parts) {
  about <- switch(
    kind,
    package = paste(
      "> This repository is an R package: follow the rules for packages.",
      "> The section on the folder structure of study projects (repo_template)",
      "> is left out.",
      sep = "\n"
    ),
    study = paste(
      "> This repository is a study project: follow the rules for study",
      "> projects.",
      sep = "\n"
    )
  )
  header <- paste0(
    norms_marker,
    " on ",
    format(Sys.Date()),
    "\n",
    "from the private UMC-Documentation repository: \"",
    norms_source$path,
    "\" (",
    norms_source$ref,
    ").\n",
    "Don't edit it: run use_rwe_conventions() again to update it.\n",
    "Don't commit it: the text is private. git ignores it through\n",
    ".git/info/exclude. -->\n"
  )
  paste0(header, "\n", about, "\n\n", parts$text, "\n")
}

norms_version <- function(text) {
  hit <- regmatches(text, regexpr("Standards version:\\*\\* v[0-9]+", text))
  if (length(hit) == 0L) NA_character_ else sub(".* ", "", hit)
}

# Adds `entries` to the clone's .git/info/exclude, which git reads like a
# .gitignore that is never committed. Does nothing outside a git repository.
hide_from_git <- function(path, entries) {
  git_dir <- find_git_dir(path)
  if (is.null(git_dir)) {
    return(invisible())
  }
  dir.create(file.path(git_dir, "info"), showWarnings = FALSE)
  added <- add_lines(file.path(git_dir, "info", "exclude"), entries)
  for (entry in added) {
    say(c(
      v = "Hiding {.path {sub('^/', '', entry)}} from git (.git/info/exclude)."
    ))
  }
}

# The folder holding git's own files, where info/exclude lives. In a
# worktree, .git is a file pointing elsewhere, and info/exclude is in the
# main repository's folder.
find_git_dir <- function(path) {
  dot_git <- file.path(path, ".git")
  if (dir.exists(dot_git)) {
    return(dot_git)
  }
  if (!file.exists(dot_git)) {
    return(NULL)
  }
  git_dir <- sub("^gitdir:\\s*", "", readLines(dot_git, n = 1L, warn = FALSE))
  if (!grepl("^(/|[A-Za-z]:)", git_dir)) {
    git_dir <- file.path(path, git_dir)
  }
  common <- file.path(git_dir, "commondir")
  if (file.exists(common)) {
    git_dir <- file.path(git_dir, readLines(common, n = 1L, warn = FALSE))
  }
  git_dir
}

# Appends the lines `file` doesn't have yet; returns them.
add_lines <- function(file, lines) {
  have <- if (file.exists(file)) trimws(readLines(file, warn = FALSE)) else ""
  new <- lines[!lines %in% have]
  if (length(new)) {
    size <- if (file.exists(file)) file.size(file) else 0
    old <- if (size > 0) readChar(file, size) else ""
    start <- if (nzchar(old) && !endsWith(old, "\n")) "\n" else ""
    cat(
      start,
      paste0(new, "\n", collapse = ""),
      file = file,
      append = TRUE,
      sep = ""
    )
  }
  new
}
