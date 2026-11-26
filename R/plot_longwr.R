# Draw the five-number display from summary rows. Empty and invalid rows
# retain their labels, with an explicit count of values used in each interval.
plot_diagnostic_intervals <- function(x, labels, limits, xlab, title, cutoff = NULL) {
  y <- rev(seq_len(nrow(x)))
  graphics::plot(NA_real_, NA_real_, type = "n", xlim = limits, ylim = c(0.5, length(y) + 0.5),
                 yaxt = "n", xlab = xlab, ylab = "", main = title)
  suffix <- ifelse(x$n_invalid > 0 | x$n == 0,
                   paste0(" (", x$n_valid, "/", x$n, " valid)"), "")
  graphics::axis(2, at = y, labels = paste0(labels, suffix), las = 1, cex.axis = 0.75)
  if (!is.null(cutoff)) graphics::abline(v = cutoff, lty = 2, col = "gray50")
  valid <- is.finite(x$median)
  if (any(valid)) {
    graphics::segments(x$min[valid], y[valid], x$max[valid], y[valid], col = "gray45")
    graphics::segments(x$p25[valid], y[valid], x$p75[valid], y[valid], lwd = 3, col = "#2166AC")
    graphics::points(x$median[valid], y[valid], pch = 19, col = "#163A59")
  } else {
    graphics::text(mean(limits), mean(y), "No available values")
  }
}

plot_diagnostic_balance <- function(balance) {
  labels <- c(unit = "Unit", r0 = "Stage 0 (r0)", w = "Cumulative (w)")
  colors <- c(unit = "#404040", r0 = "#2166AC", w = "#B34817")
  symbols <- c(unit = 16, r0 = 17, w = 15)
  offsets <- c(unit = -0.19, r0 = 0, w = 0.19)
  contrasts <- unique(balance[c("stage", "stratum")])
  titles <- c("t=0: A0=1 vs 0", "t=1: A1=1 vs 0 (A0=0)",
              "t=1: A1=1 vs 0 (A0=1)", "Final: history 11 vs 00")
  # Keep an identical scale across panels. Rescale very large finite SMDs
  # only for plotting so the full axis span fits in double precision.
  limit <- max(0.1, abs(balance$smd[is.finite(balance$smd)]))
  scale <- if (limit > 1e100) limit else 1
  for (i in seq_len(nrow(contrasts))) {
    x <- balance[balance$stage == contrasts$stage[i] & balance$stratum == contrasts$stratum[i], ]
    covs <- unique(x$covariate)
    y <- rev(seq_along(covs))
    methods <- unique(x$weighting)
    graphics::plot(NA_real_, NA_real_, type = "n", xlim = c(-1, 1) * (limit / scale),
                   ylim = c(0.5, length(covs) + 0.9), yaxt = "n", ylab = "",
                   xlab = if (scale == 1) "Signed SMD" else paste("Signed SMD /", format(scale)),
                   main = titles[i], cex.main = 0.9)
    graphics::axis(2, at = y, labels = covs, las = 1, cex.axis = min(0.8, 6 / length(y)))
    graphics::abline(v = 0, lty = 2, col = "gray50")
    valid <- is.finite(x$smd)
    if (any(valid)) {
      scheme <- x$weighting[valid]
      graphics::points(x$smd[valid] / scale,
                       y[match(x$covariate[valid], covs)] + offsets[scheme],
                       col = colors[scheme], pch = symbols[scheme])
    }
    caption <- paste(labels[methods], collapse = " / ")
    if (any(!valid)) caption <- paste0(caption, " (", sum(!valid), " unavailable)")
    graphics::mtext(caption, side = 3, line = 0.15, cex = 0.65)
    if (i == 1L) {
      graphics::legend("top", legend = labels, col = colors, pch = symbols,
                       bty = "n", horiz = TRUE, cex = 0.6, inset = c(0, -0.01))
    }
  }
}

