# Intervene on both decisions. Fresh baseline and noise draws on each call
# ensure pairs compare independent subjects from the two marginal regimes.
interventional_outcomes <- function(n, regime, params) {
  l0 <- stats::rnorm(n)
  l1 <- simulate_updated(l0, regime, params)
  simulate_endpoints(l0, l1, regime, regime, params)
}

interventional_counts <- function(treated, control) {
  equal_event <- treated$B == control$B
  wins <- treated$B < control$B | (equal_event & treated$Y > control$Y)
  losses <- treated$B > control$B | (equal_event & treated$Y < control$Y)
  c(win = sum(wins), loss = sum(losses), tie = sum(equal_event & treated$Y == control$Y))
}

# Assignment coefficients have no role under interventions. Using only
# structural outcome/covariate coefficients also gives an exact cache key.
truth_parameters <- function(params) params[!grepl("^(alpha|eta)", names(params))]

simulate_truth <- function(params, pairs) {
  params <- as.list(truth_parameters(params))
  counts <- c(win = 0, loss = 0, tie = 0)
  remaining <- pairs
  while (remaining > 0) {
    batch <- min(remaining, 50000L)
    treated <- interventional_outcomes(batch, 1, params)
    control <- interventional_outcomes(batch, 0, params)
    counts <- counts + interventional_counts(treated, control)
    remaining <- remaining - batch
  }
  p <- unname(counts / pairs)
  wr <- if (p[2L] > 0) p[1L] / p[2L] else if (p[1L] > 0) Inf else NA_real_
  # Multinomial covariance between win and loss yields this delta-method
  # variance for log(p_win / p_loss). The empirical null is still reported.
  se_log <- if (all(p[1:2] > 0)) sqrt(sum(1 / p[1:2]) / pairs) else NA_real_
  se_p <- sqrt(p * (1 - p) / pairs)
  null <- all(unlist(params[c("deltaA", "betaA0", "betaA1", "gammaA0", "gammaA1")]) == 0)
  reference <- if (null) c(0.5, 0.5, 0, 1) else c(p, wr)
  data.frame(pairs = pairs, method = if (null) "analytic_null" else "monte_carlo",
             p_win = reference[1L], p_loss = reference[2L], p_tie = reference[3L], wr = reference[4L],
             wins = counts[["win"]], losses = counts[["loss"]], ties = counts[["tie"]],
             mc_p_win = p[1L], mc_p_loss = p[2L], mc_p_tie = p[3L], mc_wr = wr,
             mcse_p_win = se_p[1L], mcse_p_loss = se_p[2L], mcse_p_tie = se_p[3L],
             mcse_log_wr = se_log, mcse_wr = wr * se_log,
             null_z = if (null && is.finite(se_log)) log(wr) / se_log else NA_real_)
}
