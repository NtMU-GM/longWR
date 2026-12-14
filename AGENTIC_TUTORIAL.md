# Building longWR with a coding agent

## Phase 0 · Reproduce the scaffold

Start in the repository root. Read AGENTS.md, SPEC.md, and DEVELOPMENT_PLAN.md.
Use the local install and smoke-test commands in README.md. Inspect
`git show --stat 16e29be` to see the Phase 0 checkpoint. Verify exclusions with
`git check-ignore -v .r-library/testthat longWR.Rcheck/00check.log longWR_0.1.0.9000.tar.gz`.

## Phase 1 · Reproduce and review the direct estimator

1. Give the agent SPEC.md sections 2–4 and 8. Ask it to implement the schema
   and direct point estimator, test the hand calculation, and stop before
   fitting treatment models.
2. Inspect `R/schema.R` and `tests/testthat/test-schema.R` together. Trace a
   subject through a custom mapping. A switcher's endpoint must still pass
   validation because the data contract covers every input row.
3. Work the four pairs in the function example by hand. The two wins carry
   weights 8 and 4, the loss carries 3, and the tie carries 6. Divide each
   category total by 21 for its probability. The win ratio is 12/3.
4. Run the commands below from the repository root with the Phase 0 library.
   The example prints 4. With WINS available, the installed tests also check
   the corresponding weighted and crude WRs and both directional probabilities.
5. Review the result for a dataset containing only switchers. Its zero pair
   count, missing-history labels and reason explain the undefined estimate.
   Review a flipped 11/00 comparison to check the direction of the ratio.

```sh
export R_LIBS_USER="$PWD/.r-library"
Rscript --vanilla -e 'roxygen2::roxygenise()'
Rscript --vanilla -e 'testthat::test_local(".", reporter = "summary")'
R CMD INSTALL --install-tests .
Rscript --vanilla -e 'library(longWR); example(longwr_estimate); testthat::test_package("longWR", stop_on_failure = TRUE)'
```

For the implementation and independent arithmetic checks, see
[R/longwr_estimate.R](R/longwr_estimate.R) and
[tests/testthat/test-estimate.R](tests/testthat/test-estimate.R).

### Reproduce the Phase 1 review

Start by asking the agent to verify the existing estimator against SPEC.md
sections 2.4 and 8. Keep expected results independent of the estimator helpers.

- For the four-subject example, tabulate the raw weighted pairs by hand. For
  a second check, use small integer weights as repetition counts. Enumerating
  pairs of repeated observations gives the same weighted probabilities. The
  tests exercise all 81 assignments of three ordered outcomes to four subjects.
- For the WINS check, select 11 and 00, subset the weight vector in the same
  order, and put 11 first in `arm.name`. Use binary then continuous endpoints,
  directions `smaller` then `larger`, and zero margins. Compare only the
  point estimates, with 12 requested digits and a tolerance of 1e-10. Repeat
  with unit weights, then interleave the arms and use unequal regime sizes.
- For boundary cases, inspect both `status` and `reason`. A missing regime
  is visible in `missing_histories` even when a malformed weight value takes
  precedence. A positive probability can round to zero. The log masses
  distinguish this from a category containing no positive-weight pairs.

From the repository root, build the archive and check the exact file built.
Use a fresh library to verify the installed archive independently of the
source-tree test run.

```sh
export R_LIBS_USER="$PWD/.r-library"
R CMD build .
R CMD check longWR_0.1.0.9000.tar.gz
audit_lib=$(mktemp -d)
R CMD INSTALL --install-tests -l "$audit_lib" longWR_0.1.0.9000.tar.gz
R_LIBS="$audit_lib" Rscript --vanilla -e 'library(longWR); example(longwr_estimate); testthat::test_package("longWR", stop_on_failure = TRUE)'
```

The November 22 review reached the metadata gate in `R CMD check`. The separate
archive installation, help example, and 298 test expectations passed. See
[AI_USAGE.md](AI_USAGE.md) for the environment warning and remaining metadata.

### Check approved package metadata

Use the maintainer-approved identity in `Authors@R` with roles `aut` and
`cre`. Set `URL` and `BugReports` to the repository and its issues page.
Keep the repository's GPL-3 text in LICENSE and use `License: GPL-3` in
DESCRIPTION. Regenerate help before building so the package overview picks
up the maintainer and links.

