test_that("rwe_kit() downloads the kit at the standards version", {
  calls <- local_fake_download(local_fake_kit_tarball())

  kit <- rwe_kit()

  expect_true(dir.exists(file.path(kit, "starter")))
  expect_true(file.exists(file.path(kit, "managed", "air.toml")))
  expect_identical(
    calls$url,
    paste0(
      "https://codeload.github.com/UMC-Utrecht-RWE/rwe-ecosystem/tar.gz/",
      rwe_standards_version()
    )
  )
})

test_that("rwe_kit() downloads once per ref and session, unless refreshed", {
  calls <- local_fake_download(local_fake_kit_tarball())

  first <- rwe_kit("v2")
  expect_identical(rwe_kit("v2"), first)
  expect_identical(calls$n, 1L)

  rwe_kit("main")
  expect_identical(calls$n, 2L)

  rwe_kit("v2", refresh = TRUE)
  expect_identical(calls$n, 3L)
})

test_that("rwe_kit() downloads again if the cached folder is gone", {
  calls <- local_fake_download(local_fake_kit_tarball())

  unlink(rwe_kit("v2"), recursive = TRUE)
  rwe_kit("v2")

  expect_identical(calls$n, 2L)
})

test_that("rwe_kit() explains a failed download", {
  local_empty_kit_cache()
  local_mocked_bindings(
    download_kit = function(url, destfile) stop("cannot open URL")
  )
  expect_error(
    rwe_kit("v9"),
    "Could not download the RWE starter kit \\(rwe-ecosystem at 'v9'\\).*cannot open URL"
  )

  local_mocked_bindings(
    download_kit = function(url, destfile) warning("HTTP status was '404'")
  )
  expect_error(rwe_kit("v9"), "'v9' is a tag or branch")
})

test_that("rwe_kit() fails clearly if the ref has no starter kit", {
  local_fake_download(local_fake_kit_tarball(templates = FALSE))

  expect_error(rwe_kit("v1"), "'v1' has no templates/r-package/ folder")
})

test_that("rwe_kit_files() lists starter and managed files, hidden ones too", {
  local_fake_download(local_fake_kit_tarball())

  files <- rwe_kit_files()

  expect_identical(
    files$file,
    c(".github/workflows/ci.yaml", ".lintr", "NEWS.md", "air.toml")
  )
  expect_identical(files$kind, c("starter", "starter", "starter", "managed"))
  expect_true(all(file.exists(files$path)))
})

test_that("the real kit downloads from GitHub", {
  # Not skip_if_offline(): it also skips outside devtools::test(), and
  # rwedev never goes to CRAN. This runs wherever there is internet.
  skip_if_not_installed("curl")
  online <- !is.null(curl::nslookup("codeload.github.com", error = FALSE))
  skip_if_not(online, "No internet connection")
  local_empty_kit_cache()

  files <- rwe_kit_files()

  expect_true("air.toml" %in% files$file[files$kind == "managed"])
  expect_true(".github/workflows/ci.yaml" %in% files$file)
})

test_that("copy_kit_files() fills in the package name and keeps existing files", {
  local_fake_download(local_fake_kit_tarball())
  path <- withr::local_tempdir()
  writeLines("mine", file.path(path, ".lintr"))

  copied <- copy_kit_files(path, "mypkg")

  expect_identical(copied$written, c(TRUE, FALSE, TRUE, TRUE))
  expect_identical(readLines(file.path(path, ".lintr")), "mine")
  expect_identical(
    readLines(file.path(path, "NEWS.md")),
    c("<!-- Notes -->", "# mypkg (development version)")
  )
  expect_true(file.exists(file.path(path, ".github", "workflows", "ci.yaml")))
})

test_that("copy_kit_files() copies managed files byte for byte", {
  local_fake_download(local_fake_kit_tarball())
  path <- withr::local_tempdir()

  copy_kit_files(path, "PACKAGE_is_not_replaced_here")

  kit <- rwe_kit_files()
  air <- kit$path[kit$file == "air.toml"]
  expect_identical(
    readBin(file.path(path, "air.toml"), "raw", 1e4),
    readBin(air, "raw", 1e4)
  )
})
