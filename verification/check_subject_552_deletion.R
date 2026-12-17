library(longWR)

# Simulate the data
d <- longwr_simulate(n = 1000, scenario = "poor_overlap", seed = 615)
print(d[d$id == 552, c("id", "A0", "A1")])

# Original WR
w <- longwr_weights(d)$w
original_wr <- longwr_estimate(d, w)$wr

# Remove subject 552
keep <- d$id != 552
d_new <- d[keep, ]

# Fixed weights
fixed_wr <- longwr_estimate(d_new, w[keep])$wr

# Refitted weights
w_new <- longwr_weights(d_new)$w
refit_wr <- longwr_estimate(d_new, w_new)$wr

# Compare estimates
print(c(Original = original_wr, Fixed = fixed_wr, Refitted = refit_wr))

pct_change <- 100 * (refit_wr / original_wr - 1)
print(round(pct_change, 2))

# Check against longwr_sensitivity
s <- longwr_sensitivity(d, ids = 552)
z <- s$cases
print(z[c("id", "history", "n_pairs", "wr_fixed", "wr_refit")])
stopifnot(nrow(z) == 1, z$id == 552, z$history == "10", z$n_pairs == 0)

tol <- 1e-10
stopifnot(abs(original_wr - s$original$wr) < tol)
stopifnot(abs(fixed_wr - original_wr) < tol)
stopifnot(abs(fixed_wr - z$wr_fixed) < tol)
stopifnot(abs(refit_wr - z$wr_refit) < tol)
