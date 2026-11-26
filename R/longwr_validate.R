validation_estimators <- function() c("unadjusted", "oracle", "sequential", "omit_L1")

# Reuse the first treatment fit for the omitted-L1 comparison. Only its
# second-stage model changes, and all three fits use the same cohort.
validation_weights <- function(d) {
  oracle <- (1 / d$q0) * (1 / d$q1)
  weights <- list(
    unadjusted = list(w = rep(1, nrow(d)), status = "unit"),
    oracle = list(w = oracle, q0 = d$q0, q1 = d$q1,
                  status = if (all(is.finite(oracle))) "ok" else "nonfinite_weights")
  )
  full <- tryCatch(longwr_weights(d), error = identity)
  weights$sequential <- full
  weights$omit_L1 <- if (inherits(full, "error")) full else tryCatch({
    omitted <- fit_weight_stage(A1 ~ A0 + L0, d, full$probability_threshold)
    omitted_w <- full$r0 * (1 / omitted$q)
    omitted_models <- list(A0 = full$models$A0, A1 = omitted$model)
    meta <- weight_fit_metadata(omitted_models, omitted_w, full$missing_histories,
                                full$probability_threshold)
    c(list(w = omitted_w, q0 = full$q0, q1 = omitted$q), meta)
  }, error = identity)
  weights
}

validation_cohort <- function(d) {
  methods <- validation_estimators()
  rows <- data.frame(estimator = methods, wr = NA_real_, p_win = NA_real_, p_loss = NA_real_,
                     p_tie = NA_real_, status = NA_character_, reason = NA_character_,
                     weight_status = NA_character_, weight_reason = NA_character_,
                     weight_warnings = NA_character_, n_00 = NA_integer_, n_01 = NA_integer_,
                     n_10 = NA_integer_, n_11 = NA_integer_, ess_00 = NA_real_, ess_11 = NA_real_,
                     min_q0 = NA_real_, min_q1 = NA_real_, fraction_q0_below_0_01 = NA_real_,
                     fraction_q1_below_0_01 = NA_real_)
  if (inherits(d, "error")) {
    rows$status <- "simulation_error"
    rows$reason <- conditionMessage(d)
    return(rows)
  }
  code <- history_code(d)
  rows[c("n_00", "n_01", "n_10", "n_11")] <- as.list(unname(count_histories(code)))
  groups <- list(code == 1L, code == 4L)
  weights <- validation_weights(d)
  fields <- c("wr", "p_win", "p_loss", "p_tie", "status", "reason")
  for (method in names(weights)) {
    i <- match(method, methods)
    wt <- weights[[method]]
    if (inherits(wt, "error")) {
      rows$status[i] <- rows$weight_status[i] <- "weight_error"
      rows$reason[i] <- rows$weight_reason[i] <- conditionMessage(wt)
      next
    }
    rows$weight_status[i] <- wt$status
    if (length(wt$reason)) rows$weight_reason[i] <- wt$reason
    if (length(wt$warnings)) rows$weight_warnings[i] <- paste(wt$warnings, collapse = " | ")
    ess <- vapply(groups, function(use) diagnostic_ess(diagnostic_weight_group(wt$w[use])),
                  numeric(1))
    rows[i, c("ess_00", "ess_11")] <- as.list(ess)
    for (stage in 0:1) {
      q <- wt[[paste0("q", stage)]]
      if (length(q) && all(is.finite(q))) {
        rows[i, paste0("min_q", stage)] <- min(q)
        rows[i, paste0("fraction_q", stage, "_below_0_01")] <- mean(q < 0.01)
      }
    }
    fit <- tryCatch(longwr_estimate(d, if (method != "unadjusted") wt$w), error = identity)
    if (inherits(fit, "error")) {
      rows$status[i] <- "estimation_error"
      rows$reason[i] <- conditionMessage(fit)
    } else rows[i, fields] <- fit[fields]
  }
  rows
}

