# rwedev: ideas and roadmap

`rwedev` (in [`rwedev/`](../rwedev)) is the R package that creates, checks and updates packages against the RWE ecosystem standards. This page collects the ideas worth pursuing for it, including those already (partly) implemented, so the scope is agreed before the code grows.

Status: **done**, **partial** (exists but needs work), **parked** (written, then set aside for now; not in the package) or **idea** (not started).

## 1. Principles

| Principle                                                                                                   | Why                                                                                                                                                                                                          |
| ----------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **Development use only.** Never in the `Imports` of a domain package, like devtools.                        | Otherwise every package pulls in tools it doesn't need (the picard problem). Runtime helpers (logging setup, `assert_has_columns()`, the SQL runner) belong in a core package instead.                       |
| **One source of truth for templates:** [`templates/r-package/`](../templates/r-package) in this repository. | rwedev does not ship its own copy. It fetches the templates from GitHub at the standards tag (e.g. `v2`), as `code_quality.yaml` already does for `air.toml`. Copies drift.                                  |
| **Standards version = workflow major tag.**                                                                 | A package declares `Config/rwe/standards: v2` and calls the workflows `@v2`; both mean the same rules. rwedev has its own version (`0.0.0.9000`, then `0.1.0`, ...) and records changes in `rwedev/NEWS.md`. |
| **Checking never writes; installing says what it did.**                                                     | Safe to run the check in CI and on someone else's package.                                                                                                                                                   |
| **Light dependencies.** `cli`, `usethis`, `gh` are fine; nothing heavier.                                   | It is installed on every developer's machine.                                                                                                                                                                |

## 2. Core: create, check, install

| Function                    | What it does                                                        | Writes?         | Status     |
| --------------------------- | ------------------------------------------------------------------- | --------------- | ---------- |
| `check_rwe_standards(path)` | Report of pass / warn / fail / skip per check; `fail = TRUE` for CI | never           | **parked** |
| `use_rwe_standards(path)`   | Install the RWE configuration files into an existing package        | yes             | **done**   |
| `create_rwe_package(path)`  | `usethis::create_package()` followed by `use_rwe_standards()`       | yes, new folder | **done**   |
| `rwe_local_ci(path)`        | Runs the shared CI's checks locally, before a push                  | never           | **done**   |
| `use_rwe_conventions(path)` | Gives AI coding tools the team's norms (local, never committed)     | local files     | **done**   |
| `rwe_release(which, path)`  | Prepares a release: version, NEWS.md, checks, then the tag steps    | yes             | **done**   |

### 2.1 `check_rwe_standards()`

Parked. The first version checked DESCRIPTION, required files, managed files, tests, hygiene, code rules and release tags. To bring it to standards `v2`:

- **Managed:** `air.toml` identical to `templates/r-package/managed/` at the tag.
- **Starter:** `.lintr`, `.gitignore`, `.Rbuildignore` exist and contain the required lines (e.g. `^air\.toml$`), instead of being identical.
- **CI:** `ci.yaml` calls the four shared workflows at `@v2`, instead of being identical to a template (packages are meant to change its `with:` inputs).
- Read templates from the shared fetcher (section 2.4), not `inst/templates/`.

### 2.2 `use_rwe_standards()`

The writing counterpart of `check_rwe_standards()`: the check only reports what is missing, this puts it in place.

Status: **done**. `use_rwe_standards(path, dry_run = TRUE)` compares the package with the starter kit at the standards version and reports one line per change; nothing is written until `dry_run = FALSE`. When a file already exists:

| File in the package                          | What happens                                                      |
| -------------------------------------------- | ----------------------------------------------------------------- |
| missing                                      | added from the kit (`PACKAGE` filled in)                          |
| managed (`air.toml`), different              | replaced: CI fails on any difference                              |
| `.Rbuildignore`, `.gitignore`                | the kit's missing lines are added at the end, under a comment; the package's own lines stay. `^.github$` and `^\.github$` count as the same line |
| any other starter file, different            | kept and listed, to compare by hand (packages adapt `ci.yaml`, `NEWS.md`, `_pkgdown.yml`) |
| DESCRIPTION                                  | `Config/rwe/standards` added if missing. Another version (e.g. `v1`) is reported, not changed: that is a migration. `Authors@R` (one `cre`) and the licence are reported, never changed |

Running it twice changes nothing the second time. `create_rwe_package()` writes its kit files through the same code.

### 2.3 `create_rwe_package()`

Thin wrapper, so new and existing packages get their files the same way. Fills `PACKAGE` in the starter files and sets `Authors@R` with one `cre`.

Status: **done**. `create_rwe_package(path, fields, license, organisation, open)` runs `usethis::create_package()`, then adds the starter kit at the standards version (with `PACKAGE` filled in), the package documentation file, testthat edition 3 with a first test that the package loads, the GNU GPL version 3 licence (`license = "none"` to choose later; the licence is not enforced), `Config/rwe/standards`, `URL` and `BugReports`, and a local git repository on branch `main`. It commits nothing and creates nothing on GitHub; it ends by listing the next steps (fill in Title, Description and `Authors@R`; first commit; `usethis::use_github()`). A package it creates passes every check of the shared CI on its first push. It writes the kit files through the same internal function that `use_rwe_standards()` will use, so new and existing packages get their files the same way. It does not wait for `use_rwe_standards()`: a new folder has no existing files to decide about.

### 2.4 Template fetcher (internal)

One function used by all of the above: downloads a template from `UMC-Utrecht-RWE/rwe-ecosystem` at the standards tag, caches it for the session, and fails with a clear message when offline.

