# longWR

longWR is an R package for observational researchers and biostatisticians
comparing two sustained treatment strategies with a binary adverse event and a
functional score. It fits sequential inverse probability weights on subjects
from all four treatment histories, then estimates a marginal win ratio (WR)
comparing always treated (11) with never treated (00). A lower adverse-event
indicator wins first. A higher score breaks event ties.

In a simulated cohort with poor overlap, the ten largest weights and the
ten largest absolute changes in log WR after refitting identified only
four subjects in common. Subject 552 contributed zero outcome pairs, yet deleting that
subject and refitting the treatment models raised the WR by 2.06%.

![Case deletion in 1,000 simulated subjects. The scatterplot compares weight and absolute log WR change. The connected dots show fixed and refitted changes for five cases selected after the scan.](study/phase5/overview.png)

See the [worked vignette](vignettes/case-deletion.Rmd) and the
[identification assumptions](SPEC.md).

## Install from GitHub

Install any missing build tools with
`install.packages(c("remotes", "knitr", "rmarkdown"))` and make sure
Pandoc is available. Run this command in R to include the rendered vignette.

```r
remotes::install_github("NtMU-GM/longWR", ref = "main", build_vignettes = TRUE, upgrade = "never")
```

Open the worked example with `vignette("case-deletion", package = "longWR")`.

## Install from a local checkout

From the repository root, use a project library and build the source archive
to include the rendered vignette. The build uses R, knitr, rmarkdown and
Pandoc. Install any missing R build packages with
`install.packages(c("knitr", "rmarkdown"))` in the same library.

```sh
export R_LIBS_USER="$PWD/.r-library"
mkdir -p "$R_LIBS_USER"
R CMD build .
R CMD INSTALL --install-tests -l "$R_LIBS_USER" longWR_0.1.0.9000.tar.gz
R
```

## Example 1 · Which subjects change the weighted WR?

```r
library(longWR)
d <- longwr_simulate(n = 1000, scenario = "poor_overlap", seed = 615)
w <- longwr_weights(d)
w$history_counts
w[c("status", "reason")]
longwr_estimate(d, w)[c("wr", "p_win", "p_loss", "p_tie")]

dg <- longwr_diagnostics(d, w)
subset(dg$weight_summary, weighting == "w" & history %in% c("11", "00"),
       select = c(history, n, ess))
s <- longwr_sensitivity(d, ids = c(10, 372, 552))
s$cases[c("id", "history", "n_pairs", "wr_fixed", "wr_refit", "fit_status")]
```

All four histories contribute to both treatment models. Only 11 and 00
subjects contribute outcome pairs. Deleting ID 552 (history 10) keeps the
original fixed-weight WR of 1.632667 and changes the refitted WR to 1.666280.
The vignette shows how to interpret this alongside the second-stage balance
within each prior treatment group and the model's overlap warning.
To regenerate all three figures, run `Rscript --vanilla study/phase5/figures.R`
from the repository root with this checkout installed and ggplot2 available.
The [figure script](study/phase5/figures.R) runs the full scan once and
prints both top-ten lists and their intersection.

Use `plot_longwr(dg, "balance")`, `"overlap"` or `"weights"` to inspect
the diagnostics graphically. For a hand-calculated WR of 4 with supplied
weights, run `example(longwr_estimate)` or see the [estimator example](man/longwr_estimate.Rd).

## Example 2 · Compare four estimators in a small simulation

```r
library(longWR)
v <- longwr_validate(scenarios = "feedback", n = c(200, 500), reps = 5,
                     truth_pairs = 10000, seed = 615)
v$truth
v$summary[c("n", "estimator", "n_valid", "bias", "rmse")]
if (requireNamespace("ggplot2", quietly = TRUE))
  plot_longwr(v, "performance", metric = "bias")
```

The validation compares unadjusted WR, oracle IPTW, estimated sequential
IPTW, and IPTW omitting L1 on the same cohorts. The final Phase 4 study used
500 cohorts in each of 16 scenario and sample-size cells and one million
independent interventional pairs per reference distribution. Its
[study report](study/phase4/README.md) links the results, figures and
reproduction commands.

## Verification and release status

The Phase 5 implementation suite passed 683 expectations, including 85 for
case deletion. Both README examples and the vignette ran against a clean
installation of version `0.1.0.9000` on macOS arm64 with R 4.4.1.
`R CMD check --no-manual` passed on the source archive. On the vignette
cohort, WeightIt reproduced the individual
cumulative weights, BuyseTest and WINS reproduced the original WR, and cobalt
reproduced both within-history SMDs. The
[comparison script](inst/examples/compare-sensitivity.R) prints the results
and versions. It requires WeightIt, BuyseTest, cobalt and WINS. To run the
tests after a local installation with `--install-tests`, make testthat, WeightIt and WINS
available on the R library path and run
`testthat::test_package("longWR", stop_on_failure = TRUE)`.

Mingyuan Kang maintains longWR under the
[GNU General Public License, version 3](LICENSE).
