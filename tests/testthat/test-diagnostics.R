diagnostic_fixture <- function() {
  d <- data.frame(id = letters[1:8], A0 = rep(0:1, each = 4), A1 = rep(rep(0:1, each = 2), 2),
                  L0 = c(0, 2, 2, 4, 4, 6, 6, 8), B = 0, Y = 0)
  d$L1 <- d$L0 + 10 * d$A0
  r0 <- c(1, 3, 1, 1, 1, 1, 1, 3)
  r1 <- c(2, 1, 1, 3, 1, 3, 3, 1)
  weights <- structure(list(id = d$id, q0 = 1 / r0, q1 = 1 / r1,
                            r0 = r0, r1 = r1, w = r0 * r1,
                            status = "ok", reason = NA_character_, warnings = character(),
                            models = list()), class = "longwr_weights")
  list(data = d, weights = weights)
}

test_that("SMD uses fixed unweighted SDs and the correct history-specific weights", {
  f <- diagnostic_fixture()
  dg <- longwr_diagnostics(f$data, f$weights)
  b <- dg$balance
  t0 <- b[b$stage == "t0", ]
  expect_equal(t0$weighting, c("unit", "r0"))
  expect_equal(t0$covariate, rep("L0", 2))
  expect_equal(t0$pooled_sd, rep(sqrt(8/3), 2))
  expect_equal(t0$smd, c(4, 14/3) / sqrt(8/3))
  t1 <- b[b$stage == "t1" & b$covariate == "L0", ]
  expect_equal(t1$stratum, rep(c("A0=0", "A0=1"), each = 3))
  expect_equal(t1$weighting, rep(c("unit", "r0", "w"), 2))
  expect_equal(t1$pooled_sd, rep(sqrt(2), 6))
  expect_equal(t1$smd, c(2, 1.5, 2.3, 2, 2.5, 1.5) / sqrt(2))
  expect_equal(b$smd[b$stage == "t1" & b$covariate == "L1"], t1$smd)
  final <- b[b$stage == "final", ]
  expect_equal(final$covariate, rep("L0", 2))
  expect_equal(final$n_target, rep(8L, 2))
  expect_equal(final$target_mean, c(4, 4))
  expect_equal(final$mean_0, c(1, 1.2))
  expect_equal(final$mean_1, c(7, 7))
  expect_equal(final$diff_0_target, c(-3, -2.8))
  expect_equal(final$diff_1_target, c(3, 3))
  expect_equal(final$smd, c(6, 5.8) / sqrt(2))
})

test_that("history counts, conditional overlap, thresholds and ESS have correct denominators", {
  f <- diagnostic_fixture()
  dg <- longwr_diagnostics(f$data, f$weights, weight_threshold = 2.5,
                            probability_threshold = 0.4, small_group = 3)
  expect_equal(dg$history_counts$history, c("00", "01", "10", "11"))
  expect_equal(dg$history_counts$n, rep(2L, 4))
  expect_equal(dg$selected_fraction, 0.5)
  expect_identical(dg$score_source, "reconstructed")
  ov <- dg$overlap
  expect_equal(ov$n, c(rep(4, 4), rep(2, 4)))
  row <- ov[ov$stage == "t1" & ov$stratum == "A0=0" & ov$treatment == 0, ]
  expect_equal(c(row$q_min, row$q_median, row$q_max), c(0.5, 0.75, 1))
  expect_equal(c(row$e_min, row$e_median, row$e_max), c(0, 0.25, 0.5))
  row <- ov[ov$stage == "t1" & ov$stratum == "A0=0" & ov$treatment == 1, ]
  expect_equal(c(row$n_low, row$fraction_low), c(1, 0.5))
  ws <- dg$weight_summary
  final <- ws[ws$weighting == "w" & ws$history %in% c("00", "11"), ]
  expect_equal(final$ess, c(25/13, 2))
  expect_equal(final$n_above, c(1, 2))
  expect_equal(final$fraction_above, c(0.5, 1))
  expect_equal(final$median, c(2.5, 3))
  expect_equal(final$max, c(3, 3))
  expect_equal(ws$ess[ws$weighting == "r0" & ws$history == "00"], 16/10)
  expect_equal(ws$ess[ws$weighting == "r1" & ws$history == "00"], 9/5)
  expect_true(all(c("small_group", "low_probability", "extreme_weights") %in% dg$flags$flag))
  expect_equal(dg$thresholds, list(weight = 2.5, probability = 0.4, small_group = 3))
})

