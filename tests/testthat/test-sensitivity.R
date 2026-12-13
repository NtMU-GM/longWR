# Return keyed synthetic weights in a different order from the cohort.
sensitivity_test_weights <- function(weight, id) {
  structure(list(id = rev(id), w = unname(weight[rev(id)]),
                 status = "ok", reason = NA_character_, warnings = character()),
            class = "longwr_weights")
}

test_that("deletions start from the original cohort and fixed pairs match hand arithmetic", {
  d <- subjects()
  w <- setNames(c(2, 1, 3, 4, 100, 100), d$id)
  cohorts <- list()
  local_mocked_bindings(longwr_weights = function(data, ...) {
    cohorts[[length(cohorts) + 1L]] <<- data$id
    sensitivity_test_weights(w, data$id)
  }, .package = "longWR")

  scan <- longwr_sensitivity(d)
  cases <- scan$cases
  expect_identical(cohorts, c(list(d$id), lapply(seq_len(nrow(d)), function(i) d$id[-i])))
  expect_identical(cases$id, d$id)
  expect_equal(cases$weight, unname(w))
  expect_identical(cases$history, c("11", "11", "00", "00", "10", "01"))
  expect_equal(cases$n_pairs, c(2, 2, 2, 2, 0, 0))
  expect_equal(scan$original$wr, 4)
  expect_identical(scan$original$history_counts, c("00" = 2L, "01" = 1L, "10" = 1L, "11" = 2L))
  # Win masses are 8 and 4, loss mass is 3, and tie mass is 6.
  # Deleting a leaves win 4 and loss 3. Deleting b or c leaves no losses.
  # Deleting d leaves only the tie and loss.
  expect_equal(cases$wr_fixed, c(4 / 3, Inf, Inf, 0, 4, 4))
  expect_equal(cases$wr_refit, cases$wr_fixed)
  expect_identical(cases$fixed_status, c("ok", "zero_loss", "zero_loss", "zero_win", "ok", "ok"))
  expect_identical(cases$refit_status, cases$fixed_status)
  expect_equal(cases$delta_refit, c(log(1 / 3), NA, NA, NA, 0, 0))
  expect_equal(cases$delta_weight, c(0, NA, NA, NA, 0, 0))
  expect_equal(cases$rank, c(1, NA, NA, NA, 2, 2))
  expect_identical(cases$crosses_one, c(FALSE, NA, NA, NA, FALSE, FALSE))
  expect_identical(cases$wr_fixed[5:6], rep(scan$original$wr, 2))

  selected <- longwr_sensitivity(d, ids = c("f", "e"))$cases
  expect_equal(selected$rank, c(1, 1))
  selected$rank <- NULL
  cases$rank <- NULL
  expect_equal(selected, cases[c(6, 5), , drop = FALSE], ignore_attr = TRUE)
})

test_that("selected and full scans agree after aligning by ID and custom columns", {
  d <- longwr_simulate(60, seed = 615)
  names(d)[1:7] <- c("Record ID", "First dose", "Second dose", "Baseline score",
                     "Updated score", "Event", "Terminal score")
  d[["Record ID"]] <- factor(paste0("s", seq_len(nrow(d))))
  analyze <- function(data, ids = NULL) {
    longwr_sensitivity(data, ids, id = "Record ID", treatment = c("First dose", "Second dose"),
                       baseline = "Baseline score", updated = "Updated score",
                       outcomes = c("Event", "Terminal score"))
  }
  ids <- d[["Record ID"]][c(25, 15, 3)]
  all <- analyze(d)
  subset <- analyze(d[nrow(d):1, ], ids)
  expect_identical(subset$cases$id, ids)
  expect_equal(subset$original, all$original, tolerance = 1e-10)
  fields <- setdiff(names(all$cases), "rank")
  expected <- all$cases[match(ids, all$cases$id), fields]
  rownames(expected) <- NULL
  expect_equal(subset$cases[fields], expected, tolerance = 1e-10)
  expect_equal(subset$cases$rank, rank(-abs(subset$cases$delta_refit), ties.method = "min",
                                      na.last = "keep"))
})

