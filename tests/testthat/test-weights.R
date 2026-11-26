test_that("both stage weights match known cell probabilities", {
  cells <- expand.grid(L0 = 0:1, A0 = 0:1, L1 = 0:1)
  # Baseline treatment probabilities are 1/4 and 3/4. The second-stage
  # odds are 1/4, 1, 1, and 4 across the A0 by L1 cells, hence additive logits.
  cell_n <- ifelse(cells$A0 == cells$L0, 30, 10)
  e1 <- c(0.2, 0.5, 0.8)[1 + cells$A0 + cells$L1]
  d <- cells[rep(seq_len(nrow(cells)), cell_n), ]
  d$A1 <- unlist(Map(function(n, p) rep(0:1, c(n - n * p, n * p)), cell_n, e1))
  d$id <- seq_len(nrow(d))
  d$B <- 0
  d$Y <- 0
  q0 <- ifelse(d$A0 == d$L0, 3/4, 1/4)
  e1 <- c(0.2, 0.5, 0.8)[1 + d$A0 + d$L1]
  q1 <- ifelse(d$A1 == 1, e1, 1 - e1)
  fit <- longwr_weights(d)
  expect_identical(fit$status, "ok")
  expect_equal(fit$q0, q0, tolerance = 1e-10)
  expect_equal(fit$q1, q1, tolerance = 1e-10)
  expect_equal(fit$r0, 1/q0, tolerance = 1e-10)
  expect_equal(fit$r1, 1/q1, tolerance = 1e-10)
  expect_equal(fit$w, 1/(q0*q1), tolerance = 1e-10)
  expect_equal(longwr_estimate(d, fit)$status, "all_ties")
})

test_that("WeightIt agrees subject by subject in all four scenarios", {
  skip_if_not_installed("WeightIt")
  for (s in c("randomized", "null", "feedback", "poor_overlap")) {
    d <- longwr_simulate(1000, s, 615)
    formulas <- list(A0 ~ L0, A1 ~ A0 + L0 + L1)
    fit <- longwr_weights(d)
    ref <- WeightIt::weightitMSM(formulas, data = d, method = "glm", stabilize = FALSE)
    expect_true(all(is.finite(fit$w)))
    expect_lt(max(abs(fit$w / unname(ref$weights) - 1)), 1e-8)
    for (i in seq_along(formulas)) {
      stage <- WeightIt::weightit(formulas[[i]], data = d, method = "glm", estimand = "ATE")
      expect_lt(max(abs(fit[[paste0("r", i - 1)]] / unname(stage$weights) - 1)), 1e-8)
    }
  }
})

test_that("full-cohort fitting respects decision order and excludes terminal outcomes", {
  d <- longwr_simulate(400, seed = 42)
  fit <- longwr_weights(d)
  expect_true(all(fit$history_counts > 0))
  expect_equal(vapply(fit$models, function(x) x$n, integer(1)), c(A0 = 400L, A1 = 400L))
  expect_equal(all.vars(fit$models$A0$formula), c("A0", "baseline1"))
  expect_equal(all.vars(fit$models$A1$formula), c("A1", "A0", "baseline1", "updated1"))
  d$B <- 1 - d$B
  d$Y <- -d$Y
  expect_identical(longwr_weights(d)$w, fit$w)
  d$L1 <- rev(d$L1)
  after <- longwr_weights(d)
  expect_identical(after$q0, fit$q0)
  expect_false(isTRUE(all.equal(after$q1, fit$q1)))
  d$Y[d$A0 != d$A1] <- NA
  expect_error(longwr_weights(d), "Column 'Y'")
})

test_that("estimation uses the keyed weights after remapping and permuting rows", {
  d <- longwr_simulate(400, seed = 42)
  # Deliberately include multiple covariates and names requiring quoting.
  d$age2 <- d$L0^2
  names(d)[1:7] <- c("patient", "start dose", "next dose", "age at entry",
                     "recheck", "event", "final score")
  mappings <- list(id = "patient", treatment = c("start dose", "next dose"),
                   baseline = c("age at entry", "age2"), updated = "recheck",
                   outcomes = c("event", "final score"))
  fit <- do.call(longwr_weights, c(list(data = d), mappings))
  estimate <- function(data, weights) do.call(longwr_estimate, c(list(data, weights), mappings))
  expected <- estimate(d, fit$w)
  expect_identical(fit$id, d$patient)
  expect_equal(expected, estimate(d[nrow(d):1, ], fit))
  expect_equal(expected$n_pairs, as.double(fit$history_counts["11"] * fit$history_counts["00"]))
  expect_equal(sum(unlist(expected[c("n_11", "n_00")])), sum(fit$history_counts[c("11", "00")]))
})

