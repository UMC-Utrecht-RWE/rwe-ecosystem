# rwe-ecosystem

The shared home of the R packages that the Real-World Evidence (RWE) team at
UMC Utrecht uses to run its study pipeline. Everything the packages have in
common lives here, so they all work the same way.

| You want to | Go to |
| --- | --- |
| understand what the ecosystem is, which packages belong to it, and who decides what | [ECOSYSTEM.md](ECOSYSTEM.md) |
| change or release a package, or bring one onto the standards | [CONTRIBUTING.md](CONTRIBUTING.md) |
| start a new package | [`templates/r-package/`](templates/r-package/) and [CONTRIBUTING.md](CONTRIBUTING.md#bringing-a-package-onto-the-standards) |
| see who maintains a package | [`catalogue/`](catalogue/) |
| know why something was decided | [`decisions/`](decisions/) |
| know which rules the shared checks enforce | [docs/checks.md](docs/checks.md) |
| see what changed in the shared checks | [CHANGELOG.md](CHANGELOG.md) |

## What is here

- **Shared checks** ([`.github/workflows/`](.github/workflows/)): the GitHub
  Actions every package runs on each pull request: `R CMD check` with the
  tests, lintr and [Air](https://posit-dev.github.io/air/) formatting, test
  coverage, and the pkgdown website ([what they enforce](docs/checks.md)). A
  package calls them from one short file:
  ```yaml
  jobs:
    check:
      uses: UMC-Utrecht-RWE/rwe-ecosystem/.github/workflows/r_cmd_check.yaml@v2
  ```
  The full file to copy is
  [`templates/r-package/starter/.github/workflows/ci.yaml`](templates/r-package/starter/.github/workflows/ci.yaml).
- **Package templates** ([`templates/r-package/`](templates/r-package/)):
  `starter/` holds the files a package copies once and may adapt (`.lintr`,
  `.gitignore`, `ci.yaml`, `NEWS.md`, ...); `managed/` holds `air.toml`, which
  packages copy unchanged and the checks compare.
- **rwedev** ([`rwedev/`](rwedev/)): an R package of development tools for
  the ecosystem: create a package, bring one up to the standards, run the
  checks locally, prepare a release. See [docs/rwedev.md](docs/rwedev.md). Development use only: never list it in a package's
  `Imports`.
  ```r
  pak::pak("UMC-Utrecht-RWE/rwe-ecosystem/rwedev")
  ```
- **Catalogue and decisions** ([`catalogue/`](catalogue/),
  [`decisions/`](decisions/)): the list of packages with their maintainers,
  and a short record of each decision about the standards.

## Versions

The shared checks and templates are released together as the **standards
version**: currently `v2` (latest release `v2.0.1`). Packages use the moving
tag `@v2`, so they get fixes automatically, while a breaking change comes as a
new major version (`v3`) that each package adopts when ready. Details:
[docs/versioning.md](docs/versioning.md).
