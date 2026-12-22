
<!-- README.md is generated from README.Rmd. Please edit that file -->

# rwedev

Development tools for the RWE package ecosystem: create, update and
check packages against the shared standards. Development use only: never
list rwedev in the Imports of a domain package.

`create_rwe_package()` starts a new package with everything the standards
ask for, `use_rwe_standards()` brings an existing one up to them,
`rwe_local_ci()` runs the shared CI's checks before you push,
`use_rwe_conventions()` gives AI coding tools the team's norms,
`rwe_release()` prepares a release, and
`rwe_standards_version()` returns the version of the RWE
standards rwedev implements. The planned tools and their status are in
[docs/rwedev.md](https://github.com/UMC-Utrecht-RWE/rwe-ecosystem/blob/main/docs/rwedev.md).

## Installation

``` r
pak::pak("UMC-Utrecht-RWE/rwe-ecosystem/rwedev")
```

## Usage

Start a new package (it doesn’t commit or create anything on GitHub):

``` r
rwedev::create_rwe_package(
  "~/repos/mypkg",
  fields = list(Title = "Tools for Something")
)
```

Bring an existing package up to the standards: first see what would change,
then change it:

``` r
rwedev::use_rwe_standards()
rwedev::use_rwe_standards(dry_run = FALSE)
```

Before you push, run the checks the shared CI will run (from the package’s
folder):

``` r
rwedev::rwe_local_ci()
```

Give AI coding tools the team’s norms (needs access to the private
documentation repository; the copy is never committed):

``` r
rwedev::use_rwe_conventions()
```

Prepare a release (see what would happen, then do it; it never tags or
pushes):

``` r
rwedev::rwe_release("minor")
rwedev::rwe_release("minor", dry_run = FALSE)
```

The version of the standards rwedev implements:

``` r
rwedev::rwe_standards_version()
#> [1] "v2"
```
