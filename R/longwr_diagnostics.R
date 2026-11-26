# Keep finite descriptive summaries even when some values are invalid.
diagnostic_quantiles <- function(x, prefix = "") {
  probs <- c(0, 0.05, 0.25, 0.5, 0.75, 0.95, 1)
  values <- if (length(x)) stats::quantile(x, probs, names = FALSE) else rep(NA_real_, 7L)
  as.list(stats::setNames(values, paste0(prefix, c("min", "p05", "p25", "median",
                                                  "p75", "p95", "max"))))
}

# Scaling by the largest weight avoids overflow in sums and squares.
# The largest scaled value is one, so positive total mass is representable.
diagnostic_weight_group <- function(w) {
  valid <- is.finite(w) & w >= 0
  n_positive <- sum(w[valid] > 0)
  status <- if (!length(w)) "empty_group"
  else if (!all(valid)) "invalid_weights"
  else if (!n_positive) "zero_weight"
  else "ok"
  scaled <- if (status == "ok") w / max(w) else numeric()
  list(status = status, valid = valid, n_positive = n_positive, scaled = scaled)
}

# An invalid or zero-mass group has no ESS, even if its finite subset
# has a well-defined weight distribution.
diagnostic_ess <- function(group) {
  if (group$status != "ok") return(NA_real_)
  x <- group$scaled
  min(group$n_positive, sum(x)^2 / sum(x^2))
}

diagnostic_weight_summary <- function(w, measure, stage, history, threshold) {
  group <- diagnostic_weight_group(w)
  usable <- w[group$valid]
  n_above <- sum(usable > threshold)
  data.frame(stage = stage, weighting = measure, history = history, n = length(w),
             n_valid = length(usable), n_invalid = sum(!group$valid),
             n_positive = group$n_positive, diagnostic_quantiles(usable),
             n_above = n_above,
             fraction_above = if (length(usable)) n_above / length(usable) else NA_real_,
             ess = diagnostic_ess(group), status = group$status)
}

diagnostic_overlap <- function(q, e, stage, stratum, treatment, threshold) {
  valid <- is.finite(q) & q >= 0 & q <= 1 & is.finite(e) & e >= 0 & e <= 1
  n_low <- sum(q[valid] < threshold)
  status <- if (!length(q)) "empty_group"
  else if (!all(valid)) "invalid_probabilities"
  else "ok"
  data.frame(stage = stage, stratum = stratum, treatment = treatment, n = length(q),
             n_valid = sum(valid), n_invalid = sum(!valid), n_low = n_low,
             fraction_low = if (any(valid)) n_low / sum(valid) else NA_real_,
             diagnostic_quantiles(q[valid], "q_"), diagnostic_quantiles(e[valid], "e_"),
             status = status)
}

# x is already on a common bounded scale for this comparison. Rescale its
# within-group spread again so the variance calculation avoids squaring tiny values.
diagnostic_sd <- function(x) {
  if (length(x) < 2L) return(NA_real_)
  spread <- max(x) - min(x)
  if (spread == 0) return(0)
  spread * stats::sd((x - x[1L]) / spread)
}

diagnostic_group_mean <- function(x, weights) {
  if (weights$status != "ok") return(NA_real_)
  if (all(x == x[1L])) return(x[1L])
  sum(x * weights$scaled) / sum(weights$scaled)
}

