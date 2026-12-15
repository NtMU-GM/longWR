# From the repository root with this checkout installed:
# Rscript --vanilla study/phase5/figures.R
library(longWR)
library(ggplot2)

d <- longwr_simulate(n = 1000, scenario = "poor_overlap", seed = 615)
s <- longwr_sensitivity(d)
cases <- s$cases
cases$change <- abs(cases$delta_refit)
cases$weight_rank <- rank(-cases$weight, ties.method = "min")
stopifnot(identical(cases$id, d$id), all(is.finite(cases$weight)), all(cases$weight > 0),
          all(is.finite(cases$change)), all(is.finite(cases$delta_fixed)))

# Rank unrounded values. Use ID for reproducible ordering within ties and
# stop if selecting exactly ten subjects would split a tie at the cutoff.
top_ten <- function(values, ids) {
  rows <- order(-values, ids)
  if (values[rows[10]] == values[rows[11]]) stop("Tie at the top-ten boundary.")
  ids[rows[1:10]]
}
by_weight <- top_ten(cases$weight, cases$id)
by_change <- top_ten(cases$change, cases$id)
shared <- intersect(by_weight, by_change)
stopifnot(setequal(by_change, cases$id[cases$rank <= 10]))
cat(sprintf("Original WR %.12f\n", s$original$wr))
print(list(weight = by_weight, change = by_change, shared = shared))

# These IDs were selected retrospectively to illustrate contrasting deletions.
labels <- cases[match(c(10, 372, 552, 76, 724), cases$id), ]
selected <- cases[match(c(10, 372, 552, 76, 957), cases$id), ]
selected$percent <- 100 * expm1(selected$delta_refit)
selected$row <- rev(seq_len(nrow(selected)))
stopifnot(!anyNA(labels$id), !anyNA(selected$id))
print(selected[c("id", "history", "n_pairs", "weight", "delta_fixed", "delta_refit", "percent")])

ink <- "#182E42"
muted <- "#415769"
blue <- "#0068A4"
orange <- "#BC4706"
history_colours <- c("00" = blue, "01" = "#9A4386", "10" = orange, "11" = "#007E6B")
history_shapes <- c("00" = 16, "01" = 17, "10" = 15, "11" = 18)
cohort <- sprintf("Simulated poor overlap   /   %s subjects   /   Original WR %.4f",
                  format(nrow(cases), big.mark = ","), s$original$wr)

figure_theme <- theme_minimal(base_size = 13, base_family = "sans") +
  theme(text = element_text(colour = ink),
        plot.title.position = "plot", plot.caption.position = "plot",
        plot.title = element_text(size = 19, face = "bold", margin = margin(b = 6)),
        plot.subtitle = element_text(size = 12, colour = muted, margin = margin(b = 5)),
        plot.caption = element_text(size = 10.5, colour = muted, hjust = 0,
                                    margin = margin(t = 13)),
        axis.title = element_text(size = 12.5),
        axis.title.x = element_text(margin = margin(t = 8)),
        axis.title.y = element_text(margin = margin(r = 8)),
        axis.text = element_text(size = 11, colour = muted),
        panel.grid.minor = element_blank(),
        panel.grid.major = element_line(colour = "#DFE6EB", linewidth = 0.32),
        legend.position = "top", legend.justification = "left",
        legend.title = element_text(size = 11, face = "bold"),
        legend.text = element_text(size = 11.5),
        legend.margin = margin(0, 0, 5, 0),
        plot.margin = margin(14, 16, 12, 16))

# Offsets are in display coordinates, leaving the underlying observations
# at their actual weights and log changes on both output sizes.
labels$label_x <- labels$weight * c(0.63, 0.63, 0.63, 1.27, 0.79)
labels$label_y <- (sqrt(labels$change) + c(0, 0.036, 0.028, 0.068, 0.1))^2
labels$horizontal <- ifelse(labels$id == 76, 0.5, 1.15)
labels$vertical <- ifelse(labels$id == 76, -0.3, 0.5)
rank_case <- subset(labels, id == 724)
rank_text <- with(rank_case, sprintf("ID %d\nWeight rank %d\nChange rank %d", id, weight_rank, rank))
scatter <- ggplot(cases, aes(weight, change)) +
  geom_point(aes(colour = history, shape = history), size = 1.8, alpha = 0.53) +
  geom_segment(data = labels, aes(xend = label_x, yend = label_y),
               colour = muted, linewidth = 0.38) +
  geom_point(data = labels, colour = "white", size = 4.7) +
  geom_point(data = labels, aes(colour = history, shape = history), size = 3.3,
             show.legend = FALSE) +
  geom_text(data = subset(labels, id != 724),
            aes(label_x, label_y, label = id, hjust = horizontal, vjust = vertical),
            size = 4.2, fontface = "bold", colour = ink) +
  annotate("label", x = rank_case$label_x, y = rank_case$label_y, label = rank_text,
           hjust = 1, vjust = 0, lineheight = 1.12, size = 4, colour = ink,
           fill = "white", linewidth = 0, label.padding = grid::unit(0.2, "lines")) +
  scale_colour_manual("History", values = history_colours) +
  scale_shape_manual("History", values = history_shapes) +
  guides(colour = guide_legend(override.aes = list(alpha = 1, size = 3.2))) +
  scale_x_log10(breaks = c(1, 2, 5, 10, 20, 50, 100), expand = expansion(mult = c(0.02, 0.04))) +
  scale_y_sqrt(breaks = c(0, 0.002, 0.01, 0.025, 0.05, 0.08, 0.12),
               labels = as.character,
               expand = expansion(mult = c(0.02, 0.04))) +
  labs(title = "Do the largest weights flag the most influential cases?",
       subtitle = sprintf("%d of the 10 largest weights also rank in the top 10 by absolute change.", length(shared)),
       x = "Original cumulative IPTW weight (log scale)",
       y = "Absolute change in log WR after refitting",
       caption = paste(cohort, "  /   Vertical axis uses square-root spacing")) +
  figure_theme +
  theme(panel.grid.major.x = element_blank())

