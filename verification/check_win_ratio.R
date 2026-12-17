library(longWR)

# Create the example data
toy <- data.frame(
    id = 1:4,
    A0 = c(1, 1, 0, 0),
    A1 = c(1, 1, 0, 0),
    L0 = 41:44,
    L1 = 4:1,
    B = c(0, 1, 0, 1),
    Y = c(1, 4, 1, 2)
)
toy_w <- c(2, 1, 3, 4)

# Simple math
simple_wr <- c(
    Weighted = (8 + 4) / 3,
    Unweighted = 2 / 1
)

# Using longWR
package_wr <- c(
    Weighted = longwr_estimate(toy, toy_w)$wr,
    Unweighted = longwr_estimate(toy, rep(1, 4))$wr
)

# Compare the results
print(cbind(Simple = simple_wr, longWR = package_wr))
stopifnot(all(abs(simple_wr - package_wr) < 1e-10))
