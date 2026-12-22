# Creates a package from the fake kit in a temporary folder and returns its
# path.
local_rwe_package <- function(..., env = parent.frame()) {
  local_fake_download(local_fake_kit_tarball(), env = env)
  withr::local_options(usethis.quiet = TRUE, .local_envir = env)
  path <- file.path(withr::local_tempdir(.local_envir = env), "mypkg")
  create_rwe_package(path, ..., open = FALSE)
  path
}

test_that("create_rwe_package() creates a package with the starter kit", {
  path <- local_rwe_package()

  expect_true(file.exists(file.path(path, "DESCRIPTION")))
  expect_true(file.exists(file.path(path, ".lintr")))
  expect_true(file.exists(file.path(path, "air.toml")))
  expect_true(file.exists(file.path(path, ".github", "workflows", "ci.yaml")))
  expect_identical(
    readLines(file.path(path, "NEWS.md"))[2],
    "# mypkg (development version)"
  )
})

test_that("create_rwe_package() fills in DESCRIPTION", {
  path <- local_rwe_package(fields = list(Title = "Tools for Something"))

  desc <- read.dcf(file.path(path, "DESCRIPTION"))[1, ]
  expect_identical(desc[["Package"]], "mypkg")
  expect_identical(desc[["Title"]], "Tools for Something")
  expect_identical(desc[["Config/rwe/standards"]], rwe_standards_version())
  expect_identical(desc[["Config/testthat/edition"]], "3")
  expect_identical(desc[["License"]], "GPL (>= 3)")
  expect_identical(
    desc[["BugReports"]],
    "https://github.com/UMC-Utrecht-RWE/mypkg/issues"
  )
  expect_match(desc[["URL"]], "https://github.com/UMC-Utrecht-RWE/mypkg")
  expect_match(desc[["URL"]], "https://umc-utrecht-rwe.github.io/mypkg/")
  expect_true(file.exists(file.path(path, "LICENSE.md")))
  expect_true(file.exists(file.path(path, "tests", "testthat.R")))
  expect_true(file.exists(file.path(path, "R", "mypkg-package.R")))
  expect_true(
    file.exists(file.path(path, "tests", "testthat", "test-mypkg-package.R"))
  )
})

test_that("create_rwe_package() uses the organisation for the addresses", {
  path <- local_rwe_package(organisation = "SomeOrg")

  desc <- read.dcf(file.path(path, "DESCRIPTION"))[1, ]
  expect_identical(
    desc[["BugReports"]],
    "https://github.com/SomeOrg/mypkg/issues"
  )
  expect_match(desc[["URL"]], "https://someorg.github.io/mypkg/", fixed = TRUE)
})

test_that("create_rwe_package(license = 'none') leaves the licence open", {
  path <- local_rwe_package(license = "none")

  desc <- read.dcf(file.path(path, "DESCRIPTION"))[1, ]
  expect_false(grepl("GPL", desc[["License"]]))
  expect_false(file.exists(file.path(path, "LICENSE.md")))
})

test_that("create_rwe_package() starts git on main without committing", {
  path <- local_rwe_package()

  expect_identical(
    readLines(file.path(path, ".git", "HEAD")),
    "ref: refs/heads/main"
  )
  expect_error(gert::git_log(repo = path))
  expect_gt(nrow(gert::git_status(repo = path)), 0L)
})

test_that("create_rwe_package() refuses a folder that isn't empty", {
  path <- withr::local_tempdir()
  writeLines("x", file.path(path, "file.R"))

  expect_error(create_rwe_package(path, open = FALSE), "isn't empty")
})

test_that("create_rwe_package() writes nothing if the kit can't be downloaded", {
  local_empty_kit_cache()
  local_mocked_bindings(download_kit = function(url, destfile) stop("offline"))
  path <- file.path(withr::local_tempdir(), "mypkg")

  expect_error(create_rwe_package(path, open = FALSE), "Could not download")
  expect_false(dir.exists(path))
})

test_that("create_rwe_package() says what it did and what comes next", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = FALSE)
  path <- file.path(withr::local_tempdir(), "mypkg")

  out <- capture_messages(capture_output(create_rwe_package(
    path,
    open = FALSE
  )))

  expect_true(any(grepl("Writing .*\\.lintr", out)))
  expect_true(any(grepl("branch .*main", out)))
  expect_true(any(grepl("use_github", out)))
})

test_that("create_rwe_package(open = TRUE) opens the new package", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = TRUE)
  opened <- NULL
  local_mocked_bindings(
    proj_activate = function(path) opened <<- path,
    .package = "usethis"
  )
  path <- file.path(withr::local_tempdir(), "mypkg")

  create_rwe_package(path, open = TRUE)

  expect_identical(opened, path)
})