# Reserve a separate column for percentages. Both endpoints and the zero
# reference share one linear axis in natural-log units.
selected$subject <- sprintf("%d  (%s)", selected$id, selected$history)
near_zero <- subset(selected, id %in% c(552, 957))
near_zero$note <- with(near_zero, ifelse(n_pairs == 0,
                                         sprintf("Fixed at %g (%d pairs)", delta_fixed, n_pairs),
                                         sprintf("Fixed at %+.5f", delta_fixed)))
dots <- ggplot(selected, aes(y = row)) +
  geom_segment(aes(x = -0.15, xend = 0.03, yend = row),
               colour = "#DFE6EB", linewidth = 0.35) +
  geom_vline(xintercept = 0, colour = "#516579", linewidth = 0.65) +
  geom_segment(aes(x = delta_fixed, xend = delta_refit, yend = row),
               colour = "#879AA8", linewidth = 1.1) +
  geom_point(aes(x = delta_fixed, shape = "Fixed weights", colour = "Fixed weights"),
             size = 3.6, fill = "white", stroke = 1.2) +
  geom_point(aes(x = delta_refit, shape = "Refitted weights", colour = "Refitted weights"),
             size = 4.7) +
  geom_text(aes(x = -0.176, label = subject), colour = ink, fontface = "bold", size = 4.2) +
  geom_text(aes(x = 0.078, label = sprintf("%+.2f%%", percent)), hjust = 1,
            colour = orange, fontface = "bold", size = 4.3) +
  annotate("text", x = -0.176, y = 5.78, label = "ID (history)",
           colour = muted, fontface = "bold", size = 3.8) +
  annotate("text", x = 0.078, y = 5.78, label = "WR change\nafter refit", hjust = 1,
           colour = muted, fontface = "bold", size = 3.8, lineheight = 1.05) +
  geom_label(data = near_zero, aes(x = -0.008, label = note),
             hjust = 1, colour = blue, fill = "white", linewidth = 0, size = 3.9) +
  scale_shape_manual(NULL, values = c("Fixed weights" = 21, "Refitted weights" = 18)) +
  scale_colour_manual(NULL, values = c("Fixed weights" = blue, "Refitted weights" = orange)) +
  scale_x_continuous(breaks = seq(-0.15, 0.03, 0.03), limits = c(-0.204, 0.079),
                     expand = expansion(mult = 0)) +
  scale_y_continuous(breaks = NULL, limits = c(0.45, 6.25),
                     expand = expansion(mult = 0)) +
  labs(title = "What changes when the models are refitted?",
       subtitle = "Five selected subjects, each deleted from the original cohort.",
       x = "Change in log WR from the original estimate", y = NULL,
       caption = paste(cohort, "  /   Percentages show relative WR changes")) +
  figure_theme +
  theme(panel.grid.major = element_blank())

save_figure <- function(path, width, height, draw) {
  png(path, width = width, height = height, units = "in", res = 300, bg = "white")
  tryCatch(draw(), finally = dev.off())
  # Quartz writes the requested dimensions but tags the PNG as 72 dpi.
  if (identical(getOption("bitmapType"), "quartz")) {
    status <- system2("sips", c("-s", "dpiWidth", "300", "-s", "dpiHeight", "300",
                                shQuote(path)), stdout = FALSE)
    if (status != 0L) stop("Could not set print resolution for ", path)
  }
}

save_figure("vignettes/figures/weight-sensitivity.png", 8.6, 5.9, function() print(scatter))
save_figure("vignettes/figures/fixed-refitted.png", 8.6, 5.3, function() print(dots))
save_figure("study/phase5/overview.png", 12, 5.5, function() {
  left <- scatter + labs(title = "Weight and sensitivity",
                         subtitle = sprintf("%d subjects rank in the top 10 on both axes.", length(shared)),
                         caption = sprintf("%s simulated subjects   /   Square-root spacing on the y-axis",
                                           format(nrow(cases), big.mark = ",")))
  right <- dots + labs(title = "Fixed versus refitted weights",
                       subtitle = "Signed changes for five selected subjects.",
                       caption = sprintf("Original WR %.4f   /   Percentages show relative WR changes",
                                         s$original$wr))
  grid::grid.newpage()
  print(left, vp = grid::viewport(x = 0.25, width = 0.5))
  print(right, vp = grid::viewport(x = 0.75, width = 0.5))
})