test_that("weight scaling avoids overflow and explicitly handles zero and invalid values", {
  f <- diagnostic_fixture()
  extreme <- f$weights
  extreme$w[1:2] <- .Machine$double.xmax * c(0.5, 1)
  extreme$w[3:4] <- c(0, .Machine$double.xmax)
  extreme$w[5:6] <- c(3, Inf)
  extreme$w[7:8] <- 0
  dg <- longwr_diagnostics(f$data, extreme)
  tab <- subset(dg$weight_summary, weighting == "w" & history != "all")
  expect_equal(tab$ess, c(9/5, 1, NA, NA))
  expect_true(all(tab$ess <= tab$n_positive, na.rm = TRUE))
  expect_equal(tab$status, c("ok", "ok", "invalid_weights", "zero_weight"))
  expect_equal(tab$n_invalid, c(0, 0, 1, 0))
  expect_equal(tab$median[3], 3)
  post <- subset(dg$balance, stage == "t1" & stratum == "A0=0" &
                  weighting == "w" & covariate == "L0")
  expect_equal(post$mean_0, 4/3)
  expect_equal(post$mean_1, 4)
  expect_equal(post$smd, (4 - 4/3)/sqrt(2))
  expect_identical(subset(dg$balance, stage == "final" & weighting == "w")$status, "zero_weight")
  expect_true(all(c("invalid_weights", "zero_weight") %in% dg$flags$flag))
})

test_that("empty, singleton and constant covariate comparisons stay in the tables", {
  f <- diagnostic_fixture()
  d <- f$data
  d$L0 <- d$A0
  d$L1 <- 9
  dg <- longwr_diagnostics(d, f$weights)
  opposite <- subset(dg$balance, stage == "t0")
  expect_true(all(is.na(opposite$smd)))
  expect_equal(opposite$abs_mean_diff, c(1, 1))
  expect_true(all(opposite$status == "zero_variance"))
  same <- subset(dg$balance, stage == "t1" & covariate == "L1")
  expect_true(all(same$smd == 0 & same$status == "zero_variance"))
  d$A1[c(1, 2, 7)] <- c(1, 1, 0)
  dg <- longwr_diagnostics(d, f$weights)
  expect_equal(dg$history_counts$n, c(0, 4, 3, 1))
  expect_true(all(subset(dg$balance, stratum == "A0=0")$status == "empty_group"))
  expect_true(all(subset(dg$balance, stratum == "A0=1")$status == "insufficient_variance"))
  expect_true(all(subset(dg$balance, stage == "final")$status == "empty_group"))
  expect_true(all(subset(dg$weight_summary, history == "00")$status == "empty_group"))
  empty <- f$weights
  for (field in c("id", "q0", "q1", "r0", "r1", "w")) empty[[field]] <- empty[[field]][0]
  dg <- longwr_diagnostics(d[0, ], empty)
  expect_true(is.na(dg$selected_fraction))
  expect_true(all(dg$overlap$status == "empty_group"))
  expect_true(all(dg$balance$status == "empty_group"))
})

test_that("failed models preserve crude and unaffected-stage diagnostics", {
  d <- longwr_simulate(100, seed = 42)
  d$L1 <- d$L0
  w <- longwr_weights(d)
  dg <- longwr_diagnostics(d, w)
  expect_identical(dg$fit$status, "rank_deficient")
  expect_true(dg$fit$models$A1$rank_deficient)
  expect_true(any(dg$flags$scope == "model" & dg$flags$flag == "rank_deficient"))
  expect_true(all(subset(dg$overlap, stage == "t1")$status == "invalid_probabilities"))
  expect_true(all(subset(dg$overlap, stage == "t0")$status == "ok"))
  expect_true(all(subset(dg$balance, weighting == "w")$status == "invalid_weights"))
  expect_true(all(subset(dg$balance, weighting %in% c("unit", "r0"))$status == "ok"))
  expect_true(all(is.na(subset(dg$weight_summary, weighting == "w")$ess)))
  poor <- longwr_simulate(1000, "poor_overlap", 615)
  fitted <- longwr_weights(poor)
  weak <- longwr_diagnostics(poor, fitted)
  expect_true("fit_warning" %in% weak$flags$flag)
  expect_identical(weak$fit$warnings, fitted$warnings)
})