test_that("requested IDs are validated without losing numeric precision", {
  d <- longwr_simulate(60, seed = 615)
  d$id[2] <- 1 + .Machine$double.eps
  ids <- d$id[c(2, 1)]
  result <- longwr_sensitivity(d, ids)
  expect_identical(result$cases$id, ids)
  expect_error(longwr_sensitivity(d, c("1", "3")), "lossless")
  expect_error(longwr_sensitivity(d, 200), "occur in data")
  expect_error(longwr_sensitivity(d, c(3, 3)), "unique")
  expect_error(longwr_sensitivity(d, c(3, NA_real_)), "nonmissing")
  expect_error(longwr_sensitivity(d, matrix(3)), "IDs")
  expect_equal(nrow(longwr_sensitivity(d, numeric(0))$cases), 0L)
})

test_that("deletion of a last regime member and singular refits retain their rows", {
  d <- longwr_simulate(80, seed = 615)
  control <- which(d$A0 == 0 & d$A1 == 0)
  one_control <- d[-control[-1L], ]
  empty <- longwr_sensitivity(one_control, d$id[control[1L]])$cases
  expect_equal(nrow(empty), 1L)
  expect_identical(empty$fixed_status, "empty_regime")
  expect_match(empty$fixed_reason, "11 and 00")
  expect_true(is.na(empty$wr_fixed) && is.na(empty$wr_refit))

  d$special <- as.integer(d$id == 10)
  singular <- longwr_sensitivity(d, 10, baseline = c("L0", "special"))$cases
  expect_identical(singular$fit_status, "rank_deficient")
  expect_match(singular$fit_reason, "A0")
  expect_identical(singular$refit_status, "invalid_weights")
  expect_match(singular$refit_reason, "finite")
  expect_identical(singular$fixed_status, "ok")
  expect_true(is.finite(singular$wr_fixed))
  expect_true(all(is.na(singular[c("wr_refit", "delta_refit", "delta_weight", "rank", "crosses_one")])))

  d$L1 <- d$L0
  failed <- longwr_sensitivity(d, c(10, 15))
  expect_identical(failed$original$fit_status, "rank_deficient")
  expect_match(failed$original$fit_reason, "A1")
  expect_identical(failed$original$status, "invalid_weights")
  expect_equal(nrow(failed$cases), 2L)
  expect_true(all(is.na(failed$cases$delta_fixed)))
})

test_that("a fitting error in one deletion cannot discard other results", {
  d <- subjects()
  w <- setNames(rep(1, nrow(d)), d$id)
  local_mocked_bindings(longwr_weights = function(data, ...) {
    if (!"a" %in% data$id) stop("test fit error")
    sensitivity_test_weights(w, data$id)
  }, .package = "longWR")

  cases <- longwr_sensitivity(d, c("a", "e"))$cases
  expect_equal(cases$wr_fixed, c(1, 2))
  expect_equal(cases$wr_refit, c(NA, 2))
  expect_identical(cases$fit_status, c("fit_error", "ok"))
  expect_identical(cases$fit_reason, c("test fit error", NA_character_))
})

test_that("all ties and finite numerical-range results have no log comparisons", {
  d <- subjects()[c(1, 2, 2, 3, 5), ]
  d$id <- letters[1:5]
  d$B <- 0
  d$Y <- c(0, 1, -1, 0, 0)
  w <- setNames(c(1e300, 2e-300, 1e-300, 1, 1), d$id)
  local_mocked_bindings(longwr_weights = function(data, ...) {
    sensitivity_test_weights(w, data$id)
  }, .package = "longWR")

  range <- longwr_sensitivity(d, "e")
  expect_identical(range$original$status, "numeric_range")
  expect_equal(range$cases$wr_fixed, 2)
  expect_equal(range$cases$wr_refit, 2)
  expect_identical(range$cases$refit_status, "numeric_range")
  expect_true(all(is.na(range$cases[c("delta_fixed", "delta_refit", "delta_weight", "rank",
                                    "crosses_one")])))
  d$Y <- 0
  ties <- longwr_sensitivity(d, "e")
  expect_identical(ties$original$status, "all_ties")
  expect_identical(ties$cases$fixed_status, "all_ties")
  expect_identical(ties$cases$refit_status, "all_ties")
  expect_match(ties$cases$fixed_reason, "tied")
  expect_true(is.na(ties$cases$wr_refit))
})