#' Plot longitudinal weight diagnostics
#'
#' Draw a balance, overlap, or weight-distribution view from a
#' [longwr_diagnostics()] result using base graphics, or draw simulation
#' performance from a [longwr_validate()] result using ggplot2.
#'
#' @param object A result from [longwr_diagnostics()] or [longwr_validate()].
#' @param view One of `"balance"`, `"overlap"`, `"weights"`, or `"performance"`.
#' @param metric For the performance view, one of `"bias"`, `"rmse"`,
#'   `"distribution"`, `"ess_error"`, or `"failures"`.
#' @details Balance panels show signed SMD by weighting scheme for the
#'   first decision, the second decision within each A0 history, and
#'   the final baseline comparison. Unavailable SMDs are counted in each
#'   panel subtitle. Overlap intervals summarize fitted probabilities of
#'   receiving treatment 1 by observed arm. Each interval shows the range,
#'   interquartile range, and median of the valid values. The weight view
#'   uses the same interval marks at `log(1 + weight)` and a dashed
#'   line for the descriptive weight cutoff when it falls in the displayed
#'   range. Labels identify the stage and history. All views are descriptive.
#'   Bias bars are approximate 95% Monte Carlo intervals conditional on the
#'   reference. Distribution boxes show simulation variability across usable
#'   positive WRs. The ESS view shows absolute log WR error versus the smaller
#'   regime ESS. Failure and boundary rates use all requested replications.
#' @return Invisibly returns `object` after drawing the selected view.
#' @examples
#' d <- longwr_simulate(100, seed = 42)
#' plot_longwr(longwr_diagnostics(d, longwr_weights(d)), view = "overlap")
#' @md
#' @export
plot_longwr <- function(object, view = c("balance", "overlap", "weights", "performance"),
                        metric = c("bias", "rmse", "distribution", "ess_error", "failures")) {
  view <- match.arg(view)
  if (view == "performance") {
    print(validation_plot(object, match.arg(metric)))
    return(invisible(object))
  }
  if (!inherits(object, "longwr_diagnostics") || !is.list(object))
    stop("object must be a longwr_diagnostics result.")
  field <- switch(view, balance = "balance", overlap = "overlap", weights = "weight_summary")
  x <- object[[field]]
  required <- switch(view, balance = c("stage", "stratum", "covariate", "weighting", "smd"),
                     overlap = c("stage", "stratum", "treatment", "n", "n_valid", "n_invalid",
                                 "e_min", "e_p25", "e_median", "e_p75", "e_max"),
                     weights = c("weighting", "history", "n", "n_valid", "n_invalid",
                                 "min", "p25", "median", "p75", "max"))
  if (!is.data.frame(x) || !nrow(x) || !all(required %in% names(x)))
    stop("object must contain a populated ", field, " table from longwr_diagnostics().")

  old <- graphics::par(c("mar", "mfrow", "cex", "mex"))
  on.exit(graphics::par(old))
  if (view == "balance") {
    graphics::par(mfrow = c(2, 2), mar = c(4.5, 5.5, 3.2, 0.8))
    plot_diagnostic_balance(x)
  } else if (view == "overlap") {
    graphics::par(mar = c(4.2, 9, 3.2, 1))
    labels <- paste(ifelse(x$stage == "t0", "t=0", "t=1"), x$stratum,
                    paste0(ifelse(x$stage == "t0", "A0=", "A1="), x$treatment), sep = " / ")
    x[c("min", "p25", "median", "p75", "max")] <-
      x[c("e_min", "e_p25", "e_median", "e_p75", "e_max")]
    plot_diagnostic_intervals(x, labels, c(0, 1), "Probability of treatment 1",
                              "Unweighted propensity score overlap")
  } else {
    graphics::par(mar = c(4.2, 10, 3.2, 1))
    measures <- c(r0 = "Stage 0 (r0)", r1 = "Stage 1 (r1)", w = "Cumulative (w)")
    labels <- paste(measures[x$weighting], x$history, sep = " / ")
    marks <- c("min", "p25", "median", "p75", "max")
    x[marks] <- lapply(x[marks], log1p)
    upper <- max(1, x$max, na.rm = TRUE)
    cutoff <- log1p(object$thresholds$weight)
    if (length(cutoff) != 1L || !is.finite(cutoff) || cutoff > upper) cutoff <- NULL
    plot_diagnostic_intervals(x, labels, c(0, upper), "log(1 + weight)",
                              "Unstabilized subject weights", cutoff)
  }
  invisible(object)
}
