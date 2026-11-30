# longWR

longWR is an R package in development for estimating the marginal win ratio
comparing always-treated (11) and never-treated (00) regimes with two binary
treatment decisions.

**Current status.** This development checkpoint includes Phases 0–4.
Release preparation is pending.
`longwr_simulate()` generates synthetic two-decision data with known
treatment probabilities. `longwr_weights()` fits both treatment models on
the full cohort. `longwr_estimate()` then compares the observed 11 and 00
groups using those weights or unit weights. It prioritizes a lower binary
adverse event and uses a higher numeric score to break ties. See the
[SPEC.md](SPEC.md) and [DEVELOPMENT_PLAN.md](DEVELOPMENT_PLAN.md) for the
identification assumptions and remaining validation milestones.

## Run the longitudinal analysis

Install the development checkpoint from GitHub with
`remotes::install_github("NtMU-GM/longWR")`, or install a local checkout
using the commands below. Then run:

```r
library(longWR)
d <- longwr_simulate(n = 400, scenario = "feedback", seed = 42)
w <- longwr_weights(d)
w$history_counts
w$status
w$warnings
longwr_estimate(d)
longwr_estimate(d, w)

dg <- longwr_diagnostics(d, w)
dg$history_counts
subset(dg$weight_summary, weighting == "w")
dg$flags
plot_longwr(dg, view = "balance")
plot_longwr(dg, view = "overlap")
plot_longwr(dg, view = "weights")
```

Review the weight status, warnings, and stage summaries before interpreting
the weighted result. A causal interpretation requires valid treatment
probabilities, sequential exchangeability, consistency and positivity.
The unit-weight comparison describes the observed adherers. Balance is
assessed at each treatment decision and, at the second decision, separately
within each prior treatment group. The final 11 versus 00 comparison
assesses baseline covariates and reports each group's difference from the
full baseline cohort. Diagnostic cutoffs flag observations for inspection.

The supplied-weight example in the
[earlier Phase 1 checkpoint](https://github.com/NtMU-GM/longWR/tree/ffd69850f28214ee8f83da37af7a6fe2623389a2)
returns a win ratio of 4.

## Monte Carlo validation

```r
v <- longwr_validate(scenarios = "feedback", n = c(200, 500), reps = 5,
                     truth_pairs = 10000, seed = 615)
v$truth
v$summary
plot_longwr(v, "performance", metric = "bias")  # requires ggplot2
```

The validation compares unadjusted, oracle IPTW, sequential IPTW, and IPTW
omitting L1 on the same cohorts. The final study used 500 cohorts in each
of 16 scenario and sample-size cells and one million independent
interventional pairs for each distinct reference distribution. The study
directory contains the full replicate results, status counts, figures, and
reproduction commands. See [Phase 4 study](study/phase4/README.md).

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
