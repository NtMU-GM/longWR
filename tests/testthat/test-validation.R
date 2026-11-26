test_that("paired truth classifications agree with manual comparisons", {
  treated <- list(B = c(0, 1, 0, 1, 0, 1), Y = c(-2, 5, 4, 4, 5, -10))
  control <- list(B = c(1, 0, 0, 1, 0, 0), Y = c(2, 0, 5, 4, 4, 5))
  expect_equal(interventional_counts(treated, control), c(win = 2, loss = 3, tie = 1))
})

test_that("interventional generation independently reproduces the structural equations", {
  n <- 400
  set.seed(22)
  truth <- simulate_truth(simulation_parameters("feedback"), n)
  # Replay independently from the specified coefficients. Use lexicographic
  # ordering via a score rank within event groups rather than the truth kernel.
  draw <- function(a) {
    x <- rnorm(n)
    l1 <- 0.5 * x + 0.6 * a + rnorm(n)
    event <- rbinom(n, 1, plogis(-1 + 0.5 * x + 0.6 * l1 - a))
    score <- -0.4 * x - 0.5 * l1 + a + rnorm(n)
    list(event = event, score = score)
  }
  set.seed(22)
  t <- draw(1)
  c <- draw(0)
  order <- order(c(-t$event, -c$event), c(t$score, c$score))
  rank <- integer(2 * n)
  rank[order] <- seq_along(order)
  wins <- sum(rank[seq_len(n)] > rank[n + seq_len(n)])
  expect_equal(truth$wins, wins)
  expect_equal(truth$losses, n - wins)
  expect_equal(truth$ties, 0)
  expect_equal(truth$wr, wins / (n - wins))
  # In the no-tie case a binomial calculation of the logit SE is independent.
  expect_equal(truth$mcse_log_wr, 1 / sqrt(n * (wins/n) * (1 - wins/n)))
})

test_that("null truth is exact and outcome-identical scenarios share truth", {
  set.seed(22)
  v <- longwr_validate(n = 40, reps = 1, truth_pairs = 5000, seed = 615)
  null <- subset(v$truth, method == "analytic_null")
  expect_equal(unlist(null[c("p_win", "p_loss", "p_tie", "wr")], use.names = FALSE),
               c(0.5, 0.5, 0, 1))
  expect_lt(abs(null$null_z), 4)
  expect_equal(nrow(v$truth), 2)
  expect_length(unique(subset(v$truth_map, scenario != "null")$truth_id), 1)
  f <- longwr_validate("poor_overlap", 40, 1, 5000, 615)
  expect_equal(f$truth, subset(v$truth, truth_id == f$truth$truth_id))
  for (scenario in c("randomized", "poor_overlap")) {
    expect_identical(truth_parameters(simulation_parameters(scenario)),
                     truth_parameters(simulation_parameters("feedback")))
  }
})

test_that("crude, oracle and fitted validation reuse the expected weights", {
  d <- longwr_simulate(250, seed = 615)
  weights <- validation_weights(d)
  expect_equal(weights$oracle$w, 1 / (d$q0 * d$q1))
  full <- longwr_weights(d)
  expect_identical(weights$sequential$w, full$w)
  reduced <- stats::glm(A1 ~ A0 + L0, data = d, family = stats::binomial())
  q1 <- ifelse(d$A1 == 1, fitted(reduced), 1 - fitted(reduced))
  expect_equal(weights$omit_L1$w, full$r0 / q1)
  expect_identical(weights$omit_L1$q0, full$q0)
  fit <- validation_cohort(d)
  expect_equal(fit$wr, vapply(weights, function(x) longwr_estimate(d, x$w)$wr, numeric(1)),
               ignore_attr = TRUE)
  take <- d$A0 == 1 & d$A1 == 1
  expect_equal(fit$ess_11[2], sum(weights$oracle$w[take])^2 / sum(weights$oracle$w[take]^2))
  d <- longwr_simulate(100, "randomized", seed = 42)
  fit <- validation_cohort(d)
  expect_equal(fit$wr[1], fit$wr[2])
})

