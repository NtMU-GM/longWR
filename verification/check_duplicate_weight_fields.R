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

equal_w <- rep(1, 4)
toy_w <- c(2, 1, 3, 4)

# Check each set of weights
wr <- c(
    Equal = longwr_estimate(toy, equal_w)$wr,
    Unequal = longwr_estimate(toy, toy_w)$wr
)
print(wr)
stopifnot(all(abs(wr - c(2, 4)) < 1e-10))

# Give both fields the same name
bad <- list(id = toy$id, w = equal_w, w = toy_w)
class(bad) <- "longwr_weights"
print(names(bad))

# Check the error message
err <- tryCatch(longwr_estimate(toy, bad), error = identity)
stopifnot(inherits(err, "error"))

msg <- conditionMessage(err)
print(msg)
stopifnot(grepl("exactly one", msg, fixed = TRUE))
