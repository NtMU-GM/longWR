# longWR

longWR is an R package in development for estimating the marginal win ratio
comparing always-treated (11) and never-treated (00) regimes with two binary
treatment decisions.

**Current status.** Phases 0–2 are complete in this checkout.
`longwr_simulate()` generates synthetic two-decision data with known
treatment probabilities. `longwr_weights()` fits both treatment models on
the full cohort. `longwr_estimate()` then compares the observed 11 and 00
groups using those weights or unit weights. It prioritizes a lower binary
adverse event and uses a higher numeric score to break ties. See the
[SPEC.md](SPEC.md) and [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md) for the
identification assumptions and remaining validation milestones.

## Run the Phase 2 workflow

Install this checkout using the local commands below, then run:

```r
library(longWR)
d <- longwr_simulate(n = 400, scenario = "feedback", seed = 42)
w <- longwr_weights(d)
w$history_counts
w$status
w$warnings
longwr_estimate(d)
longwr_estimate(d, w)
```

Review the weight status, warnings, and stage summaries before interpreting
the weighted result. A causal interpretation requires valid treatment
probabilities, sequential exchangeability, consistency and positivity.
The unit-weight comparison describes the observed adherers.

The [published checkpoint](https://github.com/NtMU-GM/longWR/tree/ffd69850f28214ee8f83da37af7a6fe2623389a2)
contains Phase 1. Its supplied-weight example returns a win ratio of 4.

## Local smoke test

Run from the repository root.

```sh
mkdir -p .r-library
R_LIBS_USER="$PWD/.r-library" R CMD INSTALL --install-tests .
R_LIBS_USER="$PWD/.r-library" Rscript --vanilla -e 'library(longWR); print(packageVersion("longWR"))'
```

To run the installed tests, install `testthat` in the project library if it
is missing, then run the smoke test.

```sh
R_LIBS_USER="$PWD/.r-library" Rscript --vanilla -e 'if (!requireNamespace("testthat", quietly = TRUE)) install.packages("testthat", repos = "https://cloud.r-project.org")'
R_LIBS_USER="$PWD/.r-library" Rscript --vanilla -e 'testthat::test_package("longWR", stop_on_failure = TRUE)'
```

Mingyuan Kang maintains longWR. The development version is `0.1.0.9000`.
The project uses the [GNU General Public License, version 3](LICENSE).
