# What the shared checks enforce

Every package in the ecosystem runs the same automatic checks on each pull
request to `main`, on each push to `main` and on each release. This page lists
the rules those checks enforce, for standards version `v2`. Pull requests are
merged only when the checks are green ([CONTRIBUTING.md](../CONTRIBUTING.md)).

The checks enforce only what a machine can check. The team's full coding norms
(naming, logging, data handling, testing practice, and the reasons behind each
rule) are in the team's internal documentation,
[UMC-Documentation](https://github.com/UMC-Utrecht-RWE/UMC-Documentation)
(team members only), and are applied in review.

To run the same checks on your machine before you push:
`rwedev::rwe_local_ci()` (see [rwedev](../rwedev)). When a check fails,
[CONTRIBUTING.md](../CONTRIBUTING.md#when-a-check-fails) says what to do.

## The checks

| Check (job in `ci.yaml`) | Fails when | Setting a package can change |
| --- | --- | --- |
| `check`: R CMD check | R CMD check reports an error or a warning, on any of: macOS, Windows and Ubuntu with the current R, and Ubuntu with the previous R | `error-on` (fail on notes, or only on errors); `matrix` (the systems) |
| `code-quality`, lint step | lintr finds anything | the package's own `.lintr` |
| `code-quality`, style step | `air.toml` is missing or differs from the shared copy, or Air would reformat any file | none |
| `coverage` | overall test coverage is below the threshold | `threshold` (default 85%); `.covrignore` |
| `pkgdown` | the package website doesn't build | `deploy` (whether `main` publishes it) |

### R CMD check

R CMD check runs with `--as-cran --no-manual`, as
[r-lib/actions](https://github.com/r-lib/actions/tree/v2/check-r-package)
does. Among other things it fails when:

- the package doesn't build or install;
- a test fails, or an example in the documentation errors;
- the documentation doesn't match the code (for example an undocumented
  argument);
- code calls `pkg::fun()` for a package that DESCRIPTION doesn't declare.

Notes, such as an unexpected file at the package's top level, don't fail the
check by default (list such files in `.Rbuildignore`).

### lintr

The starter [`.lintr`](../templates/r-package/starter/.lintr) uses
[lintr's default rules](https://lintr.r-lib.org/reference/default_linters.html)
except two:

- `indentation_linter` is off: Air owns the layout.
- `object_usage_linter` is off: it reports false problems with data.table
  syntax.

In `tests/testthat/`, long lines are allowed (Air can't split a long test
name).

With lintr 3.3 that leaves these rules on, among others: `<-` for assignment
(`assignment_linter`), lines of at most 80 characters, snake_case names of at
most 30 characters (`object_name_linter`, `object_length_linter`), `TRUE` and
`FALSE` written out (`T_and_F_symbol_linter`), double quotes, no commented-out
code, no `== NA` (`equals_na_linter`), `seq_len()`/`seq_along()` instead of
`1:length(x)` (`seq_linter`), and no trailing whitespace. CI installs the
current lintr, so its default set can grow with new lintr releases.

A package may change its `.lintr`, but the starter is the standard.

### Air formatting

[Air](https://posit-dev.github.io/air/) formats the code, with the settings
in the shared [`air.toml`](../templates/r-package/managed/air.toml):

- lines of at most 80 characters;
- 2-space indentation with spaces;
- line breaks you add inside calls are kept (`persistent-line-breaks`);
- Air's default exclusions, for example `renv/` and generated files such as
  `RcppExports.R`.

The check fails if the package's `air.toml` isn't identical to the shared
copy at `v2`, or if `air format . --check` would change any file. Run
`air format .` (or turn on format-on-save in your editor) before pushing.

### Test coverage

[covr](https://covr.r-lib.org) measures the share of the package's code that
the tests run. The check fails when the overall percentage is below the
package's `threshold` (85% by default) and lists the files below it. Files
in `.covrignore` don't count; the starter excludes `R/zzz.R`,
`R/deprecated.R`, `R/import-standalone-*.R` and `inst/scripts/`.

### pkgdown website

The website must build with [pkgdown](https://pkgdown.r-lib.org). If
`_pkgdown.yml` has a `reference:` section, every exported function must be
listed in it. On pushes to `main` and on releases the site is published to the
`gh-pages` branch; on pull requests it is only built.

## Not checked automatically

These are standards too, but no check enforces them. Reviewers look for them,
and some rwedev functions help:

| Standard | Help |
| --- | --- |
| `NEWS.md` has an entry for each user-visible change | the pull request template; `rwedev::rwe_release()` refuses a release without entries |
| Release tags are `vX.Y.Z`, match DESCRIPTION and are on `main` | `rwedev::rwe_release()` |
| DESCRIPTION: `Authors@R` with one `cre`, `URL`, `BugReports`, `Config/rwe/standards` | `rwedev::use_rwe_standards()` reports them |
| The starter files are in place (`.gitignore`, `.Rbuildignore`, ...) | `rwedev::use_rwe_standards()` |
| Naming, logging, data.table, test structure and the rest of the team's norms | review, and the internal documentation |

The optional pre-commit hooks in
[`.pre-commit-config.yaml`](../templates/r-package/starter/.pre-commit-config.yaml)
run Air, lintr and a few more checks (for example that every `pkg::fun()`
has `pkg` in DESCRIPTION) on each commit, on machines where they are set up.
