# Fit a stage on all rows. Keep the realized probabilities and a compact
# summary of the fit, including warnings that glm can emit even when it converges.
fit_weight_stage <- function(formula, data, threshold) {
  messages <- character()
  treatment <- data[[as.character(formula[[2L]])]]
  summary <- list(formula = formula, n = 0L, coefficients = numeric(),
                  converged = NA, boundary = NA, rank = NA_integer_,
                  rank_deficient = NA, near_boundary = NA_integer_,
                  small_observed = NA_integer_, warnings = character(),
                  status = "ok", reason = NA_character_)
  e <- q <- rep(NA_real_, length(treatment))
  if (!any(treatment == 0) || !any(treatment == 1)) {
    summary$status <- "empty_decision_arm"
    summary$reason <- "Both treatment levels are required."
    return(list(q = q, e = e, model = summary))
  }
  fit <- tryCatch(
    withCallingHandlers(
      stats::glm(formula, data = data, family = stats::binomial(),
                 na.action = stats::na.fail, model = FALSE),
      warning = function(w) {
        messages <<- c(messages, conditionMessage(w))
        invokeRestart("muffleWarning")
      }),
    error = identity)
  summary$warnings <- unique(messages)
  if (inherits(fit, "error")) {
    summary$status <- "fit_error"
    summary$reason <- conditionMessage(fit)
    return(list(q = q, e = e, model = summary))
  }

  logit <- unname(fit$linear.predictors)
  summary$n <- length(logit)
  summary$coefficients <- stats::coef(fit)
  summary$converged <- fit$converged
  summary$boundary <- fit$boundary
  summary$rank <- fit$rank
  summary$rank_deficient <- fit$rank < length(summary$coefficients)
  # glm's binomial boundary threshold is on the probability scale. The
  # equivalent logit cutoff detects either tail without cancellation.
  summary$near_boundary <- sum(abs(logit) > -stats::qlogis(10 * .Machine$double.eps))
  if (!fit$converged) {
    summary$status <- "nonconverged"
    summary$reason <- "Logistic regression did not converge."
  } else if (summary$rank_deficient) {
    summary$status <- "rank_deficient"
    summary$reason <- "The treatment model matrix is rank deficient."
  } else if (any(!is.finite(logit)) || any(!is.finite(summary$coefficients))) {
    summary$status <- "nonfinite_fit"
    summary$reason <- "The treatment model returned nonfinite predictions or coefficients."
  } else {
    e <- observed_probability(1, logit)
    q <- e
    zero <- treatment == 0
    # Evaluate the complementary tail directly for realized zero assignments.
    q[zero] <- observed_probability(0, logit[zero])
    summary$small_observed <- sum(q < threshold)
  }
  list(q = q, e = e, model = summary)
}

