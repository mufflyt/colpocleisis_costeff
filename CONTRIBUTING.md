# Working on this repository

## Set up once

In R, from the repository root:

```r
install.packages("renv")
renv::restore(library = .libPaths()[1]) # the versions recorded in renv.lock
```

Or take the newest versions of everything listed in `DESCRIPTION`:

```r
install.packages("remotes")
remotes::install_deps(dependencies = TRUE)
```

## The order of work

1. Start a branch from `master`.
2. Write the test first, in `tests/test_<something>.R`. It is found by itself.
3. Write the code. Name each package (`dplyr::filter`), and add a `verbose`
   argument to any function that prints.
4. Run the checks:

   ```bash
   Rscript tests/run_all_tests.R smoke   # seconds
   Rscript tests/run_all_tests.R         # about a minute
   Rscript tests/measure_coverage.R      # at least 80% of the code
   Rscript .github/lint.R                # style
   ```

5. After changing a comment that starts with `#'`, remake the help pages with
   `roxygen2::roxygenise()`.
6. Open a pull request. GitHub runs the same checks.

## Rules

- **A model number changes only in a pull request that says so**, with its
  source. `tests/test_lefort_model.R` holds the published totals, so a change
  by accident fails.
- **Every bug fixed goes in the hall of shame**, `tests/hall_of_shame`.
- **Numbers in tests are made up**, and say so.
- This repository is public: no unapproved numbers and no patient details.
