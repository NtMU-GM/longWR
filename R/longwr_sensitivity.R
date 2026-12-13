# Only usable positive finite estimates have a comparable log WR.
sensitivity_log_wr <- function(wr, status) {
  usable <- status == "ok" & is.finite(wr) & wr > 0
  result <- rep(NA_real_, length(wr))
  result[usable] <- log(wr[usable])
  result
}

#' Assess weighted win-ratio sensitivity to individual subjects
#'
#' Delete one subject at a time from the original cohort and calculate the
#' prioritized 11 versus 00 win ratio (WR) under fixed and refitted weights.
#'
#' @inheritParams longwr_weights
#' @param ids Subject IDs to delete individually. The default, `NULL`,
#'   scans the entire cohort in data order. A vector of distinct, known IDs
#'   returns rows in the requested order. Factor IDs match by label.
#' @details The original sequential treatment weights are fitted once and
#'   aligned by subject ID. The fixed-weight analysis retains the original
#'   weights of the remaining subjects. The refitted analysis fits both
#'   treatment models on all remaining histories before the direct pairwise
#'   comparison. Subjects with histories 01 and 10 contribute zero pairs.
#'   Their deletion leaves a defined fixed-weight WR unchanged and can change
#'   the refitted WR through the treatment models.
#'   When the original WR is unavailable, its status and reason describe the
#'   failure. Deletion results can still be available, with changes from the
#'   original and the crossing indicator set to NA.
#'
#'   These changes describe case sensitivity in the observed cohort.
#'   The marginal WR interpretation relies on consistency, no interference,
#'   sequential exchangeability, positivity, and treatment model validity.
#'   A large deletion effect can motivate review of the subject's data and
#'   treatment overlap. Case exclusion requires a separate justification.
#'
#'   A full scan runs one refit per subject. For `m` requested IDs, the
#'   work includes `m + 1` full-cohort or reduced-cohort weight fits and
#'   at most `2m + 1` direct comparisons, each of order
#'   \eqn{O(n_{11} n_{00})}. The function retains one reduced cohort at a
#'   time. Use `ids` to limit the work on large cohorts.
#' @return A list with two components.
#'
#' - `original` is the full-cohort [longwr_estimate()] result, including the
#'   four history counts and estimate status and reason. It also contains
#'   `fit_status`, `fit_reason`, and `fit_warnings` from the original fit.
#' - `cases` is a data frame with one row per deletion. `id` retains the
#'   type in the input data. `history`, `weight`, and `n_pairs` report the
#'   deleted subject's treatment history, original cumulative weight, and
#'   original number of 11-versus-00 pairs involving that subject.
#'   `wr_original`, `wr_fixed`, and `wr_refit` give the three estimates.
#'   `delta_fixed` and `delta_refit` are the respective changes from the
#'   original log WR. `delta_weight` is the refitted minus fixed log WR
#'   within the reduced cohort. Each difference is NA unless both estimates
#'   in it have status `ok` and are positive and finite.
#'   `rank` orders cases by descending absolute `delta_refit` within this
#'   call. Ties share the lowest rank in their group. Unavailable changes
#'   receive NA. `crosses_one` is TRUE if the original and refitted WR are
#'   strictly on opposite sides of 1, FALSE if they are comparable and do
#'   not cross, and NA when the comparison is unavailable.
#'   `fit_status`, `fit_reason`, and the character-vector list column
#'   `fit_warnings` describe the reduced-cohort model fit.
#'   `fixed_status`, `fixed_reason`, `refit_status`, and `refit_reason`
#'   describe the two reduced-cohort estimates. Failed or undefined
#'   estimates retain their rows and their WRs, including 0, Inf, and NA.
#' @examples
#' d <- longwr_simulate(n = 60, seed = 615)
#' selected <- longwr_sensitivity(d, ids = c(2, 5))
#' selected$cases[c("id", "history", "wr_fixed", "wr_refit")]
#' scan <- longwr_sensitivity(d)
#' head(scan$cases[order(scan$cases$rank), c("id", "delta_refit", "rank")])
#' @md
#' @export
longwr_sensitivity <- function(data, ids = NULL, id = "id", treatment = c("A0", "A1"),
                               baseline = "L0", updated = "L1", outcomes = c("B", "Y")) {
  d <- validate_schema(data, id, treatment, baseline, updated, outcomes)
  selected <- if (is.null(ids)) seq_len(nrow(d)) else match_subject_ids(validate_ids(ids), d$id)
  if (anyNA(selected)) stop("All requested subject IDs must occur in data.")

  fit_weights <- function(cohort, cohort_ids) {
    fit <- tryCatch(longwr_weights(cohort, id, treatment, baseline, updated, outcomes),
                    error = identity)
    if (inherits(fit, "error")) {
      return(list(w = rep(NA_real_, length(cohort_ids)), status = "fit_error",
                  reason = conditionMessage(fit), warnings = character()))
    }
    list(w = aligned_weights(fit, cohort_ids), status = fit$status,
         reason = fit$reason, warnings = fit$warnings)
  }
  estimate <- function(cohort, weights) {
    longwr_estimate(cohort, weights, id, treatment, baseline, updated, outcomes)
  }

  original_fit <- fit_weights(data, d$id)
  original <- estimate(data, original_fit$w)
  original$fit_status <- original_fit$status
  original$fit_reason <- original_fit$reason
  original$fit_warnings <- original_fit$warnings

  code <- history_code(d)[selected]
  n <- length(selected)
  cases <- data.frame(
    id = unname(data[[id]][selected]), history = names(original$history_counts)[code],
    weight = original_fit$w[selected], n_pairs = c(original$n_11, 0, 0, original$n_00)[code],
    wr_original = rep(original$wr, n), wr_fixed = rep(NA_real_, n), wr_refit = rep(NA_real_, n),
    fit_status = rep(NA_character_, n), fit_reason = rep(NA_character_, n),
    fit_warnings = I(rep(list(character()), n)),
    fixed_status = rep(NA_character_, n), fixed_reason = rep(NA_character_, n),
    refit_status = rep(NA_character_, n), refit_reason = rep(NA_character_, n)
  )
  for (i in seq_along(selected)) {
    row <- selected[i]
    reduced <- data[-row, , drop = FALSE]
    # In histories 01 and 10 the pair set and its fixed weights are unchanged.
    # Recheck invalid original weights in case the deleted row caused the issue.
    fixed <- if (code[i] %in% c(2L, 3L) && original$status != "invalid_weights") original
    else estimate(reduced, original_fit$w[-row])
    refit <- fit_weights(reduced, d$id[-row])
    refitted <- estimate(reduced, refit$w)
    cases$wr_fixed[i] <- fixed$wr
    cases$wr_refit[i] <- refitted$wr
    cases$fit_status[i] <- refit$status
    cases$fit_reason[i] <- refit$reason
    cases$fit_warnings[[i]] <- refit$warnings
    cases$fixed_status[i] <- fixed$status
    cases$fixed_reason[i] <- fixed$reason
    cases$refit_status[i] <- refitted$status
    cases$refit_reason[i] <- refitted$reason
  }

  log_original <- sensitivity_log_wr(original$wr, original$status)
  log_fixed <- sensitivity_log_wr(cases$wr_fixed, cases$fixed_status)
  log_refit <- sensitivity_log_wr(cases$wr_refit, cases$refit_status)
  cases$delta_fixed <- log_fixed - log_original
  cases$delta_refit <- log_refit - log_original
  cases$delta_weight <- log_refit - log_fixed
  cases$rank <- rank(-abs(cases$delta_refit), ties.method = "min", na.last = "keep")
  cases$crosses_one <- sign(log_refit) * sign(log_original) == -1
  list(original = original, cases = cases)
}
