utils::globalVariables(".data")

# Keep labels and colors consistent across the five performance views.
validation_plot <- function(object, metric) {
  if (!inherits(object, "longwr_validation") ||
      !is.data.frame(object$summary) || !is.data.frame(object$replicates))
    stop("The performance view requires a longwr_validation result from simulation validation.")
  if (!requireNamespace("ggplot2", quietly = TRUE))
    stop("Install ggplot2 to draw the performance view.")

  names_est <- c("Unadjusted", "Oracle IPTW", "Sequential IPTW", "Omit L1")
  names_scenario <- c(randomized = "Randomized", null = "Null", feedback = "Feedback",
                      poor_overlap = "Poor overlap")
  style_data <- function(d) {
    d$estimator <- factor(d$estimator, levels = validation_estimators(), labels = names_est)
    d$scenario <- factor(d$scenario, levels = names(names_scenario), labels = unname(names_scenario))
    d
  }
  summary <- style_data(object$summary)
  sizes <- sort(unique(summary$n))
  palette <- stats::setNames(c("#3D3D3D", "#0072B2", "#00835E", "#C74D00"), names_est)
  shapes <- stats::setNames(c(16, 17, 15, 18), names_est)

  if (metric %in% c("bias", "rmse")) {
    use <- summary[is.finite(summary[[metric]]), ]
    p <- ggplot2::ggplot(use, ggplot2::aes(x = .data$n, y = .data[[metric]],
                                           colour = .data$estimator, shape = .data$estimator))
    if (metric == "bias") {
      use$lower <- use$bias - 1.96 * use$bias_mcse
      use$upper <- use$bias + 1.96 * use$bias_mcse
      p <- p + ggplot2::geom_hline(yintercept = 0, colour = "#858585", linetype = 2) +
        ggplot2::geom_linerange(data = use[is.finite(use$lower) & is.finite(use$upper), ],
                                ggplot2::aes(ymin = .data$lower, ymax = .data$upper), linewidth = 0.45)
    }
    if (length(sizes) > 1L)
      p <- p + ggplot2::geom_line(ggplot2::aes(group = .data$estimator), linewidth = 0.55)
    p <- p + ggplot2::geom_point(size = 2) + ggplot2::facet_wrap(~ scenario) +
      ggplot2::scale_x_log10(breaks = sizes, labels = sizes) +
      ggplot2::labs(title = if (metric == "bias") "Win ratio bias" else "Win ratio RMSE",
                    x = "Subjects per cohort", y = if (metric == "bias") "Mean WR error" else "WR RMSE",
                    caption = if (metric == "bias")
                      "Bars show \u00b11.96 Monte Carlo SE conditional on the reference WR."
                    else "RMSE summarizes error across usable finite replications.")
  } else if (metric == "failures") {
    cols <- c("failure_rate", "zero_rate", "infinite_rate")
    rate_labels <- c("Failure", "Zero WR", "Infinite WR")
    rates <- do.call(rbind, lapply(seq_along(cols), function(i) {
      data.frame(summary[c("scenario", "n", "estimator")],
                 outcome = rate_labels[i], rate = summary[[cols[i]]])
    }))
    rates$outcome <- factor(rates$outcome, levels = rate_labels)
    p <- ggplot2::ggplot(rates, ggplot2::aes(x = factor(.data$n), y = .data$rate,
                                           colour = .data$estimator, shape = .data$estimator)) +
      ggplot2::geom_point(position = ggplot2::position_dodge(width = 0.58), size = 1.8) +
      ggplot2::facet_grid(outcome ~ scenario, switch = "y") +
      ggplot2::scale_y_continuous(labels = function(x) paste0(format(100 * x, trim = TRUE), "%"),
                                  limits = c(0, max(0.002, rates$rate))) +
      ggplot2::labs(title = "Failure and boundary estimate rates",
                    x = "Subjects per cohort", y = NULL,
                    caption = "Rates use all requested replications. A numerical failure may also have a zero or infinite WR.")
  } else {
    rep <- style_data(object$replicates)
    valid <- validation_valid(rep$wr, rep$status) & rep$wr > 0
    use <- rep[valid, ]
    use$log_wr <- log(use$wr)
    if (metric == "distribution") {
      refs <- unique(summary[c("scenario", "n", "reference_wr")])
      refs <- refs[is.finite(refs$reference_wr) & refs$reference_wr > 0, ]
      p <- ggplot2::ggplot(use, ggplot2::aes(x = .data$estimator, y = .data$log_wr,
                                             fill = .data$estimator)) +
        ggplot2::geom_hline(data = refs, ggplot2::aes(yintercept = log(.data$reference_wr)),
                            linetype = 2, colour = "#555555") +
        ggplot2::geom_boxplot(outlier.size = 0.6, linewidth = 0.4, alpha = 0.62) +
        ggplot2::facet_grid(scenario ~ n, switch = "y") +
        ggplot2::scale_x_discrete(labels = NULL) + ggplot2::labs(
          title = "Sampling distribution of log win ratios",
          x = "Subjects per cohort (panel columns)", y = "Log WR",
          caption = "Boxes show empirical IQR; dashed lines show log reference WR. Includes usable positive finite estimates.")
    } else {
      use$min_ess <- pmin(use$ess_00, use$ess_11)
      use <- use[is.finite(use$reference_wr) & use$reference_wr > 0 &
                   is.finite(use$min_ess) & use$min_ess > 0, ]
      use$error <- abs(use$log_wr - log(use$reference_wr))
      p <- ggplot2::ggplot(use, ggplot2::aes(x = .data$min_ess, y = .data$error,
                                             colour = .data$estimator, shape = .data$estimator)) +
        ggplot2::geom_point(alpha = 0.23, size = 0.85) +
        ggplot2::facet_wrap(~ scenario) + ggplot2::scale_x_log10() +
        ggplot2::guides(colour = ggplot2::guide_legend(override.aes = list(alpha = 1, size = 2.4))) +
        ggplot2::labs(title = "Effective sample size and estimation error",
                      x = "Smaller of the two regime ESS values (log scale)", y = "Absolute log WR error",
                      caption = "Each point is a replicate with a usable positive finite WR and both regime ESS values.")
    }
  }

  if (!nrow(p$data)) {
    p <- ggplot2::ggplot() +
      ggplot2::annotate("text", x = 0, y = 0, label = "No usable estimates for this view") +
      ggplot2::theme_void()
    return(p)
  }
  if (metric == "distribution") {
    p <- p + ggplot2::scale_fill_manual(values = palette, drop = FALSE)
  } else {
    p <- p + ggplot2::scale_colour_manual(values = palette, drop = FALSE) +
      ggplot2::scale_shape_manual(values = shapes, drop = FALSE)
  }
  p +
    ggplot2::labs(colour = NULL, shape = NULL, fill = NULL) +
    ggplot2::theme_minimal(base_size = 12) +
    ggplot2::theme(legend.position = "bottom", panel.grid.minor = ggplot2::element_blank(),
                   strip.text = ggplot2::element_text(face = "bold"),
                   plot.title = ggplot2::element_text(face = "bold", size = 18),
                   plot.caption = ggplot2::element_text(hjust = 0, colour = "#4D4D4D"),
                   panel.spacing = grid::unit(1.05, "lines"))
}
