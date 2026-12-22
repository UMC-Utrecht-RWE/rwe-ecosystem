fake_summary <- paste(
  "# Summary of the norms",
  "",
  "- **Standards version:** v2 (the shared checks).",
  "",
  "## 1. Technology choices",
  "Use data.table.",
  "## 2. Repository and folder structure (repo_template)",
  "Study folders.",
  "## 3. Naming",
  "```text",
  "## not a heading, inside code",
  "```",
  "snake_case.",
  sep = "\n"
)

# Replaces GitHub with `text`, served as the contents API serves it.
local_norms <- function(text = fake_summary, env = parent.frame()) {
  local_mocked_bindings(
    read_norms_file = function() {
      list(content = jsonlite::base64_enc(charToRaw(text)))
    },
    .env = env
  )
}

# A package folder (DESCRIPTION) that is a git repository.
local_conv_pkg <- function(git = TRUE, env = parent.frame()) {
  path <- withr::local_tempdir(.local_envir = env)
  writeLines("Package: tinypkg", file.path(path, "DESCRIPTION"))
  if (git) {
    gert::git_init(path)
  }
  path
}

untracked <- function(path) gert::git_status(repo = path)$file

test_that("use_rwe_conventions() writes AGENTS.md without the study section", {
  local_norms()
  withr::local_options(usethis.quiet = TRUE)
  path <- local_conv_pkg()

  expect_true(use_rwe_conventions(path))

  agents <- readLines(file.path(path, "AGENTS.md"))
  expect_true(startsWith(agents[1], norms_marker))
  expect_true(any(grepl("This repository is an R package", agents)))
  expect_true("## 1. Technology choices" %in% agents)
  expect_false(any(grepl("^## 2\\.|Study folders", agents)))
  expect_true("## not a heading, inside code" %in% agents)
  expect_identical(readLines(file.path(path, "CLAUDE.md")), "@AGENTS.md")
})

test_that("use_rwe_conventions() keeps AGENTS.md and CLAUDE.md out of git", {
  local_norms()
  withr::local_options(usethis.quiet = TRUE)
  path <- local_conv_pkg()

  use_rwe_conventions(path)

  exclude <- readLines(file.path(path, ".git", "info", "exclude"))
  expect_identical(utils::tail(exclude, 2), c("/AGENTS.md", "/CLAUDE.md"))
  expect_false(any(c("AGENTS.md", "CLAUDE.md") %in% untracked(path)))
  expect_identical(
    readLines(file.path(path, ".Rbuildignore")),
    c("^AGENTS\\.md$", "^CLAUDE\\.md$")
  )

  # Running again updates AGENTS.md and adds nothing twice
  use_rwe_conventions(path)
  exclude <- readLines(file.path(path, ".git", "info", "exclude"))
  expect_identical(sum(exclude == "/AGENTS.md"), 1L)
  expect_identical(length(readLines(file.path(path, ".Rbuildignore"))), 2L)
})

test_that("use_rwe_conventions() gives a study the whole page", {
  local_norms()
  withr::local_options(usethis.quiet = TRUE)
  path <- withr::local_tempdir()
  dir.create(file.path(path, "transformations"))

  use_rwe_conventions(path)

  agents <- readLines(file.path(path, "AGENTS.md"))
  expect_true(any(grepl("This repository is a study project", agents)))
  expect_true("Study folders." %in% agents)
  expect_false(file.exists(file.path(path, ".Rbuildignore")))
})

test_that("use_rwe_conventions() needs to know the kind of repository", {
  path <- withr::local_tempdir()
  expect_error(use_rwe_conventions(path), "Set kind")
  expect_identical(repo_kind(path, "study"), "study")
})

test_that("use_rwe_conventions() writes nothing without access", {
  local_mocked_bindings(
    read_norms_file = function() stop("GitHub API error (404): Not Found\nmore")
  )
  withr::local_options(usethis.quiet = FALSE)
  path <- local_conv_pkg()

  msgs <- capture_messages(res <- use_rwe_conventions(path))

  expect_false(res)
  expect_false(file.exists(file.path(path, "AGENTS.md")))
  expect_true(any(grepl("Can't read the norms .*404", msgs)))
  expect_true(any(grepl("gh_whoami", msgs)))
})

