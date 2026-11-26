# Phase 4 Monte Carlo study

The study compared unadjusted WR, oracle sequential IPTW, estimated sequential
IPTW, and IPTW omitting L1 at decision 1. Each of the four scenarios used 500
cohorts at each of 200, 500, 1,000, and 3,000 subjects. Every cohort supplied
all four estimators, for 8,000 cohorts and 32,000 estimates. The seed was 615
with separate L'Ecuyer-CMRG streams for reference and replication draws.

| Scenarios | Reference WR | Win / loss / tie probabilities | Empirical WR MCSE |
| --- | ---: | --- | ---: |
| Randomized, feedback, poor overlap | 1.748212 | 0.636127 / 0.363873 / 0 | 0.003634 |
| Null | 1 exactly | 0.5 / 0.5 / 0 | 0.001996 for the empirical check |

Each distinct reference used one million independent pairs. The empirical
null gave WR 0.997755, with a standardized log difference of −1.124 from the
exact null. The separate reference audit integrates the independent endpoint
draws conditional on a fresh set of covariate pairs. It gave WR 1.748392
for the shared non-null reference. Its win probability differed from the
primary Monte Carlo result by 0.044 combined Monte Carlo standard errors.

## Selected findings

At 3,000 subjects, estimated sequential IPTW gave the following results. MCSE
in this table is the standard error of estimated bias conditional on the
reference. Empirical SD describes the variability of individual estimates.

| Scenario | Mean WR | Bias | Empirical SD | RMSE | Bias MCSE |
| --- | ---: | ---: | ---: | ---: | ---: |
| Randomized | 1.7599 | 0.0117 | 0.0889 | 0.0896 | 0.0040 |
| Null | 1.0015 | 0.0015 | 0.0684 | 0.0683 | 0.0031 |
| Feedback | 1.7487 | 0.0005 | 0.1010 | 0.1009 | 0.0045 |
| Poor overlap | 1.7558 | 0.0076 | 0.4083 | 0.4079 | 0.0183 |

At that size, unadjusted and omit-L1 bias were −0.913 and −0.346 under
feedback, and −0.558 and −0.225 under the null. The oracle mean under
feedback was 1.7509, with a bias MCSE of 0.00568. Under poor overlap at
200 subjects, omit-L1 had lower raw-WR RMSE (0.681) than full sequential
IPTW (1.223), but its bias was −0.523 versus −0.050 and its log-WR RMSE
was higher (0.523 versus 0.442). In the 3,000-subject poor-overlap cohorts,
mean ESS under fitted sequential IPTW was 155.4 for regime 00 and 358.8
for 11. Fit warnings were retained on 717 sequential-IPTW estimates and
59 omit-L1 estimates. All 32,000 WRs
were positive and finite, so all 64 summaries used 500 WRs for every WR
and log-WR metric. Tiny-cohort tests separately exercise failure accounting.

## Runtime

The 160-cohort pilot took 4.037 s and projected roughly 202 s for the full
grid. The clean full run took 195.864 s inside R and 196.59 s including
process startup and serialization. Maximum resident set size was 561.4 MiB.
The pilot's R memory profiler recorded 286.8 MiB of cumulative allocations
for one 3,000-subject poor-overlap cohort. That total counts allocations
over the full call. The finalized run reproduced the entire first study
object exactly.

## Files and reproduction

- [Reference probabilities and MCSE](truth.csv), [scenario-to-reference map](truth_map.csv),
  and [independent reference audit](reference-audit.csv).
- [All 64 performance summaries](summary.csv) and [replicate status counts](status_counts.csv).
- [Complete study object](validation.rds) with all raw replicates, coefficients,
  RNG stream states, design, and summaries. Read it with
  `readRDS("study/phase4/validation.rds")` and inspect `$replicates`.
- 300 dpi figures for [bias](bias.png), [RMSE](rmse.png),
  [log-WR distributions](distribution.png), [ESS and error](ess_error.png),
  and [failures and boundary estimates](failures.png).
- [Pilot profile](pilot.txt), [full-run resources](full-resources.txt), and
  [timing and package versions](run-info.txt).

Install the current checkout and run from the repository root. The figures
command uses ggplot2 and the local PNG graphics device. Each execution
replaces the corresponding study files. On macOS, `/usr/bin/time -l`
can measure peak resident memory for the full run.

```sh
export R_LIBS_USER="$PWD/.r-library"
R CMD INSTALL .
Rscript --vanilla study/phase4/run.R pilot
Rscript --vanilla study/phase4/run.R full
Rscript --vanilla study/phase4/verify.R
Rscript --vanilla study/phase4/run.R figures
```

These results describe the specified synthetic models and seed. Bias plots
show conditional Monte Carlo uncertainty, and log-WR boxes show sampling
variability. Reference uncertainty is reported in its own table.