# Only defined point estimates enter finite summaries. Preserve every raw
# status and distinguish structural zero/infinity from numerical failure.
validation_failure <- function(status) !status %in% c("ok", "zero_win", "zero_loss")

validation_valid <- function(wr, status) is.finite(wr) & !validation_failure(status)

validation_summary <- function(rows, target, scenario, n, estimator, truth_id) {
  wr <- rows$wr
  failed <- validation_failure(rows$status)
  finite <- is.finite(wr)
  values <- wr[validation_valid(wr, rows$status)]
  errors <- if (is.finite(target)) values - target else numeric()
  log_values <- values[values > 0]
  log_errors <- if (is.finite(target) && target > 0) log(log_values) - log(target) else numeric()
  avg <- function(x) if (length(x)) mean(x) else NA_real_
  magnitude <- function(x) max(abs(x), .Machine$double.xmin)
  rms <- function(x) {
    if (!length(x)) return(NA_real_)
    s <- magnitude(x)
    s * sqrt(mean((x / s)^2))
  }
  scaled_sd <- function(x, divisor = 1) {
    if (length(x) < 2L) return(NA_real_)
    s <- magnitude(x)
    s * (stats::sd(x / s) / divisor)
  }
  probs <- if (length(values)) stats::quantile(values, c(0.25, 0.5, 0.75), names = FALSE)
  else rep(NA_real_, 3L)
  n_total <- nrow(rows)
  zero <- sum(wr == 0, na.rm = TRUE)
  infinite <- sum(is.infinite(wr))
  ess_00 <- rows$ess_00[is.finite(rows$ess_00)]
  ess_11 <- rows$ess_11[is.finite(rows$ess_11)]
  q0 <- rows$min_q0[is.finite(rows$min_q0)]
  q1 <- rows$min_q1[is.finite(rows$min_q1)]
  data.frame(scenario = scenario, n = n, estimator = estimator, truth_id = truth_id,
             reference_wr = target, n_requested = n_total, n_finite = sum(finite),
             n_valid = length(values), n_excluded_finite = sum(finite & failed),
             n_error = length(errors), n_sd = if (length(values) >= 2L) length(values) else 0L,
             n_bias_mcse = if (length(errors) >= 2L) length(errors) else 0L,
             n_log = length(log_errors), n_failed = sum(failed), n_undefined = sum(is.na(wr)),
             n_zero = zero, n_infinite = infinite, failure_rate = mean(failed),
             zero_rate = zero / n_total, infinite_rate = infinite / n_total,
             mean_wr = avg(values), bias = avg(errors), empirical_sd = scaled_sd(values),
             rmse = rms(errors), log_bias = avg(log_errors), log_rmse = rms(log_errors),
             bias_mcse = scaled_sd(errors, sqrt(length(errors))),
             median = probs[2L], q25 = probs[1L], q75 = probs[3L], iqr = probs[3L] - probs[1L],
             mean_ess_00 = avg(ess_00), n_ess_00 = length(ess_00),
             mean_ess_11 = avg(ess_11), n_ess_11 = length(ess_11),
             mean_min_q0 = avg(q0), n_min_q0 = length(q0),
             mean_min_q1 = avg(q1), n_min_q1 = length(q1))
}

