#' Prepare a release of a package
#'
#' Prepares a release the way the RWE standards ask, and checks the things
#' that went wrong before (a tag that doesn't match DESCRIPTION, a version
#' released twice, empty release notes):
#'
#' 1. `NEWS.md` must have entries under `# <package> (development version)`.
#' 2. The new version (from `which`) must not be tagged yet, locally or on
#'    GitHub. Tags above it are reported.
#' 3. [rwe_local_ci()] must pass.
#' 4. DESCRIPTION gets the new version, and in `NEWS.md` the heading becomes
#'    `# <package> X.Y.Z`, without the empty sections.
#' 5. It prints the rest: the pull request, then the `vX.Y.Z` tag on `main`,
#'    the GitHub release and the next development block.
#'
#' It never commits, tags or pushes. Without `dry_run = FALSE` it only says
#' what it would do, and doesn't run the checks.
#'
#' If DESCRIPTION and the top heading of `NEWS.md` already name the same
#' version and it isn't tagged yet, the release is prepared already: leave
#' `which` out, and `rwe_release()` checks it and prints the remaining steps.
#'
#' @param which `"patch"` (bug fixes), `"minor"` (new features, nothing
#'   breaks) or `"major"` (something users rely on changes). Leave it out
#'   when the release is prepared already.
#' @param path The package's folder.
#' @param dry_run If `TRUE` (the default), change nothing and run no checks.
#' @param check If `FALSE`, skip [rwe_local_ci()]. Only when CI is known to be
#'   green, e.g. on the merged commit.
#' @return The version to release, invisibly.
#' @export
#' @examples
#' \dontrun{
#' rwe_release("minor") # see what would happen
#' rwe_release("minor", dry_run = FALSE) # prepare it
#' }
rwe_release <- function(
  which = NULL,
  path = ".",
  dry_run = TRUE,
  check = TRUE
) {
  if (!is.null(which)) {
    which <- match.arg(which, c("patch", "minor", "major"))
  }
  if (!file.exists(file.path(path, "DESCRIPTION"))) {
    stop(sprintf("'%s' is not an R package folder.", path), call. = FALSE)
  }
  package <- desc::desc_get_field("Package", file = path)
  current <- as.character(desc::desc_get_version(file = path))
  news_file <- file.path(path, "NEWS.md")
  if (!file.exists(news_file)) {
    stop(
      "There is no NEWS.md: the release notes come from it. ",
      "use_rwe_standards() adds the starter NEWS.md.",
      call. = FALSE
    )
  }
  news <- readLines(news_file, warn = FALSE)
  top <- news_top(news, package)
  version <- release_version(top, current, which, package)
  prepared <- !top$dev
  # Fails now, before the slow checks, if there are no entries
  edited <- if (!prepared) release_news(news, top, package, version)

  tags <- release_tags(path)
  tag <- paste0("v", version)
  if (tag %in% tags) {
    stop(
      sprintf(
        "%s %s is released already: the tag %s exists. ",
        package,
        version,
        tag
      ),
      "Choose another version, or add a '# ",
      package,
      " (development version)' block with the new changes.",
      call. = FALSE
    )
  }
  above <- tags_above(tags, version)
  if (length(above)) {
    say(c(
      "!" = "{cli::qty(length(above))}Tag{?s} above {version} exist{?s/}:
        {.val {above}}. Check that {version} is the right number."
    ))
  }

  if (prepared) {
    say(c(
      v = "The release of {package} {version} is prepared: DESCRIPTION and
        NEWS.md agree, and {tag} isn't tagged yet."
    ))
  } else {
    say(c(
      "*" = "{if (dry_run) 'Would release' else 'Releasing'} {package}
        {version} ({which}; DESCRIPTION has {current})."
    ))
  }

  if (dry_run) {
    if (!prepared) {
      dropped <- edited$dropped
      say(c(
        "*" = "Would set {.field Version} to {.val {version}} in DESCRIPTION.",
        "*" = "Would rename the NEWS.md heading to
          {.val # {package} {version}}."
      ))
      if (length(dropped)) {
        say(c("*" = "Would drop the empty NEWS.md sections {.val {dropped}}."))
      }
    }
    say(c(i = "Would run {.fn rwe_local_ci} first."))
  } else {
    if (check) {
      results <- rwe_local_ci(path)
      if (any(results$status == "fail")) {
        stop(
          "The checks fail: fix them, then run rwe_release() again. ",
          "Nothing was changed.",
          call. = FALSE
        )
      }
    }
    if (!prepared) {
      desc::desc_set_version(version, file = path)
      writeLines(edited$lines, news_file)
      say(c(
        v = "Setting {.field Version} to {.val {version}} in DESCRIPTION.",
        v = "Renaming the NEWS.md heading to {.val # {package} {version}}."
      ))
    }
  }

  release_steps(package, version, prepared, dry_run, which)
  invisible(version)
}

# The first "# " heading of NEWS.md outside HTML comments: whether it is the
# development heading, the version it names, and where its block ends.
news_top <- function(news, package) {
  in_comment <- comment_lines(news)
  headings <- which(startsWith(news, "# ") & !in_comment)
  if (length(headings) == 0L) {
    stop("NEWS.md has no '# ' heading.", call. = FALSE)
  }
  line <- trimws(news[headings[1]])
  prefix <- paste0("# ", package, " ")
  dev <- identical(line, paste0(prefix, "(development version)"))
  version <- NA_character_
  if (!dev && startsWith(line, prefix)) {
    rest <- substring(line, nchar(prefix) + 1L)
    if (grepl("^[0-9]+(\\.[0-9]+)*$", rest)) version <- rest
  }
  if (!dev && is.na(version)) {
    msg <- paste(
      "The top heading of NEWS.md should be '# %s (development version)'",
      "or '# %s X.Y.Z', not '%s'."
    )
    stop(sprintf(msg, package, package, line), call. = FALSE)
  }
  end <- c(headings[-1], length(news) + 1L)[1]
  list(start = headings[1], end = end, dev = dev, version = version)
}

# TRUE for each line inside <!-- ... -->, the comment lines included.
comment_lines <- function(lines) {
  opens <- cumsum(grepl("<!--", lines, fixed = TRUE))
  closes <- cumsum(grepl("-->", lines, fixed = TRUE))
  # A line that closes a comment is still part of it
  opens > c(0L, closes[-length(closes)]) & opens > 0L
}

release_version <- function(top, current, which, package) {
  if (!top$dev) {
    base <- as.character(package_version(current))
    if (top$version != base) {
      msg <- "NEWS.md says %s %s but DESCRIPTION says %s: make them agree."
      stop(sprintf(msg, package, top$version, current), call. = FALSE)
    }
    if (!is.null(which)) {
      msg <- paste(
        "The release of %s is prepared already (DESCRIPTION and NEWS.md):",
        "leave out `which`, or add a '# %s (development version)' block."
      )
      stop(sprintf(msg, top$version, package), call. = FALSE)
    }
    return(top$version)
  }
  if (is.null(which)) {
    stop(
      "Choose the kind of release: which = \"patch\", \"minor\" or \"major\".",
      call. = FALSE
    )
  }
  bump_version(current, which)
}

# X.Y.Z after `which`; a development part (.9000) is dropped, and a missing
# part counts as 0 (1.5 -> 1.5.1).
bump_version <- function(current, which) {
  parts <- unlist(package_version(current))
  parts <- c(parts, 0L, 0L, 0L)[1:3]
  parts <- switch(
    which,
    patch = c(parts[1:2], parts[3] + 1L),
    minor = c(parts[1], parts[2] + 1L, 0L),
    major = c(parts[1] + 1L, 0L, 0L)
  )
  paste(parts, collapse = ".")
}

# NEWS.md with the development heading renamed to the version and the
# release block's empty "## " sections left out.
release_news <- function(news, top, package, version) {
  block <- if (top$end > top$start + 1L) {
    news[(top$start + 1L):(top$end - 1L)]
  } else {
    character()
  }
  if (!any(grepl("^\\s*[-*] ", block))) {
    msg <- "NEWS.md has no entries under '# %s (development version)'."
    stop(sprintf(msg, package), call. = FALSE)
  }
  sections <- which(startsWith(block, "## "))
  ends <- c(sections[-1], length(block) + 1L)
  drop <- integer()
  dropped <- character()
  for (k in seq_along(sections)) {
    body <- seq_len(ends[k] - sections[k] - 1L) + sections[k]
    if (!any(nzchar(trimws(block[body])))) {
      drop <- c(drop, sections[k], body)
      dropped <- c(dropped, sub("^## ", "", block[sections[k]]))
    }
  }
  if (length(drop)) {
    block <- block[-drop]
  }
  lines <- c(
    news[seq_len(top$start - 1L)],
    paste0("# ", package, " ", version),
    block,
    news[seq(top$end, length.out = length(news) - top$end + 1L)]
  )
  list(lines = lines, dropped = dropped)
}

# Tag names in the local clone and, when it can be reached, on origin.
release_tags <- function(path) {
  repo <- tryCatch(gert::git_find(path), error = function(e) NULL)
  if (is.null(repo)) {
    say(c("!" = "Not a git repository: existing tags can't be checked."))
    return(character())
  }
  local <- gert::git_tag_list(repo = repo)$name
  remote <- tryCatch(
    {
      refs <- gert::git_remote_ls(remote = "origin", repo = repo)$ref
      sub("^refs/tags/", "", grep("^refs/tags/[^^]*$", refs, value = TRUE))
    },
    error = function(e) {
      say(c("!" = "Couldn't read the tags on GitHub; checked the local ones."))
      character()
    }
  )
  unique(c(local, remote))
}

# vX.Y.Z tags above `version`.
tags_above <- function(tags, version) {
  tags <- grep("^v[0-9]+\\.[0-9]+\\.[0-9]+$", tags, value = TRUE)
  numbers <- package_version(sub("^v", "", tags))
  tags[numbers > package_version(version)]
}

release_steps <- function(package, version, prepared, dry_run, which) {
  tag <- paste0("v", version)
  say(c(
    "Then:",
    "*" = if (prepared) {
      "Make sure this version is merged into {.val main}."
    } else {
      "Commit DESCRIPTION and NEWS.md on a branch (e.g.
        {.val release-{tag}}), open a pull request to {.val main} and merge
        it."
    },
    "*" = "Tag the merge commit on {.val main} and push the tag:
      {.code git switch main && git pull},
      {.code git tag {tag}},
      {.code git push origin {tag}}.
      Never move or delete it once pushed.",
    "*" = "Publish a GitHub release from {.val {tag}}:
      {.code usethis::use_github_release()} takes the notes from NEWS.md.",
    "*" = "Start a new {.val # {package} (development version)} block at the
      top of NEWS.md."
  ))
  if (dry_run) {
    args <- if (is.null(which)) "" else sprintf("\"%s\", ", which)
    say(c(
      i = "Dry run: nothing changed. To prepare it:
        {.code rwe_release({args}dry_run = FALSE)}"
    ))
  }
}