test_that("exact fitted scores retain the small tail when realized q rounds to one", {
  f <- diagnostic_fixture()
  w <- f$weights
  w$q0[1] <- 1
  w$e0 <- ifelse(f$data$A0 == 1, w$q0, 1 - w$q0)
  w$e1 <- ifelse(f$data$A1 == 1, w$q1, 1 - w$q1)
  w$e0[1:4] <- 1e-25
  dg <- longwr_diagnostics(f$data, w)
  expect_identical(dg$score_source, "fitted")
  expect_identical(dg$overlap$e_min[1], 1e-25)
  expect_identical(dg$overlap$e_max[1], 1e-25)
  expect_equal(dg$overlap$q_max[1], 1)
})

test_that("diagnostics align keyed weights under permutations and custom mappings", {
  d <- longwr_simulate(100, seed = 42)
  w <- longwr_weights(d)
  expected <- longwr_diagnostics(d, w)
  expect_equal(longwr_diagnostics(d[nrow(d):1, ], w), expected)
  names(d)[1:7] <- c("Person ID", "first dose", "second dose", "pre value",
                     "follow-up value", "adverse", "score")
  d[["pre squared"]] <- d[["pre value"]]^2
  d[["follow-up flag"]] <- d[["follow-up value"]] > 0
  map <- list(id = "Person ID", treatment = c("first dose", "second dose"),
              baseline = c("pre value", "pre squared"),
              updated = c("follow-up value", "follow-up flag"),
              outcomes = c("adverse", "score"))
  w <- do.call(longwr_weights, c(list(data = d), map))
  dg <- do.call(longwr_diagnostics, c(list(data = d, weights = w), map))
  expect_equal(unique(subset(dg$balance, stage == "t1")$covariate), c(map$baseline, map$updated))
  expect_equal(unique(subset(dg$balance, stage == "final")$covariate), map$baseline)
  expect_error(do.call(longwr_diagnostics, c(list(data = d[-1, ], weights = w), map)), "match all data IDs")
})

test_that("diagnostics reject malformed weight objects and cutoffs", {
  f <- diagnostic_fixture()
  expect_error(longwr_diagnostics(f$data, f$weights$w), "longwr_weights")
  missing <- f$weights
  missing$q0 <- NULL
  expect_error(longwr_diagnostics(f$data, missing), "q0")
  bad <- f$weights
  bad$r1 <- matrix(bad$r1)
  expect_error(longwr_diagnostics(f$data, bad), "one numeric value")
  expect_error(longwr_diagnostics(f$data, f$weights, weight_threshold = Inf), "weight_threshold")
  expect_error(longwr_diagnostics(f$data, f$weights, probability_threshold = 0), "probability_threshold")
  expect_error(longwr_diagnostics(f$data, f$weights, small_group = 2.5), "small_group")
})

test_that("each diagnostic view draws and returns the object invisibly", {
  f <- diagnostic_fixture()
  dg <- longwr_diagnostics(f$data, f$weights)
  d <- longwr_simulate(100, seed = 42)
  failed <- longwr_diagnostics(d, longwr_weights(transform(d, L1 = L0)))
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  margins <- graphics::par("mar")
  for (view in c("balance", "overlap", "weights")) {
    result <- withVisible(plot_longwr(dg, view))
    expect_false(result$visible)
    expect_identical(result$value, dg)
    expect_identical(graphics::par("mar"), margins)
    expect_no_error(plot_longwr(failed, view))
  }
  expect_error(plot_longwr(list()), "longwr_diagnostics")
  expect_error(plot_longwr(dg, "performance"), "simulation validation")
  expect_error(plot_longwr(structure(list(), class = "longwr_diagnostics"), "weights"),
               "weight_summary")
})

test_that("a final-regime mediator difference does not enter baseline balance", {
  f <- diagnostic_fixture()
  f$data$L0[7:8] <- f$data$L0[1:2]
  f$data$L1[7:8] <- 10 + f$data$L1[1:2]
  f$weights$w[7:8] <- f$weights$w[1:2]
  dg <- longwr_diagnostics(f$data, f$weights)
  final <- subset(dg$balance, stage == "final" & weighting == "w")
  expect_equal(final$smd, 0)
  expect_identical(final$covariate, "L0")
  expect_equal(weighted.mean(f$data$L1[7:8], f$weights$w[7:8]) -
                 weighted.mean(f$data$L1[1:2], f$weights$w[1:2]), 10)
})
