# Custom scenarios override selected feedback coefficients.
simulation_parameters <- function(scenario) {
  params <- c(alpha0 = 0, alphaL = 0.6, eta0 = 0, etaA = 0.4,
              etaL0 = 0.3, etaL1 = 0.7, deltaL = 0.5, deltaA = 0.6,
              beta0 = -1, betaL0 = 0.5, betaL1 = 0.6, betaA0 = -0.5, betaA1 = -0.5,
              gamma0 = 0, gammaL0 = -0.4, gammaL1 = -0.5, gammaA0 = 0.5, gammaA1 = 0.5)
  if (is.list(scenario)) {
    keys <- names(scenario)
    scalar <- function(x) plain_number(x) && length(x) == 1L && is.finite(x)
    if (!length(scenario) || is.null(keys) || anyDuplicated(keys) ||
        !all(keys %in% names(params)) || !all(vapply(scenario, scalar, logical(1)))) {
      stop("Custom scenario must be a named list of distinct, finite scalar coefficient overrides.")
    }
    params[keys] <- unlist(scenario, use.names = FALSE)
    return(params)
  }

  if (!is.character(scenario) || length(scenario) != 1L || !is.null(dim(scenario)) ||
      !scenario %in% c("feedback", "randomized", "null", "poor_overlap")) {
    stop("scenario must be feedback, randomized, null, poor_overlap, or a parameter list.")
  }
  switch(scenario,
         randomized = { params[c("alphaL", "etaA", "etaL0", "etaL1")] <- 0 },
         null = { params[c("deltaA", "betaA0", "betaA1", "gammaA0", "gammaA1")] <- 0 },
         poor_overlap = {
           params[c("alphaL", "etaL0", "etaL1", "etaA")] <- c(1.5, 0.7, 1.5, 1)
         })
  params
}

# Use the opposite logit for a realized zero to retain small probabilities
# even when the probability of a one rounds to 1. Evaluate on the log scale
# first so inverse-logit evaluation retains representable subnormal values.
observed_probability <- function(treatment, logit) {
  exp(stats::plogis((2 * treatment - 1) * logit, log.p = TRUE))
}

# Reuse the structural equations for observed and interventional outcomes.
# Draws stay in the same order in the observational simulator.
simulation_logit <- function(x) {
  if (any(!is.finite(x))) stop("Simulation parameters produced a nonfinite logit.")
  x
}

simulate_updated <- function(L0, A0, params) {
  with(params, deltaL * L0 + deltaA * A0 + stats::rnorm(length(L0)))
}

simulate_endpoints <- function(L0, L1, A0, A1, params) {
  with(params, {
    logit_b <- simulation_logit(beta0 + betaL0 * L0 + betaL1 * L1 + betaA0 * A0 + betaA1 * A1)
    B <- stats::rbinom(length(L0), 1, stats::plogis(logit_b))
    Y <- gamma0 + gammaL0 * L0 + gammaL1 * L1 + gammaA0 * A0 + gammaA1 * A1 +
      stats::rnorm(length(L0))
    if (any(!is.finite(Y))) stop("Simulation parameters produced a nonfinite score.")
    list(B = B, Y = Y)
  })
}

simulation_integer <- function(x, minimum) {
  plain_number(x) && length(x) > 0L && all(is.finite(x)) &&
    all(x >= minimum & x <= .Machine$integer.max & x == floor(x))
}

#' Simulate two sequential treatments and prioritized outcomes
#'
#' Generate independent synthetic subjects in temporal order. Baseline
#' covariate L0 is standard normal. The updated covariate L1 depends linearly
#' on L0 and A0 with independent standard normal noise. Treatments and the
#' adverse event B follow Bernoulli models with logistic links. The continuous
#' score Y has a linear mean and independent standard normal noise. The two
#' terminal means use both treatments and both covariates.
#'
#' @param n Positive whole number of subjects, up to the R integer limit.
#' @param scenario One of `"feedback"`, `"randomized"`, `"null"`, or
#'   `"poor_overlap"`. Feedback has treatment-confounder feedback through L1.
#'   Randomized uses independent fair assignments. Null removes treatment effects
#'   on L1 and both endpoints. Poor overlap strengthens treatment predictors.
#'   A named list can override any subset of the feedback coefficients shown
#'   in the `dgm` attribute. Supply one finite numeric value per coefficient.
#' @param seed NULL to use and advance the current RNG stream, or a nonnegative
#'   whole number up to the R integer limit. An explicit seed uses the current
#'   RNG kind and restores the caller's previous `.Random.seed` binding.
#'   R's Box-Muller normal generator also caches a draw outside that binding.
#' @return A data frame with columns `id` (row ID), `A0` and `A1` (binary
#'   decisions), `L0` and `L1` (covariates), `B` and `Y` (terminal outcomes),
#'   `e0` and `e1` (true probabilities of assignment to 1 at each decision),
#'   and `q0` and `q1` (true probabilities of the realized assignments).
#'   The `dgm` attribute lists `scenario` (name or `"custom"`), `parameters`
#'   (actual coefficients), `seed`, and `rng_kind`.
#' @examples
#' d <- longwr_simulate(100, "feedback", seed = 42)
#' head(d[c("id", "A0", "A1", "q0", "q1")])
#' @md
#' @export
longwr_simulate <- function(n = 1000, scenario = "feedback", seed = NULL) {
  if (length(n) != 1L || !simulation_integer(n, 1))
    stop("n must be a positive whole number within R's integer range.")
  params <- simulation_parameters(scenario)
  if (!is.null(seed)) {
    if (length(seed) != 1L || !simulation_integer(seed, 0)) stop("seed must be NULL or a nonnegative integer.")
    previous <- get0(".Random.seed", envir = .GlobalEnv, inherits = FALSE)
    on.exit({
      if (is.null(previous)) rm(".Random.seed", envir = .GlobalEnv)
      else assign(".Random.seed", previous, envir = .GlobalEnv)
    })
    set.seed(seed)
  }

  coefficients <- as.list(params)
  data <- with(coefficients, {
    L0 <- stats::rnorm(n)
    logit0 <- simulation_logit(alpha0 + alphaL * L0)
    e0 <- observed_probability(1, logit0)
    A0 <- stats::rbinom(n, 1, e0)
    L1 <- simulate_updated(L0, A0, coefficients)
    logit1 <- simulation_logit(eta0 + etaA * A0 + etaL0 * L0 + etaL1 * L1)
    e1 <- observed_probability(1, logit1)
    A1 <- stats::rbinom(n, 1, e1)
    outcome <- simulate_endpoints(L0, L1, A0, A1, coefficients)
    data.frame(id = seq_len(n), A0, A1, L0, L1, B = outcome$B, Y = outcome$Y, e0, e1,
               q0 = observed_probability(A0, logit0),
               q1 = observed_probability(A1, logit1))
  })
  attr(data, "dgm") <- list(scenario = if (is.list(scenario)) "custom" else scenario,
                            parameters = params, seed = seed, rng_kind = RNGkind())
  data
}
