# Load the package
library(longWR)

# Simulate the data
d <- longwr_simulate(n = 1000, scenario = "poor_overlap", seed = 615)
print(table(d$A0, d$A1))

# Estimate the win ratio
w <- longwr_weights(d)
fit <- longwr_estimate(d, w)
print(round(fit$wr, 2))

# Remove one subject at a time
s <- longwr_sensitivity(d, ids = c(10, 372, 552))
z <- s$cases[c("id", "history", "n_pairs", "wr_fixed", "wr_refit")]

# Calculate the percent change
z$refit_pct <- round(100 * (s$cases$wr_refit / s$original$wr - 1), 2)
z$wr_fixed <- round(z$wr_fixed, 2)
z$wr_refit <- round(z$wr_refit, 2)
print(z, row.names = FALSE)