# Use one pooled, unweighted denominator for every weighting convention in
# a comparison. Arm means are separately normalized within arm and method.
diagnostic_balance <- function(d, groups, fields, labels, sets, schemes, stage, stratum,
                               target = FALSE) {
  n <- lengths(groups)
  weights <- lapply(schemes, function(w) {
    lapply(groups, function(rows) diagnostic_weight_group(w[rows]))
  })
  tables <- lapply(fields, function(field) {
    x <- d[[field]]
    x0 <- x[groups[[1L]]]
    x1 <- x[groups[[2L]]]
    # Take simple means and SDs on a bounded scale and report means back in
    # the original units. SMD is invariant to this common rescaling.
    values <- if (target) x else c(x0, x1)
    scale <- max(abs(values), 0)
    if (scale == 0) scale <- 1
    x0 <- x0 / scale
    x1 <- x1 / scale
    target_mean <- if (target && length(x)) mean(x / scale) else NA_real_
    sds <- c(diagnostic_sd(x0), diagnostic_sd(x1))
    pooled <- if (anyNA(sds)) NA_real_ else if (max(sds) == 0) 0
    else max(sds) * sqrt(mean((sds / max(sds))^2))
    rows <- lapply(names(weights), function(scheme) {
      arm <- weights[[scheme]]
      m0 <- diagnostic_group_mean(x0, arm[[1L]])
      m1 <- diagnostic_group_mean(x1, arm[[2L]])
      delta <- m1 - m0
      smd <- NA_real_
      status <- if (any(n == 0L)) "empty_group"
      else if (anyNA(delta)) {
        if (any(vapply(arm, function(g) g$status == "invalid_weights", logical(1))))
          "invalid_weights"
        else "zero_weight"
      } else if (is.na(pooled)) "insufficient_variance"
      else if (pooled == 0) {
        if (delta == 0) smd <- 0
        "zero_variance"
      } else {
        smd <- delta / pooled
        if (is.finite(smd)) "ok" else "numeric_range"
      }
      data.frame(stage = stage, stratum = stratum, covariate = labels[[field]],
                 covariate_set = sets[[field]], weighting = scheme,
                 n_0 = n[[1L]], n_1 = n[[2L]],
                 n_positive_0 = arm[[1L]]$n_positive, n_positive_1 = arm[[2L]]$n_positive,
                 mean_0 = scale * m0, mean_1 = scale * m1,
                 mean_diff = scale * delta, abs_mean_diff = scale * abs(delta),
                 pooled_sd = scale * pooled, smd = smd, n_target = if (target) nrow(d) else NA_integer_,
                 target_mean = scale * target_mean, diff_0_target = scale * (m0 - target_mean),
                 diff_1_target = scale * (m1 - target_mean), status = status)
    })
    do.call(rbind, rows)
  })
  do.call(rbind, tables)
}

diagnostic_flags <- function(history, overlap, weights, fit, small_group) {
  # Each flag identifies the rows that triggered it, including model messages
  # for fits that converged with numerical warnings.
  flag <- function(scope, stage, stratum, group, issue, count, message = NA_character_) {
    n <- length(group)
    data.frame(scope = rep_len(scope, n), stage = rep_len(stage, n),
               stratum = rep_len(stratum, n), group = as.character(group),
               flag = rep_len(issue, n), n = as.integer(count), message = rep_len(message, n))
  }
  small <- history$n > 0 & history$n < small_group
  empty <- history$n == 0
  ov_flag <- function(rows, issue, count) {
    flag("overlap", overlap$stage[rows], overlap$stratum[rows], overlap$treatment[rows],
         issue, count[rows])
  }
  wt_flag <- function(rows, issue, count) {
    flag("weights", weights$stage[rows], weights$history[rows], weights$weighting[rows],
         issue, count[rows])
  }
  model_flags <- lapply(names(fit$models), function(stage) {
    model <- fit$models[[stage]]
    info <- list()
    if (!is.null(model$status) && model$status != "ok") {
      info[[1L]] <- flag("model", stage, "all", stage, model$status, NA_integer_, model$reason)
    }
    if (isTRUE(model$boundary) || isTRUE(model$near_boundary > 0)) {
      info[[length(info) + 1L]] <- flag("model", stage, "all", stage, "boundary_fit",
                                        model$near_boundary)
    }
    do.call(rbind, info)
  })
  do.call(rbind, c(list(
    flag("history", "final", "all", history$history[small], "small_group", history$n[small]),
    flag("history", "final", "all", history$history[empty], "empty_group", history$n[empty]),
    ov_flag(overlap$n > 0 & overlap$n < small_group, "small_group", overlap$n),
    ov_flag(overlap$n == 0, "empty_group", overlap$n),
    ov_flag(overlap$n_low > 0, "low_probability", overlap$n_low),
    ov_flag(overlap$n_invalid > 0, "invalid_probabilities", overlap$n_invalid),
    wt_flag(weights$n_above > 0, "extreme_weights", weights$n_above),
    wt_flag(weights$n_invalid > 0, "invalid_weights", weights$n_invalid),
    wt_flag(weights$status == "zero_weight", "zero_weight", weights$n_positive),
    flag("model", "fit", "all", rep("cohort", length(fit$warnings)), "fit_warning",
         rep(NA_integer_, length(fit$warnings)), fit$warnings)
  ), model_flags))
}

