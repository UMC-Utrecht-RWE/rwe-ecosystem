# rwedev 0.0.0.9000

* New `rwe_release()` prepares a package release: it checks that NEWS.md has
  entries and the version isn't tagged yet, runs `rwe_local_ci()`, sets the
  version in DESCRIPTION and NEWS.md (dropping empty sections), and prints
  the tag and GitHub release steps. It never commits, tags or pushes, and is
  a dry run unless `dry_run = FALSE`.
* New `use_rwe_conventions()` gives AI coding tools the team's norms: it
  writes the summary of the norms (from a private repository, read with
  your GitHub login) into `AGENTS.md`, adds a `CLAUDE.md` pointing to it if
  there is none, and hides both from git in `.git/info/exclude`, so the
  private text is never committed. Packages get the summary without the
  study folder section.
* New `use_rwe_standards()` brings an existing package up to the RWE
  standards. By default it only reports what it would change; with
  `dry_run = FALSE` it adds missing kit files, replaces a different
  `air.toml`, adds only the missing lines to `.Rbuildignore` and
  `.gitignore`, and sets `Config/rwe/standards`. Starter files the package
  has adapted are kept and listed; authors and licence are reported, never
  changed. `create_rwe_package()` now writes its files through it.
* New `rwe_local_ci()` runs the shared CI's checks on your machine before
  you push: `air.toml` against the managed copy, Air formatting, lintr,
  R CMD check and test coverage, with the package's own settings from its
  `ci.yaml`. It finds Air on the PATH or in the VS Code, Positron or Cursor
  extension, runs every check even after one fails, and changes nothing in
  the package.
* New `create_rwe_package()` creates a package that follows the RWE
  standards: the starter kit at the standards version, the package
  documentation file, testthat (edition 3) with a first test, the GNU GPL
  version 3 licence (or none, with `license = "none"`), the standards version
  and GitHub addresses in DESCRIPTION, and a local git repository on branch
  `main`. It commits nothing and creates nothing on GitHub. The new package
  passes the shared CI checks on its first push.
* Internal template fetcher: `rwe_kit()` downloads rwe-ecosystem's
  `templates/r-package/` folder at the standards tag (one download per R
  session, with a clear error when offline or when the tag doesn't exist),
  and `rwe_kit_files()` lists its starter and managed files. The functions
  that set up and check packages will read the templates through it.
* Follows RWE standards `v2` (`Config/rwe/standards: v2`) and has the managed
  `air.toml`.
* No templates are bundled in the package: the templates in rwe-ecosystem's
  `templates/` folder are the only source.
* `rwe_standards_version()` returns `"v2"`, the version of the RWE standards
  this release implements.