Status: **done** (internal). `rwe_kit(ref)` downloads the repository at `ref` (default: the standards version) as one archive of about 10 kB and returns the local `templates/r-package/` folder; `rwe_kit_files(ref)` lists each file with its place in a package and whether it is a starter or a managed file. Templates only reach this function once they are in a release: files merged to `main` but not yet tagged are not fetched.

### 2.5 `rwe_local_ci()`

Runs, on the developer's machine, the checks the shared CI runs on GitHub, with the same settings: `air.toml` identical to the managed copy at the standards version, `air format . --check`, `lintr::lint_package()`, `R CMD check` with CI's arguments (failing at the package's `error-on` level), and coverage against the package's `threshold`. The package's settings come from its `.github/workflows/ci.yaml`; without one, the shared workflows' defaults apply (85%, warnings). Every check runs even after one fails, and the result is one pass/fail/skip line per check. `steps` runs a subset, e.g. `steps = c("air_format", "lint")` for a quick check.

Air is taken from the PATH or, failing that, from the VS Code, Positron or Cursor extension (the newest one), so most people need no extra install. Without Air, that check is skipped and says how to install it. lintr, rcmdcheck and covr are suggested packages: a check whose package is missing fails and names it.

It writes nothing in the package (R CMD check and coverage work in temporary folders). It is one machine, not CI's four configurations, and it uses the locally installed Air and packages.

Status: **done**.

### 2.6 `use_rwe_conventions()`

Writes the team's summary of the coding norms into `AGENTS.md`, the instructions file most AI coding tools read, and creates a `CLAUDE.md` holding `@AGENTS.md` for Claude Code if there is none. The summary lives in a private documentation repository and is read with the developer's own GitHub login; without access, nothing is written and rwedev says so.

The text must never reach a public repository, so rwedev hides `AGENTS.md` (and a `CLAUDE.md` it created) from git through the clone's `.git/info/exclude`, which changes no shared file, and refuses to run if `AGENTS.md` is already committed. In a package it also lists both files in `.Rbuildignore`. An `AGENTS.md` rwedev didn't write is never changed; an existing `CLAUDE.md` is never changed either (rwedev says to add `@AGENTS.md` to it).

The summary covers packages and study projects. A package gets it without the section on the study folder structure; a study gets all of it. If that section can't be found (the page changed), rwedev installs the whole page and says so. Running it again updates the copy.

Status: **done**.

### 2.7 `rwe_release()`

Prepares a package release as [CONTRIBUTING.md](../CONTRIBUTING.md) describes it. `rwe_release("patch" | "minor" | "major")` checks that `NEWS.md` has entries under `# <package> (development version)` and that the new version isn't tagged yet (locally or on GitHub), reports tags above it, runs `rwe_local_ci()`, then sets `Version:` in DESCRIPTION and renames the NEWS.md heading to the version, dropping its empty sections. It prints the rest: the pull request, the `vX.Y.Z` tag on `main`, the GitHub release (`usethis::use_github_release()`) and the next development block. It never commits, tags or pushes.

By default it is a dry run that changes nothing and skips the checks. When DESCRIPTION and the top NEWS.md heading already name the same untagged version, the release counts as prepared: `rwe_release()` without `which` checks it and prints the remaining steps. When they disagree, it stops, which catches a DESCRIPTION that doesn't match the release. New versions are always `X.Y.Z` (a development part such as `.9000` is dropped; `1.5` becomes `1.5.1` for a patch).

Status: **done**.

## 3. Keeping packages up to date

| Idea                          | What it does                                                                                                                        | Status   |
| ----------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- | -------- |
| `update_rwe_managed()`        | Refresh `air.toml` (and future managed files) from the tag                                                                          | **idea** |
| `migrate_rwe_standards("v3")` | Automate the migration steps listed in [`CHANGELOG.md`](../CHANGELOG.md) for a major release, then print what is left to do by hand | **idea** |

## 4.The ecosystem as a whole

These read [`catalogue/packages.yml`](../catalogue/packages.yml) and
[`catalogue/maintainers.yml`](../catalogue/maintainers.yml), so they wait until
the catalogue is filled in.

| Idea                | What it does                                                            | Status   |
| ------------------- | ----------------------------------------------------------------------- | -------- |
| CODEOWNERS          | Generate each package's CODEOWNERS from the catalogue                   | **idea** |
| Ecosystem status    | Which standards version each package follows, and its last check result | **idea** |
| Dependency map      | Which ecosystem packages depend on which                                | **idea** |
| rwedev not imported | Flag any package with rwedev in `Imports`                               | **idea** |

## 5. rwedev itself

| Item                                                                                                                                  | Status                                                                                                                                 |
| ------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| Follows the standards (`Config/rwe/standards: v2`, managed `air.toml`)                                                                | **done**                                                                                                                               |
| CI: [`rwedev.yaml`](../.github/workflows/rwedev.yaml) runs the shared workflows from the same commit with `working-directory: rwedev` | **done**                                                                                                                               |
| Release tags with a prefix, e.g. `rwedev-v0.1.0`, because `v1`/`v2` in this repository are the workflow tags                          | **idea**                                                                                                                               |
| pkgdown site                                                                                                                          | **idea** (would need a `working-directory` input on `pkgdown.yaml` and somewhere to publish that isn't this repository's GitHub Pages) |
| Install instructions: `pak::pak("UMC-Utrecht-RWE/rwe-ecosystem/rwedev")` in the README                                                | **done**                                                                                                                               |
