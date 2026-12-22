# The starter kit is the templates/r-package/ folder of rwe-ecosystem.
# rwedev bundles no copy of it: it downloads the folder at a standards tag,
# once per R session, and every other function reads the files from there.

kit_repo <- "UMC-Utrecht-RWE/rwe-ecosystem"

# Downloaded kits, one folder per ref, for the rest of the session.
kit_cache <- new.env(parent = emptyenv())

#' Local copy of the RWE starter kit
#'
#' Downloads rwe-ecosystem at `ref` (about 10 kB) and returns the path to its
#' `templates/r-package/` folder. The download is kept for the rest of the
#' R session, so later calls with the same `ref` don't download again.
#'
#' @param ref Tag or branch of rwe-ecosystem to read. Defaults to the
#'   standards version, the tag the shared CI reads from.
#' @param refresh If `TRUE`, download again even if this session already has
#'   a copy.
#' @return Path to a folder with the subfolders `starter/` (files a package
#'   starts from and may adapt) and `managed/` (files a package must keep
#'   identical).
#' @noRd
rwe_kit <- function(ref = rwe_standards_version(), refresh = FALSE) {
  cached <- kit_cache[[ref]]
  if (!refresh && !is.null(cached) && dir.exists(cached)) {
    return(cached)
  }

  url <- sprintf("https://codeload.github.com/%s/tar.gz/%s", kit_repo, ref)
  tarball <- tempfile("rwe-kit-", fileext = ".tar.gz")
  on.exit(unlink(tarball), add = TRUE)
  tryCatch(
    download_kit(url, tarball),
    error = function(e) kit_download_failed(ref, url, e),
    warning = function(w) kit_download_failed(ref, url, w)
  )

  exdir <- tempfile("rwe-kit-")
  utils::untar(tarball, exdir = exdir)
  # GitHub puts everything in one top folder, e.g. rwe-ecosystem-2/
  top <- list.dirs(exdir, recursive = FALSE)
  kit <- file.path(top[1], "templates", "r-package")
  if (length(top) != 1L || !dir.exists(kit)) {
    msg <- "rwe-ecosystem at '%s' has no templates/r-package/ folder."
    stop(sprintf(msg, ref), call. = FALSE)
  }

  kit_cache[[ref]] <- normalizePath(kit, winslash = "/")
  kit_cache[[ref]]
}

#' Files in the RWE starter kit
#'
#' @inheritParams rwe_kit
#' @return A data frame with one row per file, sorted by `file`: `file`, the
#'   path the file has in a package (e.g. `.github/workflows/ci.yaml`);
#'   `kind`, `"starter"` or `"managed"`; and `path`, where the downloaded copy
#'   is on this machine.
#' @noRd
rwe_kit_files <- function(ref = rwe_standards_version()) {
  kit <- rwe_kit(ref)
  rows <- lapply(c("starter", "managed"), function(kind) {
    files <- list.files(
      file.path(kit, kind),
      recursive = TRUE,
      all.files = TRUE,
      no.. = TRUE
    )
    data.frame(
      file = files,
      kind = rep(kind, length(files)),
      path = file.path(kit, kind, files),
      stringsAsFactors = FALSE
    )
  })
  files <- do.call(rbind, rows)
  # Byte order, so the result is the same in every locale
  files <- files[order(files$file, method = "radix"), , drop = FALSE]
  rownames(files) <- NULL
  files
}

#' Copy the starter kit into a package
#'
#' Writes each kit file the package doesn't have yet. In starter files the
#' placeholder `PACKAGE` becomes the package name; managed files are copied
#' byte for byte, since CI compares them with the kit. Files that already
#' exist are left alone.
#'
#' @param path The package's folder.
#' @param package The package name.
#' @inheritParams rwe_kit
#' @return The rows of `rwe_kit_files()` (`file`, `kind`) and `written`:
#'   `TRUE` for each file written, `FALSE` for each that already existed.
#' @noRd
copy_kit_files <- function(path, package, ref = rwe_standards_version()) {
  files <- rwe_kit_files(ref)
  target <- file.path(path, files$file)
  files$written <- !file.exists(target)
  for (i in which(files$written)) {
    dir.create(dirname(target[i]), recursive = TRUE, showWarnings = FALSE)
    file.copy(files$path[i], target[i])
    if (files$kind[i] == "starter") {
      fill_placeholder(target[i], package)
    }
  }
  files[c("file", "kind", "written")]
}

fill_placeholder <- function(file, package) {
  text <- readChar(file, file.size(file), useBytes = TRUE)
  if (grepl("PACKAGE", text, fixed = TRUE)) {
    text <- gsub("PACKAGE", package, text, fixed = TRUE, useBytes = TRUE)
    writeChar(text, file, eos = NULL, useBytes = TRUE)
  }
}

# A separate function so tests can replace the download.
download_kit <- function(url, destfile) {
  utils::download.file(url, destfile, mode = "wb", quiet = TRUE)
}

kit_download_failed <- function(ref, url, cond) {
  msg <- paste0(
    "Could not download the RWE starter kit (rwe-ecosystem at '%s') ",
    "from %s: %s\n",
    "Check the internet connection, and that '%s' is a tag or branch of ",
    "rwe-ecosystem."
  )
  stop(sprintf(msg, ref, url, conditionMessage(cond), ref), call. = FALSE)
}