test_that("the study is reproducible and keeps separate streams", {
  set.seed(918)
  prior <- .Random.seed
  v <- longwr_validate(n = c(3, 30), reps = 2, truth_pairs = 100, seed = 10)
  expect_identical(.Random.seed, prior)
  expect_identical(v, longwr_validate(n = c(3, 30), reps = 2, truth_pairs = 100, seed = 10))
  longer_truth <- longwr_validate(n = c(3, 30), reps = 2, truth_pairs = 109, seed = 10)
  fields <- setdiff(names(v$replicates), "reference_wr")
  expect_identical(v$replicates[fields], longer_truth$replicates[fields])
  expect_equal(nrow(v$replicates), 4 * 2 * 2 * 4)
  expect_equal(sum(v$status_counts$n_replicates), nrow(v$replicates))
  expect_false(identical(v$config$truth_stream, v$config$replicate_stream))
  expect_true(any(v$replicates$status == "empty_regime"))
  expect_true(any(is.na(v$replicates$wr)))
  expect_error(longwr_validate(n = c(50, 50)), "distinct")
  expect_error(longwr_validate(scenarios = "wrong"), "scenarios")
  expect_error(longwr_validate(n = 1.5), "positive integers")
  expect_error(longwr_validate(reps = -1), "reps")
  expect_error(longwr_validate(truth_pairs = Inf), "truth_pairs")
  expect_error(longwr_validate(seed = NA), "seed")
})

test_that("failed fits stay in results and the crude and oracle paths still run", {
  d <- longwr_simulate(240, seed = 615)
  local_mocked_bindings(longwr_weights = function(...) stop("unexpected fitting error"),
                        .package = "longWR")
  rows <- validation_cohort(d)
  expect_true(all(is.finite(rows$wr[1:2])))
  expect_identical(rows$status[3:4], rep("weight_error", 2))
  expect_true(all(is.na(rows$wr[3:4])))
  expect_true(all(rows$reason[3:4] == "unexpected fitting error"))
  rows <- validation_cohort(simpleError("simulated generation failure"))
  expect_true(all(rows$status == "simulation_error"))
  expect_equal(nrow(rows), 4)
})

test_that("summary denominators and metrics agree with independent calculations", {
  rows <- data.frame(wr = c(0, 1, 3, Inf, NA, 5),
                     status = c("zero_win", "ok", "ok", "zero_loss", "empty_regime", "numeric_range"),
                     ess_00 = c(1, 2, 3, 4, NA, NA), ess_11 = c(2, 3, 4, 5, 6, NA),
                     min_q0 = c(NA, 0.25, 0.5, 0.25, 0.5, NA), min_q1 = NA_real_)
  s <- validation_summary(rows, 2, "feedback", 40, "oracle", 1)
  expect_equal(unlist(s[c("n_valid", "n_error", "n_log", "n_failed", "n_undefined",
                          "n_zero", "n_infinite", "n_excluded_finite")], use.names = FALSE),
               c(3, 3, 2, 2, 1, 1, 1, 1))
  expect_equal(s$failure_rate, 2/6)
  expect_equal(s$mean_wr, 4/3)
  expect_equal(s$bias, -2/3)
  expect_equal(s$empirical_sd, sqrt(7/3))
  expect_equal(s$rmse, sqrt(2))
  expect_equal(s$bias_mcse, sqrt(7)/3)
  expect_equal(s$log_bias, log(3/4)/2)
  expect_equal(s$log_rmse, sqrt((log(1/2)^2 + log(3/2)^2)/2))
  expect_equal(c(s$median, s$q25, s$q75, s$iqr), c(1, 0.5, 2, 1.5))
  expect_equal(c(s$n_ess_00, s$n_ess_11, s$n_min_q0, s$n_min_q1), c(4, 5, 4, 0))
  undef <- validation_summary(rows, Inf, "feedback", 40, "oracle", 1)
  expect_equal(undef$n_error, 0L)
  expect_true(is.na(undef$rmse))
  expect_equal(undef$n_log, 0L)
  expect_equal(undef$n_valid, 3L)
  big <- rows[2:3, ]
  big$wr <- c(0, .Machine$double.xmax)
  scaled <- validation_summary(big, 1, "feedback", 40, "oracle", 1)
  expect_true(is.finite(scaled$rmse))
  expect_equal(scaled$rmse/.Machine$double.xmax, 1/sqrt(2))
})

test_that("the five performance metrics draw without warnings", {
  skip_if_not_installed("ggplot2")
  v <- longwr_validate(n = c(30, 70), reps = 3, truth_pairs = 300)
  grDevices::pdf(NULL)
  on.exit(grDevices::dev.off())
  for (metric in c("bias", "rmse", "distribution", "ess_error", "failures")) {
    expect_no_warning(result <- withVisible(plot_longwr(v, "performance", metric)))
    expect_false(result$visible)
    expect_identical(result$value, v)
  }
})
