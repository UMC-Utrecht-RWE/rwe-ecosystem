# rwedev 0.0.0.9000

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
