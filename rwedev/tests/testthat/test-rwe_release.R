dev_news <- c(
  "<!--",
  "# not a heading: inside the comment",
  "-->",
  "",
  "# tinypkg (development version)",
  "",
  "## Added",
  "",
  "- New `f()`.",
  "",
  "## Changed",
  "",
  "## Fixed",
  "- A bug.",
  "",
  "# tinypkg 1.2.0",
  "",
  "- First release."
)

# A package folder with `version` in DESCRIPTION and `news` as NEWS.md.
local_rel_pkg <- function(
  version = "1.2.0.9000",
  news = dev_news,
  env = parent.frame()
) {
  path <- withr::local_tempdir(.local_envir = env)
  writeLines(
    c("Package: tinypkg", paste("Version:", version)),
    file.path(path, "DESCRIPTION")
  )
  if (!is.null(news)) {
    writeLines(news, file.path(path, "NEWS.md"))
  }
  path
}

# Makes `path` a git repository with one commit and the given tags.
# The tagger of an annotated tag comes from git config, which CI runners
# don't have, so the repository gets its own user.
local_git_tags <- function(path, tags = character()) {
  gert::git_init(path)
  gert::git_config_set("user.name", "A", repo = path)
  gert::git_config_set("user.email", "a@example.com", repo = path)
  gert::git_add(".", repo = path)
  gert::git_commit(
    "first",
    author = gert::git_signature("A", "a@example.com"),
    repo = path
  )
  for (tag in tags) {
    gert::git_tag_create(tag, "tag", repo = path)
  }
  path
}

version_of <- function(path) {
  unname(read.dcf(file.path(path, "DESCRIPTION"))[1, "Version"])
}

# Wide enough that cli doesn't wrap the messages the tests look for.
local_wide_cli <- function(env = parent.frame()) {
  withr::local_options(cli.width = 500, .local_envir = env)
}

test_that("bump_version() gives X.Y.Z and drops the development part", {
  expect_identical(bump_version("1.2.0.9000", "patch"), "1.2.1")
  expect_identical(bump_version("1.2.0.9000", "minor"), "1.3.0")
  expect_identical(bump_version("1.2.3", "major"), "2.0.0")
  expect_identical(bump_version("1.5", "patch"), "1.5.1")
  expect_identical(bump_version("0.0.0.9000", "minor"), "0.1.0")
})

test_that("tags_above() lists vX.Y.Z tags above a version", {
  tags <- c("v1.2.0", "v1.4.5", "v1.10.0", "v1", "v.1.2.5", "other")
  expect_identical(tags_above(tags, "1.3.0"), c("v1.4.5", "v1.10.0"))
  expect_identical(tags_above(character(), "1.3.0"), character())
})

test_that("comment_lines() marks the lines of HTML comments", {
  lines <- c("a", "<!-- one -->", "b", "<!--", "c", "-->", "d")
  expect_identical(
    comment_lines(lines),
    c(FALSE, TRUE, FALSE, TRUE, TRUE, TRUE, FALSE)
  )
})

test_that("rwe_release() needs a package with NEWS.md headings", {
  withr::local_options(usethis.quiet = TRUE)
  expect_error(rwe_release("patch", withr::local_tempdir()), "not an R package")
  expect_error(rwe_release("patch", local_rel_pkg(news = NULL)), "no NEWS.md")
  expect_error(
    rwe_release("patch", local_rel_pkg(news = "no headings")),
    "no '# ' heading"
  )
  expect_error(
    rwe_release("patch", local_rel_pkg(news = "# Changes")),
    "should be '# tinypkg \\(development version\\)'"
  )
})

test_that("rwe_release() needs `which` and entries for a development block", {
  withr::local_options(usethis.quiet = TRUE)
  expect_error(rwe_release(path = local_rel_pkg()), "Choose the kind")

  empty <- c("# tinypkg (development version)", "", "## Added", "")
  expect_error(
    rwe_release("patch", local_rel_pkg(news = empty)),
    "no entries under"
  )
  heading_only <- c("# tinypkg (development version)", "# tinypkg 1.2.0")
  expect_error(
    rwe_release("patch", local_rel_pkg(news = heading_only)),
    "no entries under"
  )
})

test_that("rwe_release() changes nothing in a dry run", {
  withr::local_options(usethis.quiet = FALSE)
  local_wide_cli()
  local_mocked_bindings(rwe_local_ci = function(...) stop("must not run"))
  path <- local_rel_pkg()

  msgs <- capture_messages(version <- rwe_release("minor", path))

  expect_identical(version, "1.3.0")
  expect_identical(version_of(path), "1.2.0.9000")
  expect_identical(readLines(file.path(path, "NEWS.md")), dev_news)
  expect_true(any(grepl("Would release tinypkg 1.3.0 \\(minor", msgs)))
  expect_true(any(grepl(
    "Would drop the empty NEWS.md sections .*Changed",
    msgs
  )))
  expect_true(any(grepl("git tag v1.3.0", msgs)))
  expect_true(any(grepl("rwe_release\\(\"minor\", dry_run = FALSE\\)", msgs)))
  expect_true(any(grepl("Not a git repository", msgs)))
})

