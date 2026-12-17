# Building and checking a statistical R package with a coding agent

A plausible estimate can survive a serious implementation error. For example,
a treatment model fitted only to subjects who stayed on treatment or stayed
off it can still produce a finite win ratio. How would a reviewer know which
rows the model saw? This tutorial uses longWR to show how to turn questions
like that into small, executable checks.

You will need basic R, logistic regression and a Git checkout with history.
For a first pass, build the package, check the four pairs and reproduce the
three selected deletions. The profiling, full scan and study audit can be
run separately. To transfer the workflow to another method, replace the
scientific contract and the four-subject example first.

[Scientific contract](#write-the-scientific-contract) ·
[Build and test](#build-and-test-a-checkout) ·
[Pair arithmetic](#check-four-pairs-before-fitting-any-model) ·
[Debugging](#learn-from-the-regression-failures) ·
[Weights](#fit-two-decisions-in-time-order) ·
[Diagnostics](#read-balance-within-history) ·
[Simulation](#validate-against-interventions) ·
[Deletion study](#investigate-subjects-with-no-outcome-pairs) ·
[Distribution](#review-the-distribution-candidate)

## Write the scientific contract

Start with a question someone else can compute from a small table. For two
independent subjects drawn from the same baseline population, how often
would the outcome under sustained treatment beat the outcome under sustained
non-treatment, relative to the reverse? The draws come from two **marginal
intervention distributions**. They need not share covariate values. This
target avoids specifying both potential outcomes for any one person.

Write down the following decisions before inviting an agent to implement it.

| Decision | Contract for longWR | Review exercise |
| --- | --- | --- |
| Unit and chronology | One independent subject per row. Unique ID, baseline `L0`, decision `A0`, update `L1`, decision `A1`, then endpoints `B` and `Y`. | Trace a row through a custom mapping with multiple covariates. Verify that no future variable enters either model. |
| Population | Use all histories to estimate treatment probabilities. Use 11 versus 00 for outcome pairs. | Count model rows and pairs separately. A switcher's missing endpoint still violates the complete-data contract. |
| Direction | A smaller adverse indicator `B` wins. If equal, a higher `Y` wins. Exact equality on both is a tie. | Choose a worse event with a much better score. It must still lose. Swap arms and check reciprocity for a positive finite WR. |
| Output | Divide the weighted probability of a win by that of a loss. Keep all three probabilities, counts, fit and estimate statuses where applicable. | Distinguish zero wins, zero losses, all ties, a missing arm and numerical underflow. |

Identification also depends on consistency, no interference, sequential
exchangeability, positivity and the time order of measurements. For example,
at decision 1 the measured history must suffice to account for confounding
of that decision and the joint endpoints. Fitted probabilities must also
be valid. Review those assumptions against the study design. A unit test
can verify which covariates entered a formula. It cannot establish that
the measured covariates were sufficient.

In a new project, put the estimand, data contract, identification argument,
failure behavior and numerical examples in a document like [SPEC.md](SPEC.md).
Use [AGENTS.md](AGENTS.md) for working rules such as reading the specification,
changing one module at a time and reporting failed tests. Track acceptance
criteria in a [development plan](DEVELOPMENT_PLAN.md). Mark proposed features
separately from the [actual exports](NAMESPACE). The original longWR design
considered faster counting and bootstrap inference. Neither ships here.

### Delegate one verifiable change

The [Phase 0 prompt](https://github.com/NtMU-GM/longWR/blob/4952a0b3fdba05bb23648d70260b431b6e76f02a/AI_USAGE.md?plain=1#L8-L26) is recorded in the log. It begins
“Read AGENTS.md and SPEC.md completely.” The table below summarizes later
tasks and checkpoints from the history. The indented prompts in this
tutorial are **new teaching examples**.

> Implement the direct estimator only. Before writing it, list the rows
> used in each calculation and enumerate the expected four pairs in
> SPEC.md section 8. Test the probabilities separately. Return a status
> for an empty comparison. Leave the weighting code untouched. Report the
> test command, any failed expectations and the files changed.

| Checkpoint | Why separate this step? | Evidence to inspect |
| --- | --- | --- |
| `16e29be` · Scaffold | Isolate packaging from statistical errors. | Install, load the namespace and inspect the archive. |
| `f8a0b2a` · Estimator | Check the comparison with known weights. | Four pairs, expanded frequencies, WINS and boundary tests. |
| `dc62307`, `6408a9b`, `ffd6985` · Package review | Separate metadata and measured improvements from mathematical changes. | Check the license and metadata, compare full results and profile before publishing. |
| `6116347` · Simulator and weights | Distinguish known assignment probabilities from estimates. | Cell counts, decision order and individual WeightIt comparisons. |
| `4adb3c1` · Diagnostics | Detect sparse support even when a ratio is finite. | Check ESS and within-history balance by hand on a small fixture. |
| `bdf57e9`, `807565d` · Validation | Separate recovery of the target from agreement between implementations. | Interventional draws, an analytic null and an audit of 64 summaries. |
| `8012b94`, `4952a0b` · Sensitivity and vignette | Investigate why a switcher can matter. | Independent refits, pair enumeration and comparison software. |
| `958a470` · Figures | Make case selection and scale transformations inspectable. | Recompute the scan, check ranks and inspect rendered labels. |

Use `git show --stat 16e29be` for the scaffold. For code review, narrow the
diff, for example `git diff 807565d 8012b94 -- R tests`. A commit shows what
survived review. Failed intermediate attempts are documented separately in
[AI_USAGE.md](AI_USAGE.md).

## Build and test a checkout

For a new R package, start with `DESCRIPTION`, an `R/` directory, roxygen2
comments for help and exports, a generated `NAMESPACE`, and a testthat
runner like [tests/testthat.R](tests/testthat.R). Try loading the namespace
in a fresh process before adding statistical code. Set authorship and license
only from approved information.

The remaining examples use the current longWR checkout. Run shell blocks
from its root in the same POSIX shell. Start each R block with a fresh
session in that directory. On Windows, adapt shell variables and use the
platform's library path separator. Git history is needed for the historical
benchmark.

| Task | What must be available |
| --- | --- |
| Run the core analysis | R, including graphics, grid, parallel and stats. |
| Generate help and build the HTML vignette | roxygen2 for changes to help or exports. knitr, rmarkdown and Pandoc for the vignette. The plots are precomputed. |
| Run the full tests | testthat ≥ 3.2.0, WeightIt, WINS and ggplot2. Check any reported skips. |
| Draw performance and study figures | ggplot2. The case figures were generated with 4.0.0. |
| Recreate the external comparison | WeightIt, WINS, BuyseTest and cobalt. The latter two are used only in the separate comparison script. |

Create the local library **before** starting R. Install missing tools once
from an accessible package repository. If a binary is unavailable, check
the dependency's R version and system library requirements.

```sh
export R_LIBS_USER="$PWD/.r-library"
mkdir -p "$R_LIBS_USER"
git check-ignore -v .r-library/testthat longWR.Rcheck/00check.log longWR_0.1.0.9000.tar.gz
Rscript --vanilla -e 'install.packages(c("roxygen2","knitr","rmarkdown","testthat","WeightIt","WINS","ggplot2"), repos="https://cloud.r-project.org")'
Rscript --vanilla -e 'stopifnot(rmarkdown::pandoc_available()); print(rmarkdown::pandoc_version())'
```

When developing, regenerate help after editing roxygen comments, inspect
`git diff -- man NAMESPACE` and run source tests. For a read-only review
of a revision, use its committed help. The last two commands below are
a quick installation and smoke test without a vignette build.

```sh
Rscript --vanilla -e 'roxygen2::roxygenise()'
Rscript --vanilla -e 'testthat::test_local(".", reporter = "summary", stop_on_failure = TRUE)'
R CMD INSTALL --install-tests -l "$R_LIBS_USER" .
Rscript --vanilla -e 'library(longWR); example(longwr_estimate)'
```

Next build a source archive. Install into a **new** directory, retaining
the project library for test dependencies. The path assertion catches a
stale development copy even when its version number matches. In a fresh
shell, repeat the library exports or use the quick installation above.

```sh
R CMD build .
archive=longWR_0.1.0.9000.tar.gz
tar -tzf "$archive"
export audit_lib="$(mktemp -d)"
R CMD INSTALL --install-tests -l "$audit_lib" "$archive"
export R_LIBS="$audit_lib"
Rscript --vanilla -e '
  library(longWR)
  dest <- file.path(Sys.getenv("audit_lib"), "longWR")
  stopifnot(normalizePath(find.package("longWR")) == normalizePath(dest))
  example(longwr_estimate)
  result <- testthat::test_package("longWR", reporter = "summary", stop_on_failure = TRUE)
  x <- as.data.frame(result)
  print(colSums(x[c("passed", "failed", "warning", "skipped", "error")]))
  print(sum(x$passed[x$file == "test-sensitivity.R"]))
'
check_dir=$(mktemp -d)
R CMD check --no-manual --output="$check_dir" "$archive"
```

Inspect `00check.log` and `tests/testthat.Rout` inside the resulting
`longWR.Rcheck` directory. The archive should include the installed HTML,
vignette sources and two PNGs, but exclude the project library, Git metadata
and full study. Check the ordinary installation separately with
`R CMD build --no-build-vignettes .` in a disposable checkout.
This produces the same archive name.

## Check four pairs before fitting any model

Give the agent a reference independent of its helper functions. For the
[section 8 fixture](SPEC.md), label the 11 subjects A and B and the 00
subjects C and D. Each triple below gives (adverse event, score, weight).
Read outcomes from the 11 perspective.

| Pair | 11 triple | 00 triple | Result | Product |
| --- | --- | --- | --- | ---: |
| A, C | (0, 1, 2) | (0, 1, 3) | Tie on both | 6 |
| A, D | (0, 1, 2) | (1, 2, 4) | Win on event despite lower score | 8 |
| B, C | (1, 4, 1) | (0, 1, 3) | Loss on event despite higher score | 3 |
| B, D | (1, 4, 1) | (1, 2, 4) | Win on score | 4 |

The total mass is (2 + 1)(3 + 4) = 21. The probabilities are 12/21,
3/21 and 6/21. WR = 12/3 = 4. Unit weights give 2/1 = 2. A ratio alone
would miss a bug that dropped the tied pair from the denominator.

```r
library(longWR)
d <- data.frame(id = LETTERS[1:4], A0 = c(1, 1, 0, 0), A1 = c(1, 1, 0, 0),
                L0 = 1:4, L1 = 4:1, B = c(0, 1, 0, 1), Y = c(1, 4, 1, 2))
w <- c(2, 1, 3, 4)
pairs <- expand.grid(i = 1:2, j = 3:4)
pairs$mass <- with(pairs, w[i] * w[j])
# Outcomes assigned from the table in expand.grid order AC, BC, AD, BD.
pairs$result <- c("tie", "loss", "win", "win")
mass <- with(pairs, tapply(mass, result, sum))
expected <- as.numeric(mass[c("win", "loss", "tie")]) / sum(mass)
print(expected)
est <- longwr_estimate(d, w)
stopifnot(isTRUE(all.equal(c(est$p_win, est$p_loss, est$p_tie), expected)),
          isTRUE(all.equal(est$wr, 4)), isTRUE(all.equal(longwr_estimate(d)$wr, 2)))
```

Review [schema checks](R/schema.R) beside the [mapping tests](tests/testthat/test-schema.R).
Follow the validated IDs into the [direct estimator](R/longwr_estimate.R).
A plain numeric weight vector follows row order, even when named. A
`longwr_weights` object is matched by ID. Permute the data alone for the
keyed object and permute data **and** weights for a raw vector.

The [estimator tests](tests/testthat/test-estimate.R) add two checks
that use different machinery.

- Repeat each observation according to an integer weight. Compare the
  expanded outcome levels without any weight multiplication. The tests
  cover all 81 assignments of three ordered levels to four subjects.
- Supply WINS with the aligned weights for 11 and 00, `arm.name = c(1, 0)`,
  binary then continuous outcomes, directions `smaller` then `larger` and
  zero margins. Tests request 12 digits and use tolerance `1e-10`. Check
  crude and weighted point estimates, including interleaved unequal arms.

## Learn from the regression failures

A useful review asks for the smallest disagreement and its cause. The
[Phase 1 review record](https://github.com/NtMU-GM/longWR/blob/4952a0b3fdba05bb23648d70260b431b6e76f02a/AI_USAGE.md?plain=1#L98-L116) reports
153 previously passing expectations, then nine failed expectations across
the new regression tests. The following are historical episodes, summarized
from that record and the surviving tests. There is no need to recreate an
uncommitted faulty implementation.

> Audit the estimator without calling its internal helpers for expected
> values. Try ambiguous identifiers and one-sided outcomes at extreme weight
> scales. Keep the failing examples, explain which property each violates,
> then check the full suite without relaxing tolerances.

### Two numbers, one printed ID

The review asked the agent to check alignment under reordering. It found
that an object with two `w` fields could silently select the first one.
A second failure appears with `c(1, 1 + .Machine$double.eps)`. The values
are distinct doubles, yet their usual text labels coincide. A text match
could therefore assign a different person's weight.

The fix checks field multiplicity, preserves numeric keys, rejects duplicate
weight names and requires lossless conversion when mixing numbers and text.
The regression reverses the numeric keys and weights together, recovers WR
4 and rejects the ambiguous named vector. Test the representation used
for matching, including IDs that look identical in printed output.

### A rounded zero can conceal a win

A second review task was to check zero losses and all ties. With `B = 0`
for everyone, scores `c(1, 0, 0, 0)` and weights `c(1e-300, 1e300, 1, 1)`,
only the lightest treated subject wins. Every other pair ties. The win
probability is positive but rounds to zero, and there are genuinely no
losses. The original status logic let underflow mask the one-sided result.
A separate all-tie calculation returned 1.0000000000000002.

The estimator now accumulates three separate log masses, distinguishes an
empty category by its negative infinite log mass and normalizes their
partition before reporting probabilities. The one-sided test expects
`zero_loss`, WR `Inf` and an underflow reason. The mirrored case expects
`zero_win`. Repeated all-tie trials now return exactly one for the tie
probability. The expanded installed suite passed 298 expectations.
Check the reason for a boundary even when the printed number looks right.

### An archive can fail after every test passes

The first package checks stopped at missing author and maintainer metadata.
The test runner had never exercised this requirement. With the maintainer's
approved details, the agent set roles `aut` and `cre`, URL, BugReports and
GPL-3 in [DESCRIPTION](DESCRIPTION), retained [LICENSE](LICENSE) and
regenerated help. The later CRAN-style run passed with two notes about
incoming checks and the external clock. See the [metadata record](https://github.com/NtMU-GM/longWR/blob/4952a0b3fdba05bb23648d70260b431b6e76f02a/AI_USAGE.md?plain=1#L131-L159).
Verify the artifact a user receives. Keep unresolved authorship decisions
with the author.

A stricter local check can be run after the build. It may require network
access, a working TeX installation, HTML Tidy and extra validation tools.
The historical Mac review used HTML Tidy 5.8.0 and V8.

```sh
strict_dir=$(mktemp -d)
R CMD check --as-cran --output="$strict_dir" "$archive"
```

## Profile the direct estimator before changing its loop

The efficiency review in `6408a9b` moved repeated event comparisons outside
the inner loop. Use the pre-audit commit `dc62307` as the reference. Compare whole result
lists, including counts, statuses, and reasons. Create the same data and
weights for both implementations and keep data generation outside the timed
calls. The following R commands reproduce the audit from the repository root. Use a fresh R process with
`capabilities("profmem")` enabled. Only evaluate historical code after
reviewing it. Run later exercises in a fresh process so these local functions
cannot mask the installed ones.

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

The table retains the original audit measurements. Each fixture assigns one quarter of the cohort to each observed history.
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

## Fit two decisions in time order

Ask the agent to translate the diagram into a formula for each decision.
Read [the simulator](R/longwr_simulate.R) and [the fit](R/longwr_weights.R)
side by side. In the feedback scenario, `A0` affects `L1`, which predicts
both `A1` and outcomes. The null scenario removes treatment effects on
`L1` as well as direct treatment effects on the endpoints. Leaving the
first path open could create an effect under a supposed null.

At each decision, distinguish the probability of treatment 1 from the
probability of the **observed** decision. If treatment is zero and its
fitted logit for treatment 1 is large, subtracting the rounded probability
from one loses precision. During [Phase 2](https://github.com/NtMU-GM/longWR/blob/4952a0b3fdba05bb23648d70260b431b6e76f02a/AI_USAGE.md?plain=1#L236-L243), the agent
also observed an inverse logit round a representable tail probability to
zero. The implementation evaluates the signed logit with `log.p = TRUE`
before exponentiating. It reports overflow of the cumulative weight and
leaves the weights untrimmed. The [weight tests](tests/testthat/test-weights.R)
separately exercise nonconvergence, finite stage weights with overflowing
products and the estimator's resulting `invalid_weights` status.

Using the installed package, generate the same 1,000-subject fixture
for each scenario. The simulator returns `q0` and `q1` for the observed
assignments. The fitted versions are separate vectors in the weight object.

```r
library(longWR)
for (s in c("randomized", "null", "feedback", "poor_overlap")) {
  d <- longwr_simulate(1000, scenario = s, seed = 615)
  w <- longwr_weights(d)
  stopifnot(w$models$A0$n == nrow(d), w$models$A1$n == nrow(d))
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

The poor-overlap fit recorded a small observed probability and a maximum
fitted cumulative weight of about 134.7. In the feedback model, switching
both treatments from 0 to 1 shifts `L1` by 0.6 at fixed baseline and noise.
The score mean changes by 1 − 0.5 × 0.6 = 0.7. The conditional adverse-event
logit changes by −1 + 0.6 × 0.6 = −0.64. These are model checks. Phase 4
calculated the interventional WR separately.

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

## Read balance within history

Before plotting, specify which decision is being compared. The
[diagnostics](R/longwr_diagnostics.R) compare baseline covariates across
`A0` groups with unit and first-stage weights. At the second stage, compare
`A1` groups within each `A0` history under unit, first-stage and cumulative
weights. For a given covariate and comparison, the signed standardized mean
difference (SMD) divides the group 1 minus group 0 mean by the square root
of the average of the two original sample variances. Fix that denominator
across weighting schemes. Pooling histories can conceal opposite imbalances.

Each row below describes one simulated cohort with 1,000 subjects and seed 615.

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
             within_history = subset(dg$balance, stage == "t1" & covariate == "L1"),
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

Effective sample size (ESS) is the squared sum of weights divided by the
sum of their squares. Equal positive weights give the group size.
Concentration reduces it.
The poor-overlap cohort had one fitted stage-1 realized probability below
0.01 and a maximum cumulative weight of 134.7. Its final L0 SMD was close
to zero, while its 00 ESS was only about 32 for 318 observed subjects.
In the feedback cohort the cumulative-weighted L1 mean was 0.596 higher
in 11 than in 00. L1 can respond to A0, so the final balance table uses
baseline covariates. These are descriptive results for the stated seed.

The [hand-worked fixture](tests/testthat/test-diagnostics.R) gives cumulative weights 2 and 3 for history 00,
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

## Validate against interventions

There are two ways for a simulated reference to inherit a mistake from
the estimator. Selecting observed adherers could reproduce confounding,
and reusing the comparison code could reproduce a direction error.
[Interventional draws](R/interventional_truth.R) fix each treatment path,
generate the updated covariate under its own first action and compare
independent endpoints. The [separate audit](study/phase4/verify.R)
integrates over event probabilities and the normal score difference
conditional on new independent covariates. Its score difference has variance
two because each score error has variance one. That calculation bypasses
both the fitted weights and the direct pair loop.

Use `longwr_validate()` for small checks and the study script for the
full experiment. The validator draws each observed cohort once and fits
three treatment models. The full and omit-L1 estimators share the first
fit, and the latter refits only A1 on A0 and L0. Oracle weights are
`(1/q0) * (1/q1)` from the simulated assignment mechanism. The four WRs
use the same direct estimator.

```r
library(longWR)
v <- longwr_validate(c("feedback", "null"), n = c(100, 200), reps = 5,
                     truth_pairs = 1000, seed = 615)
v$truth
v$truth_map
v$status_counts
v$summary[c("scenario", "n", "estimator", "n_valid", "n_log", "bias", "bias_mcse")]
if (requireNamespace("ggplot2", quietly = TRUE)) plot_longwr(v, "performance", "bias")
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
full number requested. Bias bars show approximate 95% Monte Carlo intervals for bias conditional
on the estimated reference. The distribution plot describes the
variability of individual estimates. The reference table separately
reports its own Monte Carlo SE.

Reference generation takes O(M) time per distinct distribution with
batches of at most 50,000 pairs. Each observed cohort uses O(n)
simulation work, the existing QR-based logistic fits, and four direct
pairwise comparisons of order O(n11 × n00) each. The pilot attributed
about 88% of sampled time to the direct estimator. Only one cohort is
kept at a time, along with a growing fixed-width result table. The Phase 4
study, images and results are excluded from the package archive.

### Audit a long experiment

The [Phase 4 log](https://github.com/NtMU-GM/longWR/blob/4952a0b3fdba05bb23648d70260b431b6e76f02a/AI_USAGE.md?plain=1#L320-L344)
documents two failures. The first installed pilot lacked an export, so the
agent regenerated the namespace and help. Later, a change to a running
script caused a parse error after the results had been saved. A file on disk
was insufficient evidence of a completed run. The agent retained that object,
reran the finalized script and checked exact equality. The clean run took
195.864 seconds in R. For your own study, freeze the script and configuration
before launching it and record the process exit status along with the output.

The [study report](study/phase4/README.md) gives the pilot, full run, audit
and plot commands. The audit writes a CSV. To check the saved results without
replacing a tracked file, run it on a copy.

```sh
study_copy=$(mktemp -d)
mkdir -p "$study_copy/study/phase4"
cp study/phase4/validation.rds study/phase4/verify.R "$study_copy/study/phase4/"
(cd "$study_copy" && Rscript --vanilla study/phase4/verify.R)
```

Read [the summaries](study/phase4/summary.csv) alongside the
[reference uncertainties](study/phase4/truth.csv). In this run, at 200
subjects under poor overlap, omitting `L1` lowered raw RMSE from 1.223 to
0.681 but increased absolute bias from 0.050 to 0.523. Report both.
A simulation documents performance under specified models. Selecting the
metric after seeing which estimator wins would obscure that trade-off.

## Investigate subjects with no outcome pairs

Subject 552 followed history 10. A tool that starts from the final two
outcome groups will never inspect this row. Start by predicting what can
change when the row disappears. The set of pairs stays fixed. The two
logistic fits can change, so each surviving pair can receive a new weight.

> Delete each requested ID from the original cohort in turn. Keep the
> remaining weights matched by ID for one estimate. For the other, refit
> both models on every remaining history before choosing pairs. Keep a
> row if a fit fails. Show how reversing the input order tests alignment.

Read [the implementation](R/longwr_sensitivity.R) and
[its tests](tests/testthat/test-sensitivity.R) together. Check that the
loop removes one row from the original input each time. Force a singular
refit or delete the last subject in a target regime on a small fixture.
A fit warning, an unusable model and an undefined WR are different
outcomes. Inspect `fit_reason`, `fixed_reason` and `refit_reason` and
verify subsequent deletions still run. The tests deliberately induce these
conditions to exercise failure handling.

```r
library(longWR)
d <- longwr_simulate(1000, "poor_overlap", seed = 615)
ids <- c(10, 372, 552)
a <- longwr_sensitivity(d, ids)
b <- longwr_sensitivity(d[nrow(d):1, ], rev(ids))
x <- a$cases
y <- b$cases[match(x$id, b$cases$id), ]
stopifnot(identical(x$id, y$id), x$n_pairs[x$id == 552] == 0,
          x$wr_fixed[x$id == 552] == a$original$wr,
          x$wr_refit[x$id == 552] > a$original$wr)
for (field in c("wr_fixed", "wr_refit", "delta_weight"))
  stopifnot(isTRUE(all.equal(x[[field]], y[[field]], tolerance = 1e-10)))
print(x[c("id", "weight", "n_pairs", "wr_fixed", "wr_refit", "fit_status")])
```

A stronger check fits base R logistic models on the reduced data, forms the
realized probabilities and enumerates pairs independently. The test named
“a refit matches independent full-cohort GLMs and explicit pair enumeration”
does this on a small dataset. Reusing the package estimator on both sides
would miss a shared outcome-direction error.

### Reproduce the scan and trace the warning

The next exercise is separate from the short examples. It costs one full
pair comparison for the original cohort and up to two per deletion, plus
two treatment model fits for each cohort. Ranking here uses **all** subjects.
A selected-ID call ranks only its own rows.

```r
library(longWR)
d <- longwr_simulate(1000, "poor_overlap", seed = 615)
s <- longwr_sensitivity(d)
x <- s$cases
switcher <- x$history %in% c("01", "10")
stopifnot(sum(switcher) == 268, all(x$wr_fixed[switcher] == s$original$wr),
          all(x$refit_status == "ok"), all(is.finite(x$wr_refit)),
          isTRUE(all.equal(x$delta_refit, x$delta_fixed + x$delta_weight)))
wrank <- rank(-x$weight, ties.method = "min")
drank <- rank(-abs(x$delta_refit), ties.method = "min")
stopifnot(all(drank == x$rank), sum(wrank <= 10) == 10, sum(drank <= 10) == 10)
print(sort(x$id[wrank <= 10 & drank <= 10]))
print(table(x$fit_status, x$refit_status))
print(unique(x$fit_reason))

# Reconstruct the probability of the actual A1 decision in each reduced fit.
low <- vapply(x$id, function(i) {
  keep <- d[d$id != i, ]
  m <- glm(A1 ~ A0 + L0 + L1, data = keep, family = binomial())
  q <- plogis((2 * keep$A1 - 1) * m$linear.predictors)
  flagged <- keep$id[q < 0.01]
  if (i == 552) {
    stopifnot(length(flagged) == 0)
    return(NA_real_)
  }
  stopifnot(length(flagged) == 1, flagged == 552)
  unname(q[q < 0.01])
}, numeric(1))
stopifnot(all(is.na(low) == (x$fit_status == "ok")))
print(range(low[!is.na(low)]))
```

Four IDs (10, 372, 552 and 927) appear in both top tens. ID 76 ranks
107th by weight and seventh by absolute log change after refitting.
A large weight increases the mass of a subject's pairs, but the effect on
the ratio also depends on how those pairs split between wins and losses.
For ID 552 the change comes entirely from refitting. Its observed decision
explains the same warning in 999 highly overlapping samples. The refit
that excludes 552 has no low probability. These are retrospective checks
on one simulated cohort. No ranking supplies a rule for deleting data.

Use the [vignette](vignettes/case-deletion.Rmd) to interpret the log-scale
identity for usable estimates. Subtracting fixed from refitted log WR holds
the reduced cohort constant. For ID 957, the two changes relative to the
original have opposite signs even though both WRs exceed one. Compare a
change to zero and a ratio to one.

### Rebuild the figures and external comparisons

Run the [figure script](study/phase5/figures.R) in a disposable checkout
or use the copy below. It generates the three PNGs from a single scan.
Verify that tick labels retain the original units on the log-weight and
square-root-spaced change axes. In the second plot, verify percentages
against `100 * (wr_refit / wr_original - 1)`. Using `100 * delta_refit`
would give only a first-order approximation. Inspect both symbols and
colors at the intended reading width.

```sh
figure_copy=$(mktemp -d)
mkdir -p "$figure_copy/study/phase5" "$figure_copy/vignettes/figures"
cp study/phase5/figures.R "$figure_copy/study/phase5/"
(cd "$figure_copy" && Rscript --vanilla study/phase5/figures.R)
```

For the optional comparison, install BuyseTest and cobalt in addition to
WeightIt and WINS. Keep the candidate first on the library path. Run
`Rscript --vanilla inst/examples/compare-sensitivity.R` in the repository
root. An optional output filename saves a new CSV. The [script](inst/examples/compare-sensitivity.R)
reverses the data before the WeightIt fit and matches every weight by ID.
It supplies those weights to WINS and BuyseTest for the selected arms and
to cobalt separately within each first-treatment stratum. Compare the
[snapshot](inst/extdata/phase5-comparison.csv) and package versions. The
vignette uses the snapshot and checks its results against live calculations.
The external comparison runs separately from the build.

If results disagree, locate the first difference. Compare the fitted
probabilities and individual weights before comparing ratios. If the
weights match, inspect arm order, endpoint priority, tie credit and pair
denominators. If only the SMDs differ, inspect the stratum and the SD
used to standardize each numerator. Save the smallest discrepant dataset
and explain the cause before accepting a change to a tolerance.

### What an independent implementation adds

A separate **AI-assisted Linux review reported by the maintainer** concerned
public commit `4952a0b` and R 4.5.0. It reported a successful build,
`R CMD check --no-manual`, README examples, vignette and 683 passing
expectations, including 85 for sensitivity. For the continuous-score
fixture it reported independent sequential GLMs and an ordered-score
calculation using cumulative opponent weights for all 1,000 deletions.
The reported maximum absolute WR differences were about `1.55e-15`
(fixed) and `2.00e-15` (refitted).

The idea is to order opponents by event and score and total their weight
on either side of each subject. A comparison using cumulative weights
could expose errors shared by two direct loops. Check tied outcomes
separately. This account summarizes an earlier external report. Its scripts
and logs are unavailable in this checkout. It provides no Linux run of
the later figures or documentation and no evidence of student verification.

## Review the distribution candidate

1. Run each [README example](README.md#quick-start) in a separate fresh
   R process with the verified library first. Check `find.package("longWR")`,
   `sessionInfo()` and the rendered `vignette("case-deletion", package = "longWR")`.
   Confirm the small examples run without launching the full study.
2. Inspect `git status --short --branch`, `git diff`, `git diff --cached` and
   `git diff --check`. Check untracked files, privacy, licenses, relative links
   and figures. Stage only reviewed files. Keep the scientific changes,
   validation evidence and explanatory work identifiable in history.
3. Record commands, failures, fixes, untested cases and the exact revision.
   Distinguish package checks, an independently coded reference and personal
   review in the log. A local archive validates that archive. Test installation
   from GitHub separately once the intended revision is public.

For another statistical project, keep one tiny example with a known answer,
one different route to the same calculation and one simulation where the
scientific assumptions are explicit. Ask what each route could get wrong
even if the other two agree. That question determines the next test.
