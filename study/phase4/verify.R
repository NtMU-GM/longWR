# Independent audit of reference and study counts. Run from the repository root.
# Integrate the two independent endpoint draws conditional on independent
# baseline and updated covariates. Only the covariates are Monte Carlo draws.
v <- readRDS("study/phase4/validation.rds")
set.seed(20261125, kind = "L'Ecuyer-CMRG", normal.kind = "Inversion",
         sample.kind = "Rejection")
m <- 1000000L
draw <- function(a, treated_effect) {
  l0 <- rnorm(m)
  l1 <- 0.5 * l0 + 0.6 * a * treated_effect + rnorm(m)
  list(event = plogis(-1 + 0.5 * l0 + 0.6 * l1 - a * treated_effect),
       score_mean = -0.4 * l0 - 0.5 * l1 + a * treated_effect)
}
audit <- lapply(seq_len(nrow(v$truth)), function(i) {
  ref <- v$truth[i, ]
  treated_effect <- as.integer(ref$method != "analytic_null")
  a <- draw(1, treated_effect)
  b <- draw(0, treated_effect)
  # The independent score errors give a normal difference with variance two.
  same_event <- a$event * b$event + (1 - a$event) * (1 - b$event)
  win <- (1 - a$event) * b$event +
    same_event * pnorm((a$score_mean - b$score_mean) / sqrt(2))
  p <- mean(win)
  se <- sd(win) / sqrt(m)
  data.frame(truth_id = ref$truth_id, pairs = m, win = p, loss = 1 - p,
             wr = p / (1 - p), win_mcse = se, wr_mcse = se / (1 - p)^2,
             standardized_win_difference = (p - ref$mc_p_win) /
               sqrt(se^2 + ref$mcse_p_win^2))
})
audit <- do.call(rbind, audit)
stopifnot(all(abs(audit$standardized_win_difference) < 4))
utils::write.csv(audit, "study/phase4/reference-audit.csv", row.names = FALSE)
print(audit)

with(v, {
  stopifnot(nrow(replicates) == 4 * 4 * 500 * 4,
            all(truth$wins + truth$losses + truth$ties == truth$pairs),
            all(truth$pairs >= 1000000), sum(status_counts$n_replicates) == nrow(replicates),
            all(summary$n_requested == 500), nrow(summary) == 64,
            all(table(replicates$scenario, replicates$n, replicates$estimator) == 500),
            !anyDuplicated(replicates[c("scenario", "n", "rep", "estimator")]))
})

# Recompute full-study metrics directly from the saved positive finite WRs.
for (i in seq_len(nrow(v$summary))) {
  s <- v$summary[i, ]
  rows <- subset(v$replicates, scenario == s$scenario & n == s$n & estimator == s$estimator)
  stopifnot(all(rows$status == "ok"), all(is.finite(rows$wr)), all(rows$wr > 0))
  x <- rows$wr
  err <- x - s$reference_wr
  log_err <- log(x / s$reference_wr)
  expected <- c(mean(x), mean(err), sd(x), sqrt(mean(err^2)), mean(log_err),
                sqrt(mean(log_err^2)), sd(x)/sqrt(length(x)), median(x), IQR(x),
                mean(rows$ess_00), mean(rows$ess_11))
  fields <- c("mean_wr", "bias", "empirical_sd", "rmse", "log_bias", "log_rmse",
              "bias_mcse", "median", "iqr", "mean_ess_00", "mean_ess_11")
  stopifnot(isTRUE(all.equal(unlist(s[fields], use.names = FALSE), expected)))
}
cat("Verified the design and independently recomputed metrics for all 64 cells.\n")