#' Run Monte Carlo validation of longitudinal win-ratio estimates
#'
#' Compare crude, oracle sequential IPTW, fitted sequential IPTW, and fitted
#' IPTW omitting L1 at decision 1 on each simulated cohort. Reference
#' probabilities come from independent interventional pairs. Under the null,
#' exchangeability of the outcomes across regimes and a continuous score
#' give exact probabilities (0.5, 0.5, 0) and WR 1. Null draws are still
#' summarized as an independent Monte Carlo check of that result.
#'
#' @param scenarios NULL for all four scenarios, or a character vector of
#'   distinct names among randomized, null, feedback and poor_overlap.
#' @param n Positive whole cohort size or vector of distinct cohort sizes.
#' @param reps Positive whole number of cohorts per scenario and size.
#' @param truth_pairs Positive whole number of independent interventional
#'   pairs per distinct outcome distribution.
#' @param seed Nonnegative integer seed. Truth groups use distinct
#'   L'Ecuyer-CMRG substreams. Replications start on a separate stream.
#'   The previous `.Random.seed` binding is restored. R's Box-Muller normal
#'   generator caches a draw separately from that binding.
#' @details Intervene on A0 and A1 before drawing the corresponding
#'   outcomes. Each regime has its own baseline and noise draws. Reference
#'   draws are reused across scenarios whose outcome and covariate
#'   coefficients coincide. The log reference WR Monte Carlo standard error
#'   uses the multinomial delta method when both directional probabilities
#'   are positive. The estimated bias Monte Carlo standard error is
#'   empirical SD divided by the square root of the valid replicate count,
#'   conditional on the reference. Diagnostics and simulation results are
#'   specific to the assumed mechanisms.
#' @return A `longwr_validation` object with the following components.
#'   - `truth` contains unique `truth_id` rows, method, pair counts and
#'     reference `p_win`, `p_loss`, `p_tie`, and `wr`. Columns prefixed
#'     by `mc_` describe the empirical draws and `mcse_` columns
#'     give their Monte Carlo standard errors. `null_z` standardizes the
#'     empirical null log WR relative to zero.
#'   - `truth_map` links scenarios to reference rows.
#'   - `replicates` has one row for each requested scenario, size, cohort
#'     index and estimator. It contains WR, directional and tie
#'     probabilities, estimate and weight statuses and messages, history
#'     counts, regime ESS, and fitted or oracle observed-probability minima
#'     and fractions below 0.01 at each stage. Unit weights lack propensity
#'     scores. All requested estimates retain a row, including failures.
#'   - `summary` contains the point reference and performance by scenario,
#'     size and estimator. `n_requested` is the rate denominator.
#'     `n_valid` counts finite usable WRs including zero and is the
#'     denominator for the mean, median and quartiles. `n_error`,
#'     `n_sd` and `n_bias_mcse` count the inputs to bias and RMSE, SD,
#'     and bias Monte Carlo SE respectively. `n_log` counts positive
#'     finite usable estimates with a positive finite reference.
#'     `n_ess_00`, `n_ess_11` and `n_min_q0`, `n_min_q1` count
#'     available diagnostics independently of estimation success.
#'     Failure is a status other than `ok`, `zero_win`, or `zero_loss`.
#'     Failure, undefined, zero and infinite counts preserve the raw
#'     statuses and values. These counts can overlap, including range
#'     failures with a zero or infinite WR. `n_excluded_finite` counts
#'     finite values with failure status.
#'   - `config` preserves the design, coefficients, seed, RNG kind and
#'     initial reference and replication stream states. `status_counts`
#'     lists counts by scenario, size, estimator and estimate status.
#' @examples
#' v <- longwr_validate("feedback", n = 40, reps = 2, truth_pairs = 200)
#' v$summary[c("estimator", "n_valid", "mean_wr")]
#' @md
#' @export
longwr_validate <- function(scenarios = NULL, n = 1000, reps = 20, truth_pairs = 100000,
                            seed = 615) {
  choices <- c("randomized", "null", "feedback", "poor_overlap")
  if (is.null(scenarios)) scenarios <- choices
  if (!is.character(scenarios) || !is.null(dim(scenarios)) || !length(scenarios) ||
      anyDuplicated(scenarios) || !all(scenarios %in% choices))
    stop("scenarios must contain distinct names among randomized, null, feedback and poor_overlap.")
  if (!simulation_integer(n, 1) || anyDuplicated(n)) stop("n must contain distinct positive integers.")
  if (length(reps) != 1L || !simulation_integer(reps, 1)) stop("reps must be a positive integer.")
  if (length(truth_pairs) != 1L || !simulation_integer(truth_pairs, 1))
    stop("truth_pairs must be a positive integer.")
  if (length(seed) != 1L || !simulation_integer(seed, 0)) stop("seed must be a nonnegative integer.")
  n_cohorts <- as.double(length(scenarios)) * length(n) * reps
  methods <- validation_estimators()
  if (n_cohorts * length(methods) > .Machine$integer.max)
    stop("The requested study has too many replicate rows.")

  previous <- get0(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  previous_kind <- RNGkind()
  on.exit({
    if (is.null(previous)) {
      do.call(RNGkind, as.list(previous_kind))
      if (exists(".Random.seed", envir = .GlobalEnv, inherits = FALSE))
        rm(".Random.seed", envir = .GlobalEnv)
    } else assign(".Random.seed", previous, envir = .GlobalEnv)
  })
  set.seed(seed, kind = "L'Ecuyer-CMRG", normal.kind = "Inversion", sample.kind = "Rejection")
  truth_stream <- get(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
  replicate_stream <- parallel::nextRNGStream(truth_stream)

  params <- stats::setNames(lapply(choices, simulation_parameters), choices)
  keys <- lapply(params, truth_parameters)
  unique_keys <- unique(unname(keys))
  group_id <- match(keys, unique_keys)
  truth_map <- data.frame(scenario = scenarios, truth_id = group_id[match(scenarios, choices)])
  run_groups <- sort(unique(truth_map$truth_id))
  streams <- vector("list", length(unique_keys))
  streams[[1L]] <- truth_stream
  for (g in seq_along(streams)[-1L]) streams[[g]] <- parallel::nextRNGSubStream(streams[[g - 1L]])
  truth <- do.call(rbind, lapply(run_groups, function(g) {
    assign(".Random.seed", streams[[g]], envir = .GlobalEnv)
    cbind(truth_id = g, simulate_truth(unique_keys[[g]], truth_pairs))
  }))

  assign(".Random.seed", replicate_stream, envir = .GlobalEnv)
  cells <- expand.grid(n = n, scenario = scenarios, stringsAsFactors = FALSE)
  records <- vector("list", n_cohorts)
  summaries <- vector("list", nrow(cells))
  for (i in seq_len(nrow(cells))) {
    scenario <- cells$scenario[i]
    size <- cells$n[i]
    truth_id <- truth_map$truth_id[match(scenario, truth_map$scenario)]
    target <- truth$wr[match(truth_id, truth$truth_id)]
    idx <- (as.double(i) - 1) * reps + seq_len(reps)
    for (j in seq_len(reps)) {
      d <- tryCatch(longwr_simulate(size, scenario), error = identity)
      records[[idx[j]]] <- cbind(scenario = scenario, n = size, rep = j,
                                 truth_id = truth_id, reference_wr = target,
                                 validation_cohort(d))
    }
    cell <- do.call(rbind, records[idx])
    summaries[[i]] <- do.call(rbind, lapply(methods, function(method) {
      validation_summary(cell[cell$estimator == method, ], target, scenario, size, method, truth_id)
    }))
  }
  replicates <- do.call(rbind, records)
  status <- stats::aggregate(list(n_replicates = rep(1L, nrow(replicates))),
                             replicates[c("scenario", "n", "estimator", "status")], sum)
  structure(list(truth = truth, truth_map = truth_map, replicates = replicates,
                 summary = do.call(rbind, summaries), status_counts = status,
                 config = list(scenarios = scenarios, n = n, reps = reps, truth_pairs = truth_pairs,
                               seed = seed, rng_kind = RNGkind(), truth_stream = truth_stream,
                               replicate_stream = replicate_stream, parameters = params[scenarios])),
            class = "longwr_validation")
}