test_that("crossing one is diagnosed only for strict crossings", {
  null <- longwr_simulate(500, "null", 707)
  crossing <- longwr_sensitivity(null, 495)$cases
  expect_gt(crossing$wr_original, 1)
  expect_lt(crossing$wr_refit, 1)
  expect_true(crossing$crosses_one)

  d <- subjects()
  w <- setNames(rep(1, nrow(d)), d$id)
  local_mocked_bindings(longwr_weights = function(data, ...) {
    sensitivity_test_weights(w, data$id)
  }, .package = "longWR")
  equal <- longwr_sensitivity(d, "a")$cases
  expect_identical(equal$wr_refit, 1)
  expect_false(equal$crosses_one)
})

test_that("poor-overlap reference deletions agree with the checkpoint", {
  d <- longwr_simulate(1000, "poor_overlap", 615)
  out <- longwr_sensitivity(d, c(10, 372, 552))
  cases <- out$cases
  expect_equal(round(out$original$wr, 6), 1.632667, tolerance = 1e-10)
  expect_identical(cases$history, c("00", "00", "10"))
  expect_equal(round(cases$wr_fixed, 6), c(1.415843, 1.533752, 1.632667), tolerance = 1e-10)
  expect_equal(round(cases$wr_refit, 6), c(1.447949, 1.577854, 1.666280), tolerance = 1e-10)
  expect_equal(cases$n_pairs[3], 0)
  expect_identical(cases$wr_fixed[3], out$original$wr)
  expect_gt(cases$delta_refit[3], 0)
  expect_equal(cases$delta_weight, log(cases$wr_refit) - log(cases$wr_fixed))
  expect_true(length(out$original$fit_warnings) > 0)
  expect_identical(cases$fit_status[1], "warning")
  expect_identical(cases$refit_status[1], "ok")
})

test_that("a refit matches independent full-cohort GLMs and explicit pair enumeration", {
  d <- longwr_simulate(100, seed = 615)
  id <- d$id[which(d$A0 != d$A1)[1L]]
  reduced <- d[d$id != id, ]
  fit0 <- stats::glm(A0 ~ L0, data = reduced, family = stats::binomial())
  fit1 <- stats::glm(A1 ~ A0 + L0 + L1, data = reduced, family = stats::binomial())
  e0 <- stats::fitted(fit0)
  e1 <- stats::fitted(fit1)
  w <- 1 / (ifelse(reduced$A0 == 1, e0, 1 - e0) * ifelse(reduced$A1 == 1, e1, 1 - e1))
  treated <- reduced$A0 == 1 & reduced$A1 == 1
  control <- reduced$A0 == 0 & reduced$A1 == 0
  preference <- outer(reduced$B[control], reduced$B[treated], "-")
  equal <- preference == 0
  scores <- outer(reduced$Y[control], reduced$Y[treated], function(x, y) y - x)
  preference[equal] <- scores[equal]
  pairs <- outer(w[control], w[treated])
  expected <- sum(pairs[preference > 0]) / sum(pairs[preference < 0])
  cases <- longwr_sensitivity(d, id)$cases
  expect_equal(cases$wr_refit, expected, tolerance = 1e-10)
  expect_equal(stats::nobs(fit0), nrow(d) - 1L)
  expect_equal(stats::nobs(fit1), nrow(d) - 1L)
  expect_identical(cases$wr_fixed, cases$wr_original)
})

test_that("deleting a switcher can remove an invalid original weight", {
  d <- subjects()
  w <- setNames(c(2, 1, 3, 4, Inf, 1), d$id)
  local_mocked_bindings(longwr_weights = function(data, ...) {
    fit <- sensitivity_test_weights(w, data$id)
    if ("e" %in% data$id) {
      fit$status <- "nonfinite_weights"
      fit$reason <- "An original weight is infinite."
    }
    fit
  }, .package = "longWR")
  result <- longwr_sensitivity(d, "e")
  expect_identical(result$original$fit_status, "nonfinite_weights")
  expect_match(result$original$fit_reason, "infinite")
  expect_identical(result$original$status, "invalid_weights")
  expect_equal(c(result$cases$wr_fixed, result$cases$wr_refit), c(4, 4))
  expect_true(is.na(result$cases$delta_fixed) && is.na(result$cases$delta_refit))
  expect_equal(result$cases$delta_weight, 0)
})