test_that("use_rwe_conventions() leaves an AGENTS.md it didn't write", {
  local_norms()
  withr::local_options(usethis.quiet = FALSE)
  path <- local_conv_pkg()
  writeLines("# Our own instructions", file.path(path, "AGENTS.md"))

  msgs <- capture_messages(res <- use_rwe_conventions(path))

  expect_false(res)
  expect_identical(
    readLines(file.path(path, "AGENTS.md")),
    "# Our own instructions"
  )
  expect_true(any(grepl("wasn't written by rwedev", msgs)))
})

test_that("use_rwe_conventions() refuses when AGENTS.md is committed", {
  local_norms()
  withr::local_options(usethis.quiet = TRUE)
  path <- local_conv_pkg()
  use_rwe_conventions(path)
  file.remove(file.path(path, ".git", "info", "exclude"))
  gert::git_add("AGENTS.md", repo = path)
  gert::git_commit(
    "add",
    author = gert::git_signature("A", "a@example.com"),
    repo = path
  )

  expect_error(use_rwe_conventions(path), "git rm --cached AGENTS.md")
})

test_that("use_rwe_conventions() leaves an existing CLAUDE.md alone", {
  local_norms()
  withr::local_options(usethis.quiet = FALSE)
  path <- local_conv_pkg()
  writeLines("Be brief.", file.path(path, "CLAUDE.md"))

  msgs <- capture_messages(use_rwe_conventions(path))

  expect_identical(readLines(file.path(path, "CLAUDE.md")), "Be brief.")
  expect_true(any(grepl("Add the line .*@AGENTS.md", msgs)))
  expect_false(
    "/CLAUDE.md" %in% readLines(file.path(path, ".git/info/exclude"))
  )

  writeLines(c("Be brief.", "@AGENTS.md"), file.path(path, "CLAUDE.md"))
  msgs <- capture_messages(use_rwe_conventions(path))
  expect_false(any(grepl("Add the line", msgs)))
})

test_that("use_rwe_conventions() works outside a git repository", {
  local_norms()
  withr::local_options(usethis.quiet = TRUE)
  path <- local_conv_pkg(git = FALSE)

  expect_true(use_rwe_conventions(path))
  expect_false(dir.exists(file.path(path, ".git")))
})

test_that("use_rwe_conventions() says when the summary has changed shape", {
  text <- sub("(repo_template)", "", fake_summary, fixed = TRUE)
  text <- sub("v2", "v3", text, fixed = TRUE)
  local_norms(text)
  withr::local_options(usethis.quiet = FALSE)
  path <- local_conv_pkg()

  msgs <- capture_messages(use_rwe_conventions(path))

  expect_true(any(grepl(
    "no section .*repo_template.* installed it whole",
    msgs
  )))
  expect_true(any(grepl("describes standards .*v3", msgs)))
  expect_true("Study folders." %in% readLines(file.path(path, "AGENTS.md")))
})

test_that("norms_version() reads the standards version, if any", {
  expect_identical(norms_version(fake_summary), "v2")
  expect_identical(norms_version("no version here"), NA_character_)
})

test_that("find_git_dir() follows a worktree's .git file", {
  root <- withr::local_tempdir()
  main_git <- file.path(root, "main", ".git")
  worktree_git <- file.path(main_git, "worktrees", "wt")
  dir.create(worktree_git, recursive = TRUE)
  writeLines("../..", file.path(worktree_git, "commondir"))
  wt <- file.path(root, "wt")
  dir.create(wt)
  writeLines(paste("gitdir:", worktree_git), file.path(wt, ".git"))

  expect_identical(
    normalizePath(find_git_dir(wt)),
    normalizePath(main_git)
  )

  # A relative gitdir is read from the repository's folder
  writeLines("gitdir: ../main/.git/worktrees/wt", file.path(wt, ".git"))
  expect_identical(normalizePath(find_git_dir(wt)), normalizePath(main_git))
})

test_that("add_lines() appends only new lines, after a final newline", {
  file <- withr::local_tempfile()
  file.create(file)
  expect_identical(add_lines(file, "a"), "a")

  writeChar("a\nb", file, eos = NULL)
  expect_identical(add_lines(file, c("b", "c")), "c")
  expect_identical(readLines(file), c("a", "b", "c"))
})

test_that("the real summary can be read with access", {
  skip_if_not_installed("curl")
  online <- !is.null(curl::nslookup("api.github.com", error = FALSE))
  skip_if_not(online, "No internet connection")
  text <- suppressMessages(fetch_norms())
  skip_if(is.null(text), "No access to UMC-Documentation")

  expect_match(text, "^# Summary of the norms")
  expect_identical(
    drop_sections(text, skip_sections$package)$missing,
    character()
  )
})
