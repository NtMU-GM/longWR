test_that("explicit seeds reproduce and preserve the caller's random stream", {
  set.seed(123)
  before <- .Random.seed
  d <- longwr_simulate(80, seed = 615)
  expect_identical(.Random.seed, before)
  expect_identical(d, longwr_simulate(80, seed = 615))
  expect_false(identical(d$L0, longwr_simulate(80, seed = 616)$L0))
  invisible(longwr_simulate(5))
  expect_false(identical(.Random.seed, before))
})

test_that("scenarios return true assignment probabilities and specified coefficients", {
  for (s in c("feedback", "randomized", "null", "poor_overlap")) {
    d <- longwr_simulate(1000, s, seed = 615)
    p <- attr(d, "dgm")$parameters
    expect_true(all(is.finite(as.matrix(d))))
    expect_true(all(table(paste0(d$A0, d$A1)) > 0))
    expect_equal(d$e0, plogis(p[["alpha0"]] + p[["alphaL"]] * d$L0))
    expect_equal(d$e1, plogis(p[["eta0"]] + p[["etaA"]] * d$A0 +
                               p[["etaL0"]] * d$L0 + p[["etaL1"]] * d$L1))
    expect_equal(d$q0, ifelse(d$A0 == 1, d$e0, 1 - d$e0))
    expect_equal(d$q1, ifelse(d$A1 == 1, d$e1, 1 - d$e1))
  }
  random <- longwr_simulate(10, "randomized", 42)
  expect_equal(random$q0, rep(0.5, 10))
  expect_equal(random$q1, rep(0.5, 10))
  expect_equal(1 / (random$q0 * random$q1), rep(4, 10))
  null <- attr(longwr_simulate(10, "null", 42), "dgm")$parameters
  expect_equal(unname(null[c("deltaA", "betaA0", "betaA1", "gammaA0", "gammaA1")]), rep(0, 5))
  poor <- attr(longwr_simulate(10, "poor_overlap", 42), "dgm")$parameters
  expect_equal(unname(poor[c("alphaL", "etaL0", "etaL1", "etaA")]), c(1.5, 0.7, 1.5, 1))
})

test_that("custom coefficients are validated and affect the DGM", {
  d <- longwr_simulate(10, list(alpha0 = 2, alphaL = 0), 42)
  expect_equal(d$e0, rep(plogis(2), 10))
  expect_identical(attr(d, "dgm")$scenario, "custom")
  for (bad in list(0, 2.5, Inf, NA, "10", c(1, 2)))
    expect_error(longwr_simulate(bad), "n must")
  for (bad in list(-1, 1.5, NA, Inf, "42")) expect_error(longwr_simulate(5, seed = bad), "seed")
  for (bad in list("po", list(), list(alpha0 = Inf), list(foo = 2),
                   list(alphaL = 1, alphaL = 2), list(1), list(alpha0 = 1:2)))
    expect_error(longwr_simulate(5, bad), "scenario")
  expect_error(longwr_simulate(100, list(alphaL = .Machine$double.xmax), 42), "nonfinite logit")
  expect_equal(observed_probability(c(0, 1), c(40, -40)), rep(plogis(-40), 2))
  expect_true(all(observed_probability(c(0, 1), c(40, -40)) > 0))
})

test_that("very small representable probabilities survive the inverse logit", {
  tiny <- observed_probability(c(0, 1), c(710, -710))
  expect_true(all(tiny > 0))
  expect_equal(log(tiny), rep(-710, 2))
  expect_identical(observed_probability(1, -800), 0)
})

test_that("feedback draws updated covariates and terminal outcomes in temporal order", {
  before <- .Random.seed
  on.exit(assign(".Random.seed", before, envir = .GlobalEnv))
  d <- longwr_simulate(20, seed = 42)
  set.seed(42)
  l0 <- rnorm(20)
  a0 <- rbinom(20, 1, plogis(0.6*l0))
  l1 <- 0.5*l0 + 0.6*a0 + rnorm(20)
  a1 <- rbinom(20, 1, plogis(0.4*a0 + 0.3*l0 + 0.7*l1))
  b <- rbinom(20, 1, plogis(-1 + 0.5*l0 + 0.6*l1 - 0.5*a0 - 0.5*a1))
  y <- -0.4*l0 - 0.5*l1 + 0.5*a0 + 0.5*a1 + rnorm(20)
  expect_equal(d$L0, l0)
  expect_equal(d$A0, a0)
  expect_equal(d$L1, l1)
  expect_equal(d$A1, a1)
  expect_equal(d$B, b)
  expect_equal(d$Y, y)
})
