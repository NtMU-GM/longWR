# Run from the checkout with the candidate longWR installed. An optional
# output filename saves the verified comparison for the offline vignette.
library(longWR)
library(BuyseTest)

d <- longwr_simulate(n = 1000, scenario = "poor_overlap", seed = 615)
w <- longwr_weights(d)
est <- longwr_estimate(d, w)
dg <- longwr_diagnostics(d, w)

# WeightIt returns one weight per input row. Reverse its input order so that
# using those weights positionally in the original cohort would fail the check.
fit_data <- d[rev(seq_len(nrow(d))), ]
msm <- WeightIt::weightitMSM(list(A0 ~ L0, A1 ~ A0 + L0 + L1),
                             data = fit_data, method = "glm", stabilize = FALSE)
stopifnot(length(msm$weights) == nrow(fit_data), !anyDuplicated(fit_data$id),
          !anyDuplicated(w$id), setequal(d$id, w$id))
d$iptw <- msm$weights[match(d$id, fit_data$id)]
original <- w$w[match(d$id, w$id)]
abs_diff <- abs(d$iptw - original)
rel_diff <- abs_diff / original
stopifnot(all(is.finite(d$iptw)), all(d$iptw > 0), max(rel_diff) < 1e-10)

# The first factor level is the control. Exact ties on B pass to Y, and
# complete ties stay neutral when the final cumulative WR is extracted.
g <- subset(d, A0 == A1)
g$regime <- factor(g$A0, levels = 0:1, labels = c("00", "11"))
bt <- BuyseTest(regime ~ bin(B, operator = "<0") +
                  cont(Y, threshold = 0, operator = ">0"),
                data = g, weightObs = "iptw", hierarchical = TRUE,
                neutral.as.uninf = TRUE, add.halfNeutral = FALSE,
                method.inference = "none", trace = 0)
pair_results <- vapply(c("favorable", "unfavorable", "neutral", "winRatio"),
                       function(stat) {
                         # BuyseTest reports neutral mass remaining at Y directly.
                         unname(coef(bt, endpoint = "Y", statistic = stat,
                                     cumulative = stat != "neutral"))
                       }, numeric(1))
stopifnot(max(abs(pair_results - unlist(est[c("p_win", "p_loss", "p_tie", "wr")]))) < 1e-10)

arms <- data.frame(id = g$id, arm = g$A0, Y_1 = g$B, Y_2 = g$Y)
wins <- WINS::win.stat(arms, ep_type = c("binary", "continuous"),
                       arm.name = c(1, 0), priority = 1:2, tau = c(0, 0),
                       np_direction = c("smaller", "larger"), method = "iptw",
                       iptw.weight = g$iptw, digit = 15, summary.print = FALSE)
wins_wr <- unname(wins$Win_statistic$Win_Ratio["WR"])
stopifnot(abs(wins_wr - est$wr) < 1e-10)

# Each call fixes its denominator using the two original A1 arm variances
# within that A0 stratum. The numerator uses the cumulative subject weights.
smd <- vapply(0:1, function(a0) {
  s <- d[d$A0 == a0, ]
  balance <- cobalt::bal.tab(A1 ~ L1, data = s, weights = s$iptw,
                             continuous = "std", s.d.denom = "pooled", abs = FALSE)
  balance$Balance["L1", "Diff.Adj"]
}, numeric(1))
target <- subset(dg$balance, stage == "t1" & weighting == "w" & covariate == "L1")
stopifnot(max(abs(smd - target$smd[match(c("A0=0", "A0=1"), target$stratum)])) < 1e-10)

versions <- vapply(c("longWR", "WeightIt", "BuyseTest", "cobalt", "WINS"),
                   function(p) as.character(packageVersion(p)), character(1))
result <- data.frame(R = as.character(getRversion()), as.list(versions),
                     n_weights = length(original), max_abs_weight_diff = max(abs_diff),
                     max_rel_weight_diff = max(rel_diff), as.list(pair_results),
                     smd_A0_0 = smd[1], smd_A0_1 = smd[2], wins_wr = wins_wr)
print(result, digits = 13, row.names = FALSE)
args <- commandArgs(trailingOnly = TRUE)
if (length(args) == 1L) write.csv(result, args[1], row.names = FALSE)