#' Estimate unstabilized sequential inverse probability weights
#'
#' Fit two main-effects binomial logistic models on the full cohort. The
#' first models A0 from baseline covariates. The second models A1 from A0
#' and both sets of covariates. The endpoint columns are validated for the
#' shared data contract. Each treatment model uses covariates available
#' before its decision.
#'
#' @details At each stage, the probability of the realized treatment is the
#'   inverse logit of the fitted linear predictor for treatment 1 and of
#'   its negation for treatment 0. The latter avoids subtracting a rounded
#'   probability from one. The weights are `r0 = 1/q0`, `r1 = 1/q1`, and
#'   `w = r0*r1`. Probabilities and weights are returned without clipping
#'   or truncation. Pass the weight object to [longwr_estimate()] to match
#'   the full cohort by ID and compare histories 11 and 00.
#'
#'   A causal interpretation requires independent subjects, correct temporal
#'   measurement, consistency, no interference, sequential exchangeability,
#'   positivity at both decisions, and consistent models for the treatment
#'   probabilities. Small realized probabilities, near-boundary predictions,
#'   and GLM warnings are descriptive signals. Separation can produce numerical
#'   warnings even when the fit reports convergence.
#' @param data Complete data frame with one row per subject.
#' @param id Column name for unique subject IDs.
#' @param treatment Two binary treatment column names in decision order.
#' @param baseline One or more numeric or binary covariate column names
#'   measured before A0.
#' @param updated One or more numeric or binary covariate column names
#'   measured after A0 and before A1.
#' @param outcomes Two column names in priority order for binary adverse
#'   event and numeric score measured after A1. Mapped columns must be distinct.
#' @return A list of class `longwr_weights`. Vectors `id`, `q0`, `q1`,
#'   `r0`, `r1`, and `w` follow input row order. Vectors `e0` and `e1`
#'   give the fitted probabilities of treatment 1 at the respective stages.
#'   An unusable stage returns
#'   NA probabilities and stage weights, so cumulative weights also become
#'   unusable. `models` holds the A0 and A1 summaries, each containing
#'   `formula` in canonical column names, `n` fitted observations
#'   (0 if unavailable), `coefficients`, `converged`, `boundary`, `rank`,
#'   `rank_deficient`, `near_boundary` (count within 10 machine epsilons of
#'   zero or one on the probability scale), `small_observed`, `warnings`,
#'   `status`, and `reason`. Stage statuses are `ok`, `empty_decision_arm`,
#'   `fit_error`, `nonconverged`, `rank_deficient`, and `nonfinite_fit`.
#'   `history_counts` and `missing_histories` describe observed histories.
#'   `probability_threshold` is 0.01 for the small observed count.
#'   `warnings` contains stage-labeled GLM and descriptive messages.
#'   Overall `status` is the first failed stage status in decision order,
#'   `nonfinite_weights` for a zero probability or weight overflow,
#'   `warning` for a usable fit with diagnostic messages, or `ok`.
#'   `reason` describes the primary issue or is NA when status is `ok`.
#'   Invalid schema inputs are errors.
#' @examples
#' d <- longwr_simulate(100, seed = 42)
#' w <- longwr_weights(d)
#' w$history_counts
#' longwr_estimate(d, w)$wr
#' @md
#' @export
longwr_weights <- function(data, id = "id", treatment = c("A0", "A1"),
                           baseline = "L0", updated = "L1", outcomes = c("B", "Y")) {
  d <- validate_schema(data, id, treatment, baseline, updated, outcomes)
  base_terms <- paste0("baseline", seq_along(baseline))
  update_terms <- paste0("updated", seq_along(updated))
  threshold <- 0.01
  stage0 <- fit_weight_stage(stats::reformulate(base_terms, "A0", env = baseenv()),
                             d, threshold)
  stage1 <- fit_weight_stage(
    stats::reformulate(c("A0", base_terms, update_terms), "A1", env = baseenv()),
    d, threshold)
  models <- list(A0 = stage0$model, A1 = stage1$model)
  r0 <- 1 / stage0$q
  r1 <- 1 / stage1$q
  w <- r0 * r1
  counts <- count_histories(history_code(d))
  missing <- names(counts)[counts == 0]
  meta <- weight_fit_metadata(models, w, missing, threshold)
  structure(list(id = d$id, q0 = stage0$q, q1 = stage1$q, r0 = r0, r1 = r1, w = w,
                 e0 = stage0$e, e1 = stage1$e, models = models, history_counts = counts, missing_histories = missing,
                 probability_threshold = threshold, warnings = meta$warnings,
                 status = meta$status, reason = meta$reason), class = "longwr_weights")
}


# Keep fit warnings and failure precedence identical for both fitted models.
weight_fit_metadata <- function(models, w, missing, threshold) {
  messages <- character()
  for (stage in names(models)) {
    model <- models[[stage]]
    if (length(model$warnings)) messages <- c(messages, paste0(stage, ": ", model$warnings))
    if (isTRUE(model$boundary) || isTRUE(model$near_boundary > 0)) {
      messages <- c(messages, paste0(stage, ": boundary fit or near-boundary probabilities."))
    }
    if (isTRUE(model$small_observed > 0)) {
      messages <- c(messages, paste0(stage, ": ", model$small_observed,
                                     " realized probabilities below ", threshold, "."))
    }
  }
  if (length(missing)) messages <- c(messages, paste("Unobserved histories", paste(missing, collapse = ", ")))

  failures <- vapply(models, function(model) model$status != "ok", logical(1))
  status <- "ok"
  reason <- NA_character_
  if (any(failures)) {
    failed <- names(models)[which(failures)[1L]]
    status <- models[[failed]]$status
    reason <- paste0(failed, ": ", models[[failed]]$reason)
  } else if (any(!is.finite(w))) {
    status <- "nonfinite_weights"
    reason <- "A realized probability was zero or the cumulative weight exceeded double precision range."
  } else if (length(messages)) {
    status <- "warning"
    reason <- messages[1L]
  }

  list(status = status, reason = reason, warnings = messages)
}
