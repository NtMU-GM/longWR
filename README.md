# longWR

**Can a subject who contributes no outcome pairs change the win ratio?**
In a simulated cohort, deleting subject 552 left the win ratio (WR) at
1.632667 with fixed weights. Refitting both treatment models raised it to
1.666280 (+2.06%).

longWR helps biostatisticians and observational researchers compare always
treating (11) with never treating (00) at two binary decisions. It estimates
a marginal WR for a binary adverse event followed in priority by a numeric
score. Supply one complete row per subject, including baseline and updated
covariates.

WeightIt and WINS together can reproduce the point estimate. longWR links
sequential inverse probability of treatment weighting (IPTW) to
history-specific balance checks and case deletion with fixed and refitted
weights, including subjects outside the outcome comparison.

**Distribution.** longWR is currently a development version
(`0.1.0.9000`) intended for research and teaching. It has not been submitted
to CRAN because the package is still under active development.
Distribution through [GitHub](https://github.com/NtMU-GM/longWR) allows
readers to install the package and reproduce the simulation study and
case-deletion analysis from the same revision.

[Install](#installation) · [Run the examples](#quick-start) ·
[Worked vignette](vignettes/case-deletion.Rmd) ·
[Simulation report](study/phase4/README.md) ·
[Software comparison](#software-comparison) · [Coding tutorial](AGENTIC_TUTORIAL.md)

![In 1,000 simulated subjects, only four IDs rank in both top tens. For ID 552 only refitting changes the WR. For ID 957 the changes have opposite signs and both WRs exceed one.](study/phase5/overview.png)

*Poor overlap, seed 615.* The left panel compares original weight with
absolute change in log WR after refitting. The right panel shows signed
changes for five cases chosen after the scan. [Reproduce the figures](study/phase5/figures.R).

## Installation

In R, install `remotes` once if needed. The core analysis uses only packages
shipped with R. The default installation skips the vignette build.

```r
install.packages("remotes")
remotes::install_github("NtMU-GM/longWR", ref = "main", upgrade = "never")
```

To read the **rendered vignette**, use the following installation instead
with Pandoc available. `force = TRUE` also rebuilds an existing installation
of the same revision. Restart R first if longWR is loaded.

```r
install.packages(c("remotes", "knitr", "rmarkdown"))
stopifnot(rmarkdown::pandoc_available())
remotes::install_github("NtMU-GM/longWR", ref = "main", build_vignettes = TRUE,
                        force = TRUE, upgrade = "never")
vignette("case-deletion", package = "longWR")
```

For an exact revision, replace `"main"` with its public commit SHA.
Only the performance plot and figure scripts need ggplot2.
See [local builds, tests and optional packages](AGENTIC_TUTORIAL.md#build-and-test-a-checkout).

## Quick start

Each example runs in a fresh R session. For a four-subject calculation with
supplied weights, run `library(longWR)` followed by `example(longwr_estimate)`.

### Example 1. Which subjects change the WR?

```r
library(longWR)
d <- longwr_simulate(n = 1000, scenario = "poor_overlap", seed = 615)
w <- longwr_weights(d)
w[c("history_counts", "status", "reason")]
longwr_estimate(d, w)[c("wr", "p_win", "p_loss", "p_tie")]

dg <- longwr_diagnostics(d, w)
subset(dg$weight_summary, weighting == "w" & history %in% c("11", "00"),
       select = c(history, n, ess))
s <- longwr_sensitivity(d, ids = c(10, 372, 552))
s$cases[c("id", "history", "n_pairs", "wr_fixed", "wr_refit",
          "fit_status", "refit_status")]
```

The 318 subjects in 00 have a weight-based effective sample size (ESS) of
31.9. One fitted probability of an observed second decision is below 0.01.
The warning persists after deleting 10 or 372, yet both WRs remain estimable.
Subject 552 followed 10 and contributed to both models. Removing that subject
changes how the remaining pairs count only when the weights are refitted.
Use `plot_longwr(dg, "balance")`, `"overlap"` or `"weights"` to investigate.

### Example 2. How does adjustment perform under feedback?

```r
library(longWR)
v <- longwr_validate(scenarios = "feedback", n = c(200, 500), reps = 5,
                     truth_pairs = 10000, seed = 615)
v$truth
v$summary[c("n", "estimator", "n_valid", "bias", "rmse")]
if (requireNamespace("ggplot2", quietly = TRUE))
  plot_longwr(v, "performance", metric = "bias")
```

Compare the crude WR, IPTW using known assignment probabilities, fitted
sequential IPTW and a fit omitting the updated covariate. Five replications
illustrate the output. Use the [full study](study/phase4/README.md) to assess
performance.

## Software comparison

The [comparison script](inst/examples/compare-sensitivity.R) and
[saved results](inst/extdata/phase5-comparison.csv) cover the original cohort
in Example 1. We ran the first four comparisons. The causalWins row describes
documentation only.

| Software | Purpose and function | How it relates to this analysis |
| --- | --- | --- |
| [WeightIt](https://ngreifer.github.io/WeightIt/reference/weightitMSM.html) | Longitudinal weights, `weightitMSM()` | Fit both models before selection. All 1,000 unstabilized weights agreed by ID. |
| [WINS](https://cran.r-project.org/web/packages/WINS/refman/WINS.html) | Prioritized win statistics, `win.stat()` | Supply weights for 11 versus 00 and specify endpoint directions to reproduce the WR. |
| [BuyseTest](https://cran.r-project.org/web/packages/BuyseTest/refman/BuyseTest.html) | Generalized pairwise comparisons, `BuyseTest()` | Set observation weights, priority and tie rules to reproduce all three probabilities and the WR. |
| [cobalt](https://ngreifer.github.io/cobalt/articles/faq.html) | Covariate balance, `bal.tab()` | Split by first treatment and use the same weights and pooled SD to reproduce both standardized mean differences for `L1`. |
| [causalWins](https://github.com/cran/causalWins/blob/master/vignettes/vignette_winRatio.Rmd) | Covariate-based pairing, `nn_win_ratio()` | Its matched comparison targets a shared covariate profile (Even and Josse, 2026). Here the two marginal draws are independent. |
| longWR | Sequential IPTW, diagnostics and `longwr_sensitivity()` | Delete any ID, including 01 or 10. Compare retaining the other weights with refitting both models on all remaining histories. |

To repeat both analyses with separate tools, keep a copy of the original
weights keyed by ID, refit on each reduced cohort, then run the same
11-versus-00 comparison with each set of weights. Agreement on a point
estimate does not validate causal assumptions or an uncertainty interval.

## Methods and limits

- **Data.** Use independent rows with unique `id` and fully observed
  `L0 → A0 → L1 → A1 → (B, Y)`. Supply one or more covariates per stage
  via `baseline` and `updated`. `L1` can respond to `A0` and predict both
  `A1` and the endpoints. This is treatment-confounder feedback
  (Hernán and Robins, 2020, Part III).
- **Target.** Pocock et al. (2012) introduced the WR for prioritized outcomes.
  Draw independently from the baseline population under 11 and
  under 00. Lower adverse-event status `B` wins first, then higher `Y`.
  Exact equality on both is a tie. WR divides the probability of an 11 win
  by that of an 11 loss. Small loss probabilities can destabilize the ratio.
- **Estimation.** Wang et al. (2025) describe IPTW adjustment of the WR for
  baseline imbalances. For two treatment decisions, longWR uses sequential
  weighting (Robins et al., 2000). Fit main-effects logistic models `A0 ~ L0` and
  `A1 ~ A0 + L0 + L1` on all histories. Weight each subject by the inverse
  product of the two observed-decision probabilities. Normalize within
  11 and 00 and sum products of weights over each pair category.
  Check second-stage balance separately within each `A0` group (Jackson, 2016).
  Only baseline balance is targeted between final regimes.
- **Interpretation.** A causal reading requires well-defined interventions,
  consistency, no interference, sequential exchangeability, positivity,
  correct timing and valid probability models (Cole and Hernán, 2008).
  Diagnostics cannot establish these assumptions. Endpoints must be defined
  for everyone. The package provides no censoring adjustment or validated
  confidence intervals.
  Case deletion is a descriptive sensitivity analysis. It cannot by itself
  justify exclusion. See the [scientific specification](SPEC.md) for
  assumptions and design goals.

## Validation and reproducibility

The [tests](tests/testthat) include a hand-checkable WR of 4, independent
pair enumeration, failed fits and ID permutations. In the
[8,000-cohort study](study/phase4/README.md), fitted IPTW at 3,000 subjects
averaged 1.7487 under feedback against a simulated reference of 1.7482
(Monte Carlo SE 0.0036). Across 500 cohorts, the empirical SD was 0.1010
under feedback and 0.4083 under poor overlap. These results depend on the
simulation models.

On macOS arm64 with R 4.4.1, all 683 test expectations passed and
`R CMD check --no-manual` returned OK. The [tutorial](AGENTIC_TUTORIAL.md)
covers independent checks, profiling and rebuilding the figures. The
[AI usage log](AI_USAGE.md) records agent contributions and verification history.

## References and license

- Cole SR, Hernán MA (2008). [Constructing inverse probability weights for marginal structural models](https://pmc.ncbi.nlm.nih.gov/articles/PMC2732954/).
  *American Journal of Epidemiology*, 168(6), 656–664.
  [doi:10.1093/aje/kwn164](https://doi.org/10.1093/aje/kwn164)
- Even M, Josse J (2026). [Rethinking the Win Ratio: A Causal Framework for Hierarchical Outcome Analysis](https://arxiv.org/abs/2501.16933).
  [arXiv:2501.16933v4](https://arxiv.org/abs/2501.16933v4), revised 23 March 2026. First posted in 2025.
- Hernán MA, Robins JM (2020). [*Causal Inference: What If*](https://miguelhernan.org/whatifbook).
  Boca Raton, FL: Chapman & Hall/CRC.
- Jackson JW (2016). [Diagnostics for confounding of time-varying and other joint exposures](https://pmc.ncbi.nlm.nih.gov/articles/PMC5308856/).
  *Epidemiology*, 27(6), 859–869.
  [doi:10.1097/EDE.0000000000000547](https://doi.org/10.1097/EDE.0000000000000547)
- Pocock SJ, Ariti CA, Collier TJ, Wang D (2012). The win ratio: a new
  approach to the analysis of composite endpoints in clinical trials based
  on clinical priorities. *European Heart Journal*, 33(2), 176–182.
  [doi:10.1093/eurheartj/ehr352](https://doi.org/10.1093/eurheartj/ehr352)
- Robins JM, Hernán MA, Brumback B (2000). Marginal structural models and
  causal inference in epidemiology. *Epidemiology*, 11(5), 550–560.
  [doi:10.1097/00001648-200009000-00011](https://doi.org/10.1097/00001648-200009000-00011)
- Wang D, Zheng S, Cui Y, He N, Chen T, Huang B (2025).
  [Adjusted win ratio using the inverse probability of treatment weighting](https://pubmed.ncbi.nlm.nih.gov/37947400/).
  *Journal of Biopharmaceutical Statistics*, 35(1), 21–36.
  [doi:10.1080/10543406.2023.2275759](https://doi.org/10.1080/10543406.2023.2275759)

Mingyuan Kang maintains longWR under [GPL-3](LICENSE). The examples and
study use simulated data generated by longWR. The linked packages supply
the comparison methods. ggplot2 draws the study and case-deletion figures.
Third-party packages retain their respective licenses.
