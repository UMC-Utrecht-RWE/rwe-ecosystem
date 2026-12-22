#' Create a new package that follows the RWE standards
#'
#' Creates a package with [usethis::create_package()], then adds what every
#' RWE package starts with:
#'
#' - the files of the RWE starter kit (CI workflow, Air and lintr settings,
#'   `.gitignore`, `NEWS.md`, ...), read from rwe-ecosystem at the standards
#'   version;
#' - the package documentation file (`R/<package>-package.R`);
#' - testthat, edition 3, with a first test that the package loads, so the
#'   checks are green from the first push;
#' - the GNU GPL version 3 licence, unless `license = "none"`;
#' - in DESCRIPTION, the standards version (`Config/rwe/standards`) and the
#'   GitHub addresses (`URL`, `BugReports`);
#' - a local git repository on branch `main`.
#'
#' The kit files and `Config/rwe/standards` are written by the same code as
#' [use_rwe_standards()] uses for an existing package.
#'
#' Nothing is committed and nothing goes to GitHub: review the files, then
#' make the first commit yourself.
#'
#' @param path Folder to create. Its name becomes the package name. It must
#'   not exist yet, or be empty.
#' @param fields Named list of DESCRIPTION fields, such as `Title`,
#'   `Description` or `Authors@R`. They replace the defaults set here and by
#'   usethis.
#' @param license `"gpl3"` for the GNU GPL version 3 (the default), or
#'   `"none"` to choose a licence later.
#' @param organisation GitHub organisation the repository will belong to.
#'   Used for `URL`, `BugReports` and the pkgdown site address.
#' @param open If `TRUE`, open the new package in a new session, as
#'   [usethis::create_package()] does.
#' @return The path of the new package, invisibly.
#' @export
#' @examples
#' \dontrun{
#' create_rwe_package(
#'   "~/repos/mypkg",
#'   fields = list(Title = "Tools for Something")
#' )
#' }
create_rwe_package <- function(
  path,
  fields = list(),
  license = c("gpl3", "none"),
  organisation = "UMC-Utrecht-RWE",
  open = interactive()
) {
  license <- match.arg(license)
  # list.files() of a folder that doesn't exist is empty too
  if (length(list.files(path, all.files = TRUE, no.. = TRUE)) > 0L) {
    msg <- "'%s' isn't empty. create_rwe_package() only starts new packages."
    stop(sprintf(msg, path), call. = FALSE)
  }
  # Download the kit first, so a failed download leaves nothing behind
  rwe_kit_files()

  package <- basename(path)
  repo <- sprintf("https://github.com/%s/%s", organisation, package)
  site <- sprintf("https://%s.github.io/%s/", tolower(organisation), package)
  defaults <- list(
    URL = paste(repo, site, sep = ", "),
    BugReports = paste0(repo, "/issues")
  )
  fields <- utils::modifyList(defaults, fields)
  usethis::create_package(path, fields, rstudio = FALSE, open = FALSE)
  usethis::local_project(path, setwd = FALSE)

  # The kit files and the standards field, written the way
  # use_rwe_standards() writes them in an existing package. Its notes
  # (licence, authors) are about usethis's placeholders, so they're left out.
  plan <- plan_rwe_standards(path)
  plan <- Filter(is_change, plan)
  run_plan(path, plan, dry_run = FALSE)
  usethis::use_package_doc(open = FALSE)
  usethis::use_testthat(3)
  write_smoke_test(path, package)
  if (license == "gpl3") {
    usethis::use_gpl3_license()
  }
  git_init_main(path)

  say(c(
    "Next:",
    "*" = "Fill in {.field Title}, {.field Description} and
      {.field Authors@R} (one person with role {.val cre}) in DESCRIPTION.",
    "*" = "Give AI coding tools the RWE norms:
      {.code rwedev::use_rwe_conventions()} (needs access to
      UMC-Documentation).",
    "*" = "Review the files and make the first commit.",
    "*" = "Create the repository on GitHub:
      {.code usethis::use_github(organisation = \"{organisation}\")}."
  ))
  if (open) {
    usethis::proj_activate(path)
  }
  invisible(path)
}

# R CMD check fails when tests/testthat/ holds no test, so a new package
# starts with one: that it loads.
write_smoke_test <- function(path, package) {
  file <- sprintf("test-%s-package.R", package)
  writeLines(
    c(
      sprintf('test_that("%s loads", {', package),
      sprintf('  expect_true(requireNamespace("%s", quietly = TRUE))', package),
      "})"
    ),
    file.path(path, "tests", "testthat", file)
  )
  say(c(v = "Writing {.path tests/testthat/{file}}."))
}

# gert can't name the first branch, and libgit2 would call it "master";
# pointing HEAD at main is what `git init -b main` does.
git_init_main <- function(path) {
  gert::git_init(path)
  writeLines("ref: refs/heads/main", file.path(path, ".git", "HEAD"))
  say(c(v = "Initialising a git repository on branch {.val main}."))
}

# Messages follow usethis: silent when `options(usethis.quiet = TRUE)`.
say <- function(text, env = parent.frame()) {
  if (!is_quiet()) {
    cli::cli_bullets(text, .envir = env)
  }
}

is_quiet <- function() {
  isTRUE(getOption("usethis.quiet"))
}
