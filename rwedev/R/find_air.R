#' Find the Air command-line tool
#'
#' Looks on the PATH first, then inside the Air extension of VS Code,
#' Positron and Cursor, where most people have Air without having installed
#' the command-line tool. With several extensions, takes the newest Air.
#'
#' @param on_path What `Sys.which("air")` finds; an argument for tests.
#' @param home The home folder holding the editors' extension folders.
#' @return The path to the Air executable, or `NULL` if there is none.
#' @noRd
find_air <- function(on_path = Sys.which("air"), home = home_dir()) {
  if (nzchar(on_path)) {
    return(unname(on_path))
  }
  exe <- if (.Platform$OS.type == "windows") "air.exe" else "air"
  editors <- c(".vscode", ".positron", ".cursor")
  pattern <- file.path(
    home,
    editors,
    "extensions",
    "posit.air-vscode-*",
    "bundled",
    "bin",
    exe
  )
  found <- Sys.glob(pattern)
  if (length(found) == 0L) {
    return(NULL)
  }
  # The extension folder is named e.g. posit.air-vscode-0.32.0-darwin-arm64
  folder <- basename(dirname(dirname(dirname(found))))
  version <- sub("^posit\\.air-vscode-([0-9]+(\\.[0-9]+)*).*$", "\\1", folder)
  found[order(numeric_version(version), decreasing = TRUE)][1]
}

home_dir <- function() {
  if (.Platform$OS.type == "windows") {
    Sys.getenv("USERPROFILE")
  } else {
    path.expand("~")
  }
}
