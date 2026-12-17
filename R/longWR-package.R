#' longWR: Win Ratios Under Longitudinal Static Treatment Regimes
#'
#' Compare sustained treatment at both decisions (11) with no treatment
#' at either decision (00). A lower binary adverse-event indicator takes
#' priority over a higher numeric score. Both outcomes must be observed
#' and defined for each independent subject.
#'
#' Fit \code{\link{longwr_weights}} on all four treatment histories and
#' inspect overlap, effective sample size and balance with
#' \code{\link{longwr_diagnostics}}. Pass the weights to
#' \code{\link{longwr_estimate}} for the marginal win ratio under the
#' documented identification assumptions. Unit weights describe the
#' observed 11 and 00 groups. Use \code{\link{longwr_sensitivity}} to
#' compare case deletions with fixed and refitted weights.
#'
#' Generate examples with \code{\link{longwr_simulate}}, assess performance
#' with \code{\link{longwr_validate}} and plot diagnostics or simulation
#' results with \code{\link{plot_longwr}}. For an installation built with
#' vignettes, run \code{vignette("case-deletion", package = "longWR")}.
#' @keywords internal
"_PACKAGE"