test_that("invalid schema, unobserved arms and singular model matrices are explicit", {
  d <- longwr_simulate(400, seed = 42)
  dup <- d
  dup$id[1] <- dup$id[2]
  expect_error(longwr_weights(dup), "unique")
  bad <- d
  bad$A1[1] <- 2
  expect_error(longwr_weights(bad), "binary")
  expect_error(longwr_weights(d, updated = "L0"), "distinct")
  expect_error(longwr_weights(d, baseline = "B"), "distinct")
  empty <- longwr_weights(d[d$A0 == 0, ])
  expect_identical(empty$status, "empty_decision_arm")
  expect_true(all(is.na(empty$w)))
  expect_equal(empty$missing_histories, c("10", "11"))
  empty1 <- longwr_weights(transform(d, A1 = 1))
  expect_identical(empty1$models$A0$status, "ok")
  expect_identical(empty1$models$A1$status, "empty_decision_arm")
  singular <- longwr_weights(transform(d, L1 = 2 * L0))
  expect_identical(singular$status, "rank_deficient")
  expect_true(singular$models$A1$rank_deficient)
  expect_true(all(is.na(singular$w)))
  expect_identical(longwr_estimate(d, singular)$status, "invalid_weights")
})

test_that("separation signals and small observed probabilities are exposed", {
  d <- longwr_simulate(1000, "poor_overlap", 615)
  w <- longwr_weights(d)
  expect_gt(w$models$A1$small_observed, 0)
  expect_identical(w$status, "warning")
  expect_true(all(is.finite(w$w)))
  expect_true(any(grepl("realized probabilities below", w$warnings)))
  separated <- longwr_weights(transform(d, A0 = as.integer(L0 > 0)))
  expect_true(length(separated$models$A0$warnings) > 0 ||
                separated$models$A0$near_boundary > 0)
  expect_false(separated$status == "ok")
})

test_that("a nonconverged stage and cumulative overflow do not produce usable weights", {
  d <- longwr_simulate(100, seed = 42)
  local_mocked_bindings(glm = function(formula, data, ...) {
    response <- data[[as.character(formula[[2L]])]]
    stage0 <- identical(formula[[2L]], quote(A0))
    list(linear.predictors = (1 - 2 * response) * 400,
         coefficients = 0, rank = 1L, converged = !stage0, boundary = FALSE)
  }, .package = "stats")
  fit <- longwr_weights(d)
  expect_identical(fit$status, "nonconverged")
  expect_true(all(is.na(fit$w)))
  local_mocked_bindings(glm = function(formula, data, ...) {
    response <- data[[as.character(formula[[2L]])]]
    list(linear.predictors = (1 - 2 * response) * 400,
         coefficients = 0, rank = 1L, converged = TRUE, boundary = FALSE)
  }, .package = "stats")
  fit <- longwr_weights(d)
  expect_identical(fit$status, "nonfinite_weights")
  expect_true(all(is.finite(fit$r0) & is.finite(fit$r1)))
  expect_true(all(fit$w == Inf))
  expect_identical(longwr_estimate(d, fit)$status, "invalid_weights")
})

test_that("fit errors are captured per stage and remain visible downstream", {
  local_mocked_bindings(glm = function(...) stop("test fitting failure"), .package = "stats")
  d <- longwr_simulate(100, seed = 42)
  fit <- longwr_weights(d)
  expect_identical(fit$status, "fit_error")
  expect_match(fit$models$A1$reason, "test fitting failure")
  expect_identical(fit$id, d$id)
  expect_true(all(is.na(fit$w)))
  expect_identical(longwr_estimate(d, fit)$status, "invalid_weights")
})