```sh
export R_LIBS_USER="$PWD/.r-library"
Rscript --vanilla -e 'roxygen2::roxygenise()'
R CMD build .
check_dir=$(mktemp -d)
R CMD check --as-cran --output="$check_dir" longWR_0.1.0.9000.tar.gz
```

On this Mac the HTML check used HTML Tidy 5.8.0 on PATH and V8 in the local
validation library. Read `00check.log` in the resulting check directory and
the expectation count in `tests/testthat.Rout`. The approved-metadata run
resolved the earlier missing-field error. Its two remaining notes are
documented in [AI_USAGE.md](AI_USAGE.md).

### Profile the direct estimator before changing its loop

Use the pre-audit commit `dc62307` as the reference. Compare whole result
lists, including counts, statuses, and reasons. Create the same data and
weights for both implementations and keep data generation outside the timed
calls. The following R commands reproduce the audit from the repository root.

```r
source("R/schema.R")
source("R/longwr_estimate.R")
ref <- new.env()
old_source <- system2("git", c("show", "dc62307:R/longwr_estimate.R"), stdout = TRUE)
eval(parse(text = old_source), envir = ref)

measure <- function(f, d, w) {
  invisible(f(d, w))
  elapsed <- replicate(7, system.time(f(d, w))[["elapsed"]])
  path <- tempfile()
  Rprofmem(path)
  f(d, w)
  Rprofmem(NULL)
  entries <- grep("^[0-9]+ ", readLines(path), value = TRUE)
  bytes <- as.numeric(sub(" .*", "", entries))
  c(median_seconds = median(elapsed), cumulative_MiB = sum(bytes) / 2^20)
}

for (n in c(1000, 4000, 8000)) {
  set.seed(615)
  d <- data.frame(id = seq_len(n), A0 = rep(c(0, 0, 1, 1), n / 4),
                  A1 = rep(0:1, n / 2), L0 = rnorm(n), L1 = rnorm(n),
                  B = rbinom(n, 1, .3), Y = sample(-8:8, n, TRUE))
  w <- exp(rnorm(n))
  stopifnot(identical(ref$longwr_estimate(d, w), longwr_estimate(d, w)))
  print(rbind(before = measure(ref$longwr_estimate, d, w),
              after = measure(longwr_estimate, d, w)))
}
```

Each fixture assigns one quarter of the cohort to each observed history.
Measurements include schema validation, numeric weight alignment, and the
direct estimator. Rprofmem records cumulative allocations during a separate
warmed call. Peak live memory is a different quantity.

| Cohort size | 11 × 00 pairs | Median elapsed, before → after | Cumulative R allocations, before → after |
| ---: | ---: | ---: | ---: |
| 1,000 | 62,500 | 3 → 2 ms | 5.4 → 3.9 MiB |
| 4,000 | 1,000,000 | 27 → 18 ms | 82.1 → 59.0 MiB |
| 8,000 | 4,000,000 | 109 → 77 ms | 324.5 → 232.5 MiB |

These timings describe R 4.4.1 on this arm64 Mac. For a fixed schema,
validation and ID alignment scan the full cohort in linear time. Adding
mapped covariates adds finite-value scans for each column. The current schema
helper also searches input column names for each mapping and grows a
data frame one column at a time. At 1,000 rows, schema validation alone took
about 0.1 ms with one baseline covariate and 1.5 ms with 100.

The pair loop still visits every 11/00 pair. It computes the binary comparison
masks once for each possible treated event value. Each treated subject's
score determines the remaining comparisons. Direct summation of the three
categories retains small masses, and writing contributions at their original
row indices preserves their order for the final sums. The live pair workspace
grows with the two regime sizes. Cumulative allocations grow with the number
of pairs as R creates and releases per-subject vectors.

## Phase 2 · Simulate and fit sequential weights

From an installed Phase 2 checkout, generate the same 1,000-subject fixture
for each scenario. The simulator returns `q0` and `q1` for the observed
assignments. The fitted versions are separate vectors in the weight object.

