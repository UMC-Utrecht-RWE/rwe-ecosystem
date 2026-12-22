# Builds a tarball laid out like GitHub's download of rwe-ecosystem, with a
# few kit files, and returns its path. `templates = FALSE` leaves the
# templates/ folder out.
local_fake_kit_tarball <- function(templates = TRUE, env = parent.frame()) {
  root <- withr::local_tempdir(.local_envir = env)
  top <- file.path(root, "rwe-ecosystem-2")
  dir.create(top)
  writeLines("# readme", file.path(top, "README.md"))
  if (templates) {
    kit <- file.path(top, "templates", "r-package")
    dir.create(
      file.path(kit, "starter", ".github", "workflows"),
      recursive = TRUE
    )
    dir.create(file.path(kit, "managed"), recursive = TRUE)
    writeLines("linters: NULL", file.path(kit, "starter", ".lintr"))
    writeLines(
      c("^\\.github$", "^air\\.toml$"),
      file.path(kit, "starter", ".Rbuildignore")
    )
    writeLines(
      c("# R session files", ".Rhistory", "", ".Renviron"),
      file.path(kit, "starter", ".gitignore")
    )
    writeLines(
      c("<!-- Notes -->", "# PACKAGE (development version)"),
      file.path(kit, "starter", "NEWS.md")
    )
    writeLines(
      "on: push",
      file.path(kit, "starter", ".github", "workflows", "ci.yaml")
    )
    writeLines("[format]", file.path(kit, "managed", "air.toml"))
  }
  tarball <- file.path(root, "kit.tar.gz")
  withr::with_dir(
    root,
    utils::tar(
      tarball,
      "rwe-ecosystem-2",
      compression = "gzip",
      tar = "internal"
    )
  )
  tarball
}

# Replaces the download with a copy of `tarball` and counts the calls.
# Empties the session cache before and after the test.
local_fake_download <- function(tarball, env = parent.frame()) {
  calls <- new.env()
  calls$n <- 0L
  calls$url <- NULL
  local_mocked_bindings(
    download_kit = function(url, destfile) {
      calls$n <- calls$n + 1L
      calls$url <- url
      file.copy(tarball, destfile, overwrite = TRUE)
    },
    .env = env
  )
  local_empty_kit_cache(env)
  calls
}

local_empty_kit_cache <- function(env = parent.frame()) {
  rm(list = ls(kit_cache), envir = kit_cache)
  withr::defer(rm(list = ls(kit_cache), envir = kit_cache), envir = env)
}
