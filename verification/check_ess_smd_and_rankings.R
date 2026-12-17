library(longWR)

# Simulate the data
d <- longwr_simulate(n = 1000, scenario = "poor_overlap", seed = 615)
w <- longwr_weights(d)
dg <- longwr_diagnostics(d, w)
tol <- 1e-8

# ESS for the 00 group
w00 <- w$w[d$A0 == 0 & d$A1 == 0]
ess <- sum(w00)^2 / sum(w00^2)
ess_pkg <- subset(dg$weight_summary, history == "00" & weighting == "w")$ess

print(c(n = length(w00), ESS = ess, Package = ess_pkg))
stopifnot(length(w00) == 318, abs(ess - ess_pkg) < tol)

# Weighted L1 difference with an unweighted pooled SD
smd <- function(x, a, wt) {
    m1 <- weighted.mean(x[a == 1], wt[a == 1])
    m0 <- weighted.mean(x[a == 0], wt[a == 0])
    sd_pool <- sqrt((var(x[a == 1]) + var(x[a == 0])) / 2)
    (m1 - m0) / sd_pool
}

# Compare pooled and stratified balance
d$wt <- w$w
pooled <- smd(d$L1, d$A1, d$wt)
smd0 <- with(subset(d, A0 == 0), smd(L1, A1, wt))
smd1 <- with(subset(d, A0 == 1), smd(L1, A1, wt))

print(c(Pooled = pooled, A0_0 = smd0, A0_1 = smd1))

bal <- subset(dg$balance, stage == "t1" & covariate == "L1" & weighting == "w")

stopifnot(abs(smd0 - bal$smd[bal$stratum == "A0=0"]) < tol)
stopifnot(abs(smd1 - bal$smd[bal$stratum == "A0=1"]) < tol)

# Rank all subjects by weight and change in log WR
s <- longwr_sensitivity(d)
z <- s$cases

stopifnot(nrow(z) == 1000, all(is.finite(z$wr_refit)), all(z$wr_refit > 0))

z$weight_rank <- rank(-z$weight, ties.method = "min")
change <- abs(log(z$wr_refit / s$original$wr))
z$change_rank <- rank(-change, ties.method = "min")

stopifnot(all(z$change_rank == z$rank))

# Compare the two top 10 lists
top_w <- z$id[z$weight_rank <= 10]
top_change <- z$id[z$change_rank <= 10]
common <- sort(intersect(top_w, top_change))

print(common)
stopifnot(setequal(common, c(10, 372, 552, 927)))

# Check the figures
z$refit_pct <- round(100 * (z$wr_refit / s$original$wr - 1), 2)

print(s$original$wr)
print(
    subset(z, id %in% c(10, 372, 552, 76, 724, 957),
        select = c(
            id, weight_rank, change_rank,
            wr_fixed, wr_refit, refit_pct
        )
    ),
    row.names = FALSE
)

stopifnot(
    z$weight_rank[z$id == 724] == 124,
    z$change_rank[z$id == 724] == 10
)