#' Diagnose longitudinal propensity scores, weights and covariate balance
#'
#' Summarize the entire cohort and the observed 00, 01, 10 and 11 histories.
#' At decision 0, compare A0 groups on baseline covariates under unit and r0
#' weights. At decision 1, compare A1 groups separately within each A0 stratum
#' on baseline and updated covariates under unit, r0 and cumulative weights.
#' The final 11 versus 00 comparison assesses baseline covariates under unit
#' and cumulative weights and shows how each arm compares to the entire
#' baseline sample. All results are descriptive.
#'
#' @inheritParams longwr_weights
#' @param weights A [longwr_weights()] result for this cohort, matched by
#'   its complete ID roster. Earlier objects with only realized probabilities
#'   reconstruct fitted scores as q for treatment 1 and 1 - q for treatment 0.
#' @param weight_threshold Positive finite cutoff for counting weights strictly
#'   above it. The default is 10.
#' @param probability_threshold Cutoff strictly between 0 and 1 for counting
#'   realized treatment probabilities strictly below it. The default is 0.01.
#' @param small_group Positive whole number. Flag observed groups with
#'   fewer subjects than this cutoff. The default is 10.
#' @details The signed SMD is the group 1 mean minus the group 0 mean,
#'   divided by the square root of the mean of their two unweighted sample
#'   variances. The denominator is fixed across weighting methods in that
#'   comparison. Zero pooled variance yields SMD zero for equal means and
#'   NA for unequal means. Both cases retain the raw absolute difference.
#'   With a singleton arm the pooled sample SD is undefined.
#'   ESS uses the squared sum divided by the sum of squared weights.
#'   Numerical scaling leaves the diagnostic weights and probabilities
#'   unchanged. No cutoff establishes positivity or causal identification.
#' @return A list of class `longwr_diagnostics` containing:
#'   - `history_counts`: history label, observed count `n`, cohort fraction,
#'     and `target` indicating 00 or 11. `selected_fraction` is their
#'     combined fraction of the cohort, or NA in an empty cohort.
#'   - `overlap`: decision `stage`, preceding-history `stratum` (or
#'     `"all"`), actual binary `treatment`, counts `n`, `n_valid`,
#'     `n_invalid`, `n_low`, `fraction_low`, and status. Columns prefixed
#'     `q_` summarize realized probabilities and `e_` summarize fitted
#'     probabilities of treatment 1. Both report the range, 5th, 25th, 50th,
#'     75th, and 95th percentiles of valid values. `score_source` is
#'     `"fitted"` or `"reconstructed"` for the object as a whole.
#'   - `weight_summary`: `stage`, `weighting` (r0, r1 or cumulative w),
#'     `history` (or `"all"`), counts `n`, `n_valid`, `n_invalid`,
#'     `n_positive`, the same quantiles on the original weight scale,
#'     `n_above`, `fraction_above`, `ess` and status. Fractions in the
#'     overlap and weight tables use valid values as their denominators.
#'     Invalid groups retain finite-subset distributions and return NA ESS.
#'   - `balance`: `stage`, `stratum`, input `covariate` name,
#'     `covariate_set`, and `weighting` (unit, r0 or cumulative w).
#'     `n_0`, `n_1`, `n_positive_0`, and `n_positive_1` count
#'     subjects and subjects with positive usable individual weights.
#'     `mean_0` and `mean_1` correspond to treatment 0 and 1 at each
#'     decision, or 00 and 11 at the final comparison. `mean_diff`,
#'     `abs_mean_diff`, `pooled_sd`, and `smd` give the signed
#'     difference, absolute difference, fixed denominator and signed SMD.
#'     `n_target`, `target_mean`, `diff_0_target`, and `diff_1_target`
#'     report the full-cohort reference size and mean and each arm's signed
#'     difference from it on final rows. These fields are NA for other rows.
#'   - `flags`: `scope`, `stage`, `stratum`, `group`, `flag`,
#'     affected count `n`, and `message` when available.
#'     `fit` preserves the weight object's `status`, `reason`,
#'     `warnings`, and `models`. `thresholds` stores all three cutoffs.
#'
#'   Table statuses include `ok`, `empty_group`, `invalid_probabilities`,
#'   `invalid_weights`, `zero_weight`, `insufficient_variance`,
#'   `zero_variance`, and `numeric_range` (SMD outside the double range).
#'   Malformed mappings or weight objects raise errors. A failed stage leaves
#'   available unweighted and other-stage results in place.
#' @examples
#' d <- longwr_simulate(100, seed = 42)
#' dg <- longwr_diagnostics(d, longwr_weights(d))
#' dg$history_counts
#' dg$weight_summary[dg$weight_summary$weighting == "w", ]
#' @md
#' @export
longwr_diagnostics <- function(data, weights, id = "id", treatment = c("A0", "A1"),
                               baseline = "L0", updated = "L1", outcomes = c("B", "Y"),
                               weight_threshold = 10, probability_threshold = 0.01,
                               small_group = 10L) {
  scalar <- function(x) plain_number(x) && length(x) == 1L && is.finite(x)
  if (!scalar(weight_threshold) || weight_threshold <= 0)
    stop("weight_threshold must be a positive finite number.")
  if (!scalar(probability_threshold) || probability_threshold <= 0 || probability_threshold >= 1)
    stop("probability_threshold must be strictly between zero and one.")
  if (!scalar(small_group) || small_group < 1 || small_group != floor(small_group))
    stop("small_group must be a positive whole number.")
  d <- validate_schema(data, id, treatment, baseline, updated, outcomes)
  if (!inherits(weights, "longwr_weights")) stop("weights must be a longwr_weights object.")
  fields <- c("q0", "q1", "r0", "r1", "w")
  fitted <- any(c("e0", "e1") %in% names(weights))
  if (fitted) fields <- c(fields, "e0", "e1")
  index <- weight_object_index(weights, d$id, fields)
  values <- lapply(weights[fields], function(x) {
    if (!plain_number(x) || length(x) != nrow(d))
      stop("Each probability and weight vector must have one numeric value per input ID.")
    unname(x[index])
  })
  if (!fitted) {
    values$e0 <- ifelse(d$A0 == 1, values$q0, 1 - values$q0)
    values$e1 <- ifelse(d$A1 == 1, values$q1, 1 - values$q1)
  }

  code <- history_code(d)
  counts <- count_histories(code)
  history <- data.frame(history = names(counts), n = unname(counts),
                        fraction = if (nrow(d)) unname(counts) / nrow(d) else NA_real_,
                        target = names(counts) %in% c("00", "11"))
  # Explicit factor levels keep empty cells in every downstream comparison.
  histories <- split(seq_len(nrow(d)), factor(code, levels = 1:4, labels = names(counts)))
  arms0 <- split(seq_len(nrow(d)), factor(d$A0, levels = 0:1))
  arms1 <- split(seq_len(nrow(d)), factor(d$A1, levels = 0:1))
  comparison_groups <- list(arms0, arms1, histories[c("00", "01")], histories[c("10", "11")])
  stages <- c("t0", "t1", "t1", "t1")
  strata <- c("all", "all", "A0=0", "A0=1")
  overlap <- do.call(rbind, lapply(seq_along(comparison_groups), function(i) {
    q <- if (i == 1L) values$q0 else values$q1
    e <- if (i == 1L) values$e0 else values$e1
    do.call(rbind, lapply(0:1, function(a) {
      rows <- comparison_groups[[i]][[a + 1L]]
      diagnostic_overlap(q[rows], e[rows], stages[i], strata[i], a, probability_threshold)
    }))
  }))
  groups <- c(list(all = seq_len(nrow(d))), histories)
  measures <- c(r0 = "t0", r1 = "t1", w = "final")
  weight_summary <- do.call(rbind, lapply(names(measures), function(measure) {
    do.call(rbind, lapply(names(groups), function(group) {
      diagnostic_weight_summary(values[[measure]][groups[[group]]], measure, measures[[measure]],
                                group, weight_threshold)
    }))
  }))

  base <- paste0("baseline", seq_along(baseline))
  update <- paste0("updated", seq_along(updated))
  covariates <- c(base, update)
  labels <- stats::setNames(c(baseline, updated), covariates)
  sets <- stats::setNames(rep(c("baseline", "updated"), c(length(base), length(update))), covariates)
  unit <- rep(1, nrow(d))
  balance <- rbind(
    diagnostic_balance(d, arms0, base, labels, sets, list(unit = unit, r0 = values$r0),
                       "t0", "all"),
    diagnostic_balance(d, comparison_groups[[3L]], covariates, labels, sets,
                       list(unit = unit, r0 = values$r0, w = values$w), "t1", "A0=0"),
    diagnostic_balance(d, comparison_groups[[4L]], covariates, labels, sets,
                       list(unit = unit, r0 = values$r0, w = values$w), "t1", "A0=1"),
    diagnostic_balance(d, histories[c("00", "11")], base, labels, sets,
                       list(unit = unit, w = values$w), "final", "11 vs 00", target = TRUE)
  )
  fit_fields <- c("status", "reason", "warnings", "models")
  fit <- stats::setNames(lapply(fit_fields, function(field) weights[[field]]), fit_fields)
  structure(list(history_counts = history,
                 selected_fraction = sum(history$fraction[history$target]),
                 overlap = overlap, score_source = if (fitted) "fitted" else "reconstructed",
                 weight_summary = weight_summary, balance = balance,
                 flags = diagnostic_flags(history, overlap, weight_summary, fit, small_group),
                 fit = fit, thresholds = list(weight = weight_threshold,
                                              probability = probability_threshold,
                                              small_group = small_group)),
            class = "longwr_diagnostics")
}