```r
library(longWR)
for (s in c("randomized", "null", "feedback", "poor_overlap")) {
  d <- longwr_simulate(1000, scenario = s, seed = 615)
  w <- longwr_weights(d)
  formulas <- list(A0 ~ L0, A1 ~ A0 + L0 + L1)
  ref <- WeightIt::weightitMSM(formulas, data = d, method = "glm",
                                stabilize = FALSE)
  error <- max(abs(w$w / ref$weights - 1))
  print(list(scenario = s, counts = w$history_counts,
             min_true_q = min(d$q0, d$q1), relative_error = error))
  stopifnot(error < 1e-8)
}
fit <- longwr_estimate(d, w)
stopifnot(isTRUE(all.equal(fit, longwr_estimate(d[nrow(d):1, ], w))))
```

On R 4.4.1 and WeightIt 1.6.0, the largest relative discrepancies across
subjects and scenarios were 8.55e-15 at stage 0, 8.00e-15 at stage 1,
and 8.66e-15 for the product. Tests compare each stage with its own
`WeightIt::weightit()` fit. A separate balanced-cell fixture has baseline
assignment probabilities of 1/4 and 3/4 and updated assignment probabilities
of 0.2, 0.5, 0.5 and 0.8 by A0 and L1. Its inverse probabilities and
products can be calculated directly.

| Scenario | 00 / 01 / 10 / 11 at seed 615 | Smallest true observed probability |
| --- | --- | ---: |
| randomized | 216 / 237 / 275 / 272 | 0.5 |
| null | 281 / 232 / 202 / 285 | 0.06848 |
| feedback | 281 / 232 / 150 / 337 | 0.04878 |
| poor_overlap | 318 / 198 / 70 / 414 | 0.008898 |

The poor-overlap fit recorded small observed probabilities and a maximum
fitted cumulative weight of about 134.7. The DGM coefficients stayed at the
specified values. In feedback, shifting both treatments from 0 to 1 shifts
the marginal score mean by 0.7 and the adverse-event logit by −0.64 at
fixed exogenous covariates and updated-covariate noise. These are model
checks. Interventional win-ratio truth is a Phase 3 deliverable.

Simulation takes linear time and space in the cohort size. For a stage
with `p` design columns including its intercept, QR-based IRLS takes
roughly `O(k n p^2)` time for `k` iterations when `n >= p`, with
`O(n p)` working storage. The probability and weight calculations add
linear time and space. The estimator retains its direct pairwise cost.

For timing, pre-generate a feedback cohort, warm each operation, and
use the median of seven `system.time(...)[["elapsed"]]` calls. On the
audit Mac, simulation and fitting respectively took about 1 and 2 ms
at 1,000 subjects and 2 and 12 ms at 10,000 subjects. These rounded local
timings exclude pairwise estimation.

## Phase 3 · Inspect overlap, weights, and balance

Run these commands against a locally installed Phase 3 checkout. Each row
below describes one simulated cohort with 1,000 subjects and seed 615.

```r
library(longWR)
for (scenario in c("randomized", "null", "feedback", "poor_overlap")) {
  d <- longwr_simulate(1000, scenario, seed = 615)
  w <- longwr_weights(d)
  dg <- longwr_diagnostics(d, w)
  print(list(scenario = scenario,
             histories = dg$history_counts,
             stage1 = subset(dg$overlap, stage == "t1" & stratum == "all"),
             cumulative = subset(dg$weight_summary, weighting == "w"),
             final = subset(dg$balance, stage == "final")))
}
for (view in c("balance", "overlap", "weights")) plot_longwr(dg, view)
```

| Scenario | Counts 00 / 01 / 10 / 11 | Min fitted q1 | ESS 00 / 11 | Weights over 10 | Final L0 SMD, unit → cumulative |
| --- | --- | ---: | ---: | ---: | ---: |
| randomized | 216 / 237 / 275 / 272 | 0.4212 | 215.3 / 271.3 | 0 | 0.085 → −0.007 |
| null | 281 / 232 / 202 / 285 | 0.0901 | 193.1 / 174.2 | 26 | 1.060 → 0.044 |
| feedback | 281 / 232 / 150 / 337 | 0.0553 | 188.6 / 240.9 | 31 | 1.003 → 0.071 |
| poor_overlap | 318 / 198 / 70 / 414 | 0.0096 | 31.9 / 170.9 | 60 | 1.765 → −0.022 |

