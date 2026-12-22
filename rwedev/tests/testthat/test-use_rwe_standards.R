# A package folder with a DESCRIPTION; `fields` replace or add fields.
local_std_pkg <- function(fields = list(), env = parent.frame()) {
  path <- withr::local_tempdir(.local_envir = env)
  desc <- list(
    Package = "tinypkg",
    Version = "0.0.1",
    `Authors@R` = 'person("Ann", "Lee", role = c("aut", "cre"))',
    License = "GPL-3"
  )
  desc <- utils::modifyList(desc, fields)
  desc <- desc[!vapply(desc, is.null, logical(1))]
  write.dcf(
    as.data.frame(desc, check.names = FALSE),
    file.path(path, "DESCRIPTION"),
    width = 200
  )
  path
}

all_files <- function(path) {
  files <- list.files(path, recursive = TRUE, all.files = TRUE)
  stats::setNames(tools::md5sum(file.path(path, files)), files)
}

action_of <- function(res, file) res$action[res$file == file]

test_that("use_rwe_standards() refuses a folder that isn't a package", {
  expect_error(use_rwe_standards(withr::local_tempdir()), "not an R package")
})

test_that("use_rwe_standards() changes nothing in a dry run", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = TRUE)
  path <- local_std_pkg()
  before <- all_files(path)

  res <- use_rwe_standards(path)

  expect_identical(all_files(path), before)
  expect_identical(
    res$action,
    c(rep("add", 6), "set", "info")
  )
  expect_identical(res$file[7:8], c("DESCRIPTION", "DESCRIPTION"))
})

test_that("use_rwe_standards(dry_run = FALSE) adds the kit and the field", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = TRUE)
  path <- local_std_pkg()

  use_rwe_standards(path, dry_run = FALSE)

  expect_identical(
    readLines(file.path(path, "NEWS.md"))[2],
    "# tinypkg (development version)"
  )
  kit <- rwe_kit_files()
  expect_identical(
    readBin(file.path(path, "air.toml"), "raw", 1e4),
    readBin(kit$path[kit$file == "air.toml"], "raw", 1e4)
  )
  expect_true(file.exists(file.path(path, ".github", "workflows", "ci.yaml")))
  desc <- read.dcf(file.path(path, "DESCRIPTION"))[1, ]
  expect_identical(desc[["Config/rwe/standards"]], rwe_standards_version())

  # A second run finds nothing to do
  res <- use_rwe_standards(path)
  expect_identical(unique(res$action), c("same", "info"))
})

test_that("use_rwe_standards() replaces managed files and keeps starter files", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = TRUE)
  path <- local_std_pkg()
  writeLines("line-width = 100", file.path(path, "air.toml"))
  writeLines("linters: mine", file.path(path, ".lintr"))

  res <- use_rwe_standards(path, dry_run = FALSE)

  expect_identical(action_of(res, "air.toml"), "replace")
  expect_identical(readLines(file.path(path, "air.toml")), "[format]")
  expect_identical(action_of(res, ".lintr"), "keep")
  expect_identical(readLines(file.path(path, ".lintr")), "linters: mine")
})

test_that("use_rwe_standards() adds only the missing ignore lines", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = TRUE)
  path <- local_std_pkg()
  # No final newline, and ^.github$ written without the backslash
  writeChar("^.github$\n^mine$", file.path(path, ".Rbuildignore"), eos = NULL)
  writeLines(c(".Renviron", ".Rhistory", "logs"), file.path(path, ".gitignore"))

  res <- use_rwe_standards(path, dry_run = FALSE)

  expect_identical(action_of(res, ".Rbuildignore"), "append")
  expect_identical(
    readLines(file.path(path, ".Rbuildignore")),
    c(
      "^.github$",
      "^mine$",
      "# Added by rwedev::use_rwe_standards() (RWE standards v2)",
      "^air\\.toml$"
    )
  )
  expect_identical(action_of(res, ".gitignore"), "same")
  expect_identical(
    readLines(file.path(path, ".gitignore")),
    c(".Renviron", ".Rhistory", "logs")
  )
})

test_that("missing_lines() skips comments and blank lines of the kit", {
  kit <- "# comment\n\n^\\.github$\n  ^docs$  \n"
  expect_identical(missing_lines("^docs$\n", kit), "^\\.github$")
  expect_identical(missing_lines("^.github$\n^docs$", kit), character())
})

test_that("use_rwe_standards() reports authors and licence, changes neither", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = TRUE)

  path <- local_std_pkg(list(`Authors@R` = NULL))
  res <- use_rwe_standards(path)
  expect_match(res$detail[res$action == "note"], "no Authors@R field")

  two <- 'c(person("A", "B", role = "cre"), person("C", "D", role = "cre"))'
  path <- local_std_pkg(list(`Authors@R` = two))
  res <- use_rwe_standards(path, dry_run = FALSE)
  expect_match(res$detail[res$action == "note"], "2 people have role 'cre'")
  expect_identical(
    res$detail[res$action == "info"],
    "licence: GPL-3 (not checked yet)."
  )
  desc <- read.dcf(file.path(path, "DESCRIPTION"))[1, ]
  expect_identical(desc[["Authors@R"]], two)
})

test_that("use_rwe_standards() leaves another standards version alone", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = TRUE)
  path <- local_std_pkg(list(`Config/rwe/standards` = "v1"))

  res <- use_rwe_standards(path, dry_run = FALSE)

  note <- res$detail[res$action == "note"]
  expect_match(note, "Config/rwe/standards is v1; rwedev implements v2")
  desc <- read.dcf(file.path(path, "DESCRIPTION"))[1, ]
  expect_identical(desc[["Config/rwe/standards"]], "v1")
})

test_that("use_rwe_standards() says what it would do, then what it did", {
  local_fake_download(local_fake_kit_tarball())
  withr::local_options(usethis.quiet = FALSE)
  path <- local_std_pkg()
  writeLines("line-width = 100", file.path(path, "air.toml"))
  writeLines("^mine$", file.path(path, ".Rbuildignore"))
  writeLines("linters: mine", file.path(path, ".lintr"))

  msgs <- capture_messages(use_rwe_standards(path))
  expect_true(any(grepl("Would add .*NEWS.md", msgs)))
  expect_true(any(grepl("Would replace .*air.toml", msgs)))
  expect_true(any(grepl("Would add 2 lines to .*Rbuildignore", msgs)))
  expect_true(any(grepl("Would set .*Config/rwe/standards", msgs)))
  expect_true(any(grepl(".lintr.* differs from the kit: kept", msgs)))
  expect_true(any(grepl("Dry run: nothing changed", msgs)))

  msgs <- capture_messages(use_rwe_standards(path, dry_run = FALSE))
  expect_true(any(grepl("Writing .*NEWS.md", msgs)))
  expect_true(any(grepl("Replacing .*air.toml", msgs)))
  expect_true(any(grepl("Adding 2 lines to .*Rbuildignore", msgs)))
  expect_true(any(grepl("Setting .*Config/rwe/standards", msgs)))
  expect_false(any(grepl("Dry run", msgs)))

  msgs <- capture_messages(use_rwe_standards(path))
  expect_true(any(grepl("5 files already match the kit", msgs)))
  expect_true(any(grepl("Nothing to change", msgs)))
})