test_that("rwe_release(dry_run = FALSE) runs the checks, then prepares it", {
  withr::local_options(usethis.quiet = TRUE)
  ran <- FALSE
  local_mocked_bindings(
    rwe_local_ci = function(path) {
      ran <<- TRUE
      data.frame(step = "lint", status = "pass", detail = "")
    }
  )
  path <- local_rel_pkg()

  rwe_release("patch", path, dry_run = FALSE)

  expect_true(ran)
  expect_identical(version_of(path), "1.2.1")
  expect_identical(
    readLines(file.path(path, "NEWS.md")),
    c(
      dev_news[1:4],
      "# tinypkg 1.2.1",
      "",
      "## Added",
      "",
      "- New `f()`.",
      "",
      "## Fixed",
      "- A bug.",
      "",
      dev_news[16:18]
    )
  )

  # Now the release is prepared: a second run doesn't bump again
  expect_identical(rwe_release(path = path), "1.2.1")
})

test_that("rwe_release() changes nothing when the checks fail", {
  withr::local_options(usethis.quiet = TRUE)
  local_mocked_bindings(
    rwe_local_ci = function(path) {
      data.frame(step = "lint", status = "fail", detail = "1 lint")
    }
  )
  path <- local_rel_pkg()

  expect_error(rwe_release("patch", path, dry_run = FALSE), "checks fail")
  expect_identical(version_of(path), "1.2.0.9000")
  expect_identical(readLines(file.path(path, "NEWS.md")), dev_news)
})

test_that("rwe_release(check = FALSE) skips the checks", {
  withr::local_options(usethis.quiet = TRUE)
  local_mocked_bindings(rwe_local_ci = function(...) stop("must not run"))
  path <- local_rel_pkg()

  rwe_release("major", path, dry_run = FALSE, check = FALSE)

  expect_identical(version_of(path), "2.0.0")
})

test_that("rwe_release() recognises a prepared release", {
  withr::local_options(usethis.quiet = FALSE)
  local_wide_cli()
  news <- c("# tinypkg 1.3.0", "", "- New.")
  path <- local_rel_pkg(version = "1.3.0", news = news)

  msgs <- capture_messages(version <- rwe_release(path = path))
  expect_identical(version, "1.3.0")
  expect_true(any(grepl("release of tinypkg 1.3.0 is prepared", msgs)))
  expect_true(any(grepl("merged into", msgs)))
  expect_true(any(grepl("rwe_release\\(dry_run = FALSE\\)", msgs)))

  expect_error(rwe_release("patch", path), "prepared already")
})

test_that("rwe_release() refuses NEWS.md and DESCRIPTION that disagree", {
  withr::local_options(usethis.quiet = TRUE)
  news <- c("# tinypkg 1.3.0", "", "- New.")
  path <- local_rel_pkg(version = "1.2.9", news = news)

  expect_error(rwe_release(path = path), "make them agree")
})

test_that("rwe_release() refuses a version that is tagged already", {
  withr::local_options(usethis.quiet = TRUE)
  path <- local_git_tags(local_rel_pkg(), "v1.2.1")

  expect_error(rwe_release("patch", path), "released already: the tag v1.2.1")
})

test_that("rwe_release() reports tags above the new version", {
  withr::local_options(usethis.quiet = FALSE)
  local_wide_cli()
  path <- local_git_tags(local_rel_pkg(), c("v1.2.0", "v1.4.5"))

  msgs <- capture_messages(rwe_release("minor", path))

  expect_true(any(grepl("Tag above 1.3.0 exists: .*v1.4.5", msgs)))
  expect_true(any(grepl("Couldn't read the tags on GitHub", msgs)))
})

test_that("release_tags() reads the tags on origin too", {
  withr::local_options(usethis.quiet = TRUE)
  origin <- local_git_tags(local_rel_pkg(), "v1.0.0")
  clone <- file.path(withr::local_tempdir(), "clone")
  gert::git_clone(origin, clone, verbose = FALSE)
  # Tagged on origin after the clone, so the clone doesn't have it locally
  gert::git_tag_create("v1.2.1", "tag", repo = origin)

  expect_setequal(release_tags(clone), c("v1.0.0", "v1.2.1"))
  expect_error(rwe_release("patch", clone), "the tag v1.2.1 exists")
})
