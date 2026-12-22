# The RWE package ecosystem: charter

## Purpose

The Real-World Evidence (RWE) team at UMC Utrecht runs studies through a
pipeline of R packages. The ecosystem exists so that those packages work the
same way and work together, and so that a study gets from protocol to code
running at the data partners (DEAPs) quickly and delivers its results on time.

Its test of success: someone outside the core team can build a package or a
study on the ecosystem from the documentation alone.

## The five layers

The ecosystem follows the pipeline. Data moves from one dataset (D) to the
next through a transformation step (T), and one orchestration layer runs them
all.

| Layer | What happens | Packages |
| --- | --- | --- |
| 1. Orchestration | configuration, running the steps in order, logging, file input and output, audit | [picard](https://github.com/UMC-Utrecht-RWE/picard) |
| 2. T2 semantic harmonisation | D2 (data in a common data model) → D3 (persons, spells, concepts) | [T2.DMM](https://github.com/UMC-Utrecht-RWE/T2-DataManagementModel) |
| 3. T3 study design | D3 → D4 (episodes, index dates, the study cohort) | [episodeR](https://github.com/UMC-Utrecht-RWE/episodeR), [anchoR](https://github.com/UMC-Utrecht-RWE/anchoR), [CohortBuilder](https://github.com/UMC-Utrecht-RWE/CohortBuilder) |
| 4. T4 statistical analysis | D4 → D5 (descriptive tables, effect estimates) | [DescriptiveTable](https://github.com/UMC-Utrecht-RWE/DescriptiveTable), [CohortAnalytics](https://github.com/UMC-Utrecht-RWE/CohortAnalytics) |
| 5. T5 post-processing | D5 from several data partners → pooled results | meta-pass (internal; not yet on the shared standards) |

A study repository connects the layers for one study: its configuration and
metadata drive the packages.

## Scope

**In the ecosystem:** the R packages above and any package that joins later;
the standards they share; and this repository, which holds what is shared.

**In this repository:**

- the shared checks every package runs on each change (`.github/workflows/`);
- the starter files for a package (`templates/r-package/`);
- `rwedev`, an R package of development tools (`rwedev/`);
- the catalogue of packages and their maintainers (`catalogue/`);
- the record of decisions (`decisions/`);
- this charter and the [contributing guide](CONTRIBUTING.md).

**Not in this repository:**

- analysis code, and helpers that packages call while running: these belong
  in the packages themselves;
- study code, configuration and data: each study has its own repository;
- the full text of the team's coding norms: they live in the team's internal
  documentation (RWE-Documentation). This repository enforces the rules that
  can be checked automatically and links to the norms for the rest.

The ecosystem is R only for now. Other languages may join later on the same
standards.

## The standards

Every package in the ecosystem:

- has a maintainer (one `cre` in `Authors@R`), a licence, and every dependency
  declared in DESCRIPTION;
- runs the shared checks on every pull request: `R CMD check` with its tests,
  lintr and Air formatting, test coverage, and the pkgdown website;
- is released with a version tag `vX.Y.Z` that matches DESCRIPTION, and a
  `NEWS.md` entry for each release.

The standards have a version, currently **v2**. A package records the version
it follows in DESCRIPTION (`Config/rwe/standards: v2`) and calls the shared
checks at that version (`@v2`). How versions are released is in
[docs/versioning.md](docs/versioning.md).

## Roles

| Role | Responsibility |
| --- | --- |
| **Coordinator** | looks after this repository and the standards; releases new versions of the shared checks; decides on changes to the standards (see below) |
| **Package owner** | decides about their package: what goes in, when it is released; keeps it on the standards |
| **Vice-owner** | stands in for the owner, so no package depends on one person |
| **Reviewer** | reviews pull requests to the package |
| **Contributor** | anyone who proposes a change through an issue or pull request |

Owners, vice-owners and reviewers are recorded per package in
[`catalogue/maintainers.yml`](catalogue/maintainers.yml).

## How decisions are made

Decisions about the shared standards and this repository:

1. **Anyone proposes** a change, by opening an issue or a pull request in this
   repository. The proposal says what changes, why, and which packages it
   affects.
2. **Package owners are heard.** The coordinator asks the owners of affected
   packages for their view before deciding.
3. **The coordinator decides.**
4. **The decision is recorded** in [`decisions/`](decisions/): one short file
   saying the context, the options, the outcome, the date, and who was
   consulted.

Decisions about a single package are taken by its owner, within the
standards.

A change to the standards that requires packages to change (a new major
version, such as `v3`) never forces them to move at once: each package moves
when its owner is ready. See [docs/versioning.md](docs/versioning.md).
