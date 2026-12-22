# Contributing

How to change a package in the RWE ecosystem, release it, bring a new package
onto the standards, and change the standards themselves. For what the
ecosystem is and who decides what, see the [charter](ECOSYSTEM.md).

## Before you start (once per machine)

- R, with devtools, lintr and testthat installed.
- [Air](https://posit-dev.github.io/air/), the code formatter: the command-line
  tool, or the extension for VS Code, Positron or RStudio. With the extension,
  turn on format on save; the package's `.vscode/settings.json` does that for
  VS Code.
- Optional: the pre-commit hooks in the package's `.pre-commit-config.yaml`,
  which run Air and lintr on every commit (setup steps at the top of that
  file).

## Changing a package

1. **Start from an issue.** Describe the problem or the change, so there is a
   number to refer to.
2. **Branch from `main`.** Name the branch after the issue:
   `issue-24-negative-value-fix`.
3. **Make the change, with its tests.** Tests are required in packages.
4. **Add a line to `NEWS.md`** under the development version, written for
   users: what changed and what they need to do, with the issue number. Leave
   out changes users can't see (CI, refactoring, internal tests).
5. **Check locally before pushing:**
   ```bash
   air format .
   ```
   ```r
   devtools::document()      # commit any changes to man/ and NAMESPACE
   lintr::lint_package()
   devtools::check()         # also runs the tests
   ```
   Or, with [rwedev](rwedev) installed, run the same checks as CI in one go
   (`air.toml`, Air, lintr, `R CMD check`, coverage against the package's
   threshold): `rwedev::rwe_local_ci()`. It changes nothing in the package,
   so run `devtools::document()` first.
6. **Open a pull request** to `main`. Give it a descriptive title (never
   "update" or "some changes") and fill in the checklist in the template.
7. **Wait for green checks and a review.** The shared checks run on every pull
   request: `R CMD check` with the tests, lintr and Air formatting, test
   coverage, and the pkgdown website. A reviewer named in the
   [catalogue](catalogue/maintainers.yml) reviews; the package owner merges.

### When a check fails

The rules each check enforces are listed in [docs/checks.md](docs/checks.md).

| Check | Usually means | Fix |
| --- | --- | --- |
| `check` | an error or warning in `R CMD check`, or a failing test | run `devtools::check()` and read the first problem it reports |
| `code-quality`, lint step | a lintr rule is broken | run `lintr::lint_package()`; it lists file and line |
| `code-quality`, style step | a file isn't formatted | run `air format .` and commit the result |
| `code-quality`, `air.toml` step | the package's `air.toml` differs from the shared one | replace it with [`templates/r-package/managed/air.toml`](templates/r-package/managed/air.toml); never edit it |
| `coverage` | test coverage fell below the package's threshold | add tests for the lines the job lists |
| `pkgdown` | the website doesn't build | run `pkgdown::build_site()` locally |

## Releasing a package

The package owner releases.

With [rwedev](rwedev), `rwedev::rwe_release("minor")` shows what steps 2 and
3 would do, and `rwedev::rwe_release("minor", dry_run = FALSE)` does them
after running the CI checks locally. It refuses a version that is already
tagged or a `NEWS.md` without entries, and prints steps 4 and 5 with the
exact tag. It never commits, tags or pushes. By hand:

1. Make sure `main` is green.
2. Choose the new version with [semantic versioning](https://semver.org):
   - **patch** (`1.2.3` → `1.2.4`): bug fixes only;
   - **minor** (`1.2.3` → `1.3.0`): new features, nothing breaks;
   - **major** (`1.2.3` → `2.0.0`): something users rely on changes or goes
     away.
3. In a pull request: set `Version:` in DESCRIPTION, and in `NEWS.md` rename
   `# <package> (development version)` to `# <package> 1.3.0`, deleting the
   empty sections. Merge it.
4. Tag the merge commit on `main` with the same version, prefixed with `v`,
   and publish a GitHub release from it:
   ```bash
   git switch main && git pull
   git tag v1.3.0
   git push origin v1.3.0
   ```
   The tag must be exactly `vX.Y.Z`, match DESCRIPTION, and be on `main`.
   Never move or delete a tag once pushed: studies install packages by tag.
5. Start a new `# <package> (development version)` block at the top of
   `NEWS.md` for the next changes.

## Bringing a package onto the standards

For a new package, or one that doesn't use the shared checks yet. Work in a
pull request.

With [rwedev](rwedev), a new package starts with all of this in place:
`rwedev::create_rwe_package("path/to/pkg")`. For an existing package,
`rwedev::use_rwe_standards()` shows what steps 1 to 3 would change, and
`rwedev::use_rwe_standards(dry_run = FALSE)` does it: it adds missing files,
replaces a different `air.toml`, adds only the missing lines to
`.Rbuildignore` and `.gitignore`, and sets `Config/rwe/standards`. Files the
package has adapted (such as `ci.yaml` or `NEWS.md`) are kept and listed for
you to compare. Then continue from step 4. By hand:

1. **Copy the starter files** from
   [`templates/r-package/starter/`](templates/r-package/starter/), including the
   hidden ones (`.lintr`, `.gitignore`, `.Rbuildignore`, `.covrignore`,
   `.github/`, `.vscode/`). Where the package already has a file, merge the
   two and keep its own lines. Replace `PACKAGE` in `_pkgdown.yml` and
   `NEWS.md`.
2. **Copy [`templates/r-package/managed/air.toml`](templates/r-package/managed/air.toml)
   unchanged.** The checks compare it with the shared copy.
3. **Edit DESCRIPTION:** `Authors@R` with exactly one `cre`, `URL` and
   `BugReports`, `Config/rwe/standards: v2`, and `Config/testthat/edition: 3`.
4. **Reformat:** remove any `# styler: off`/`on` markers, run `air format .`
   until `air format . --check` passes, then fix what `lintr::lint_package()`
   reports.
5. **Commit the reformat on its own** and add its commit ID to
   `.git-blame-ignore-revs`, so `git blame` skips it.
6. If the package's test coverage is still low, set a lower `threshold:` for
   the `coverage` job in `.github/workflows/ci.yaml`, and raise it as tests are
   added.
7. **Add the package** to [`catalogue/packages.yml`](catalogue/packages.yml).

A package moving from the shared checks `@v1` to `@v2` follows the migration
steps in the [changelog](CHANGELOG.md) (`[2.0.0]` section).

## Changing this repository

Changes here reach every package, so they follow the decision process in the
[charter](ECOSYSTEM.md#how-decisions-are-made).

- **Propose first** in an issue, unless the change is a small fix.
- **Work in a pull request to `main`.** Direct pushes to `main` are blocked.
- **Add an entry to [`CHANGELOG.md`](CHANGELOG.md)** under `[Unreleased]`.
  Changes to the `rwedev` package go in [`rwedev/NEWS.md`](rwedev/NEWS.md)
  instead.
- **Know what kind of release the change needs:**

  | Change | Release |
  | --- | --- |
  | a bug fix in a shared workflow | patch (`v2.0.2`) |
  | a new optional input to a shared workflow | minor (`v2.1.0`) |
  | a different default, a removed input or job, or any change to the managed `air.toml` | **major** (`v3.0.0`): packages must change |
  | a starter file | none: packages copied it once, so nothing breaks |

- **Merging is not releasing.** Packages run the shared checks at the moving
  tag (`@v2`), not at `main`. A change reaches them only when the coordinator
  tags a release and moves `v2`, following
  [docs/versioning.md](docs/versioning.md). Fixed tags (`v2.0.1`) never move.