The poor-overlap cohort had one fitted stage-1 realized probability below
0.01 and a maximum cumulative weight of 134.7. Its final L0 SMD was close
to zero, while its 00 ESS was only about 32 for 318 observed subjects.
In the feedback cohort the cumulative-weighted L1 mean was 0.596 higher
in 11 than in 00. L1 can respond to A0, so the final balance table uses
baseline covariates. These are descriptive results for the stated seed.

The hand-worked fixture gives cumulative weights 2 and 3 for history 00,
so its ESS is (2 + 3)^2 / (2^2 + 3^2) = 25/13. Within A0=0, the L0
pooled unweighted SD is sqrt(2). The A1=1 minus A1=0 mean differences
are 2, 1.5 and 2.3 under unit, stage-0 and cumulative weights, respectively.
Divide each by the same sqrt(2). The test suite covers the A0=1 stratum
separately and checks the full-cohort baseline reference.

With n subjects and p mapped covariates, balance scans the required
columns in O(np) time, and quantile summaries add at most O(n log n)
under a full-sort bound. The code uses O(n) row and weight workspace
beyond the validated data and output. This excludes treatment fitting
and pairwise estimation. On R 4.4.1 for macOS arm64, seven warmed feedback
calls gave median diagnostic times of 16, 23, and 120 ms at 1,000, 10,000,
and 100,000 subjects. Fit the weights once before timing
`system.time(longwr_diagnostics(d, w))[["elapsed"]]`.

## Phase 4 · Validate against independent interventional outcomes

Use `longwr_validate()` for small checks and the study script for the
full experiment. The validator draws each observed cohort once and fits
three treatment models. The full and omit-L1 estimators share the first
fit, and the latter refits only A1 on A0 and L0. Oracle weights are
`(1/q0) * (1/q1)` from the simulated assignment mechanism. The four WRs
use the same direct estimator.

```r
v <- longwr_validate(c("feedback", "null"), n = c(100, 200), reps = 5,
                     truth_pairs = 1000, seed = 615)
v$truth
v$truth_map
v$status_counts
v$summary[c("scenario", "n", "estimator", "n_valid", "n_log", "bias", "bias_mcse")]
plot_longwr(v, "performance", "bias")
```

The full study used one million independent 11/00 pairs per unique
outcome distribution and 500 replications at each of 200, 500, 1,000,
and 3,000 subjects in each of four scenarios. The randomized, feedback
and poor-overlap scenarios share an outcome distribution under the
interventions. They share WR 1.748212 with Monte Carlo SE 0.003634
from the reference draws. The exact null WR is 1. Its empirical
check gave 0.997755. The reference calculations and the observed
replications use separate RNG streams. The study directory includes
the raw estimates, configuration, runtime, summaries and figures.
See [Phase 4 study](study/phase4/README.md).

Check `n_valid` before interpreting finite-WR statistics and `n_log`
for the positive log-WR subset. Failure and boundary rates use the
full number requested. Bias bars show Monte Carlo SE conditional
on the estimated reference. The distribution plot describes the
variability of individual estimates. The reference table separately
reports its own Monte Carlo SE.

Reference generation takes O(M) time per distinct distribution with
batches of at most 50,000 pairs. Each observed cohort uses O(n)
simulation work, the existing QR-based logistic fits, and four direct
pairwise comparisons of order O(n11 × n00) each. The pilot attributed
about 88% of sampled time to the direct estimator. Only one cohort is
kept at a time, along with a growing fixed-width result table. The
study, images, and results are excluded from the package archive.

## Phase 5 · Reproduce the case-deletion example

Build and install the candidate as described in the README. Open
`vignette("case-deletion", package = "longWR")` and reproduce the three
selected deletions before requesting a full scan. ID 552 is a check on the
distinction between fitting weights and contributing outcome pairs. Its
fixed-weight WR equals the original exactly, and its refitted WR is 1.666280.
Read each row's fit reason alongside its two estimate statuses.

For an independent check, put WeightIt, BuyseTest, cobalt and WINS on the
library path and run `Rscript --vanilla inst/examples/compare-sensitivity.R`
from the checkout. The script fits WeightIt with the input order reversed,
matches weights by ID and verifies the original WR and the two within-history
SMDs. The vignette pairs its saved results with live longWR calculations so
the separate comparison packages are optional when reading the worked example.
