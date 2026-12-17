# longWR development plan

Work through one milestone at a time. Run tests after each implementation step
and record commands, results, discrepancies, and decisions in
[AI_USAGE.md](AI_USAGE.md). Use [SPEC.md](SPEC.md) as the source of truth for
the 11 versus 00 estimand, scope, and release gates.

| Phase | Target | Acceptance criteria |
| --- | --- | --- |
| 0. Environment and scaffold | Nov 22 | Inspect R, Git, and development packages. Resolve missing dependencies and verify the namespaces. Initialize local Git, package metadata, documentation, and a testthat harness. Install and load the scaffold in a fresh R process and run the smoke test. |
| 1. Data contract and direct estimator | Nov 24–30 | Validate mapped columns, IDs, independent subject rows as a documented input assumption, and required values. Test the direct prioritized comparison with the hand-worked WR of 4 and normalized masses of 12/21, 3/21, and 6/21. Cover ties, zero win or loss, absent regimes, invalid weights, scaling, row order and ID alignment, and large weights. Return the specified statuses and regime and pair counts. |
| 2. Simulator and sequential weights | Nov 24–30 | Generate reproducible synthetic data and known observed-treatment probabilities for all specified scenarios. Fit both logistic models over all histories, reconstruct stage and cumulative weights, and preserve ID alignment. Exercise all four histories in a working example with custom column mappings. Test model diagnostics, including warning and failure paths. |
| 3. Longitudinal weight diagnostics | Dec 1–7 | Verify history and overlap tables, SMD and ESS arithmetic, final-regime baseline comparisons, failed-fit and invalid-weight handling, and the balance, overlap, and weights views. |
| 4. Simulation validation, documentation, and reproducible study | Dec 8–13 | Generate independent interventional truth, verify the analytic null and shared truth where applicable, and report estimator performance, Monte Carlo precision, failures, and denominators. Document the six public functions, assumptions, and estimand. Include a custom-mapping example and an end-to-end vignette with the manual WeightIt and WINS workflow. Record scenario settings, seeds, versions, and runtimes for the final study. Verify examples, installation, testthat, and package checks across supported platforms. |
| 5. Release readiness | Dec 14–17 | Confirm package name availability, current CRAN policies, approved attribution, a real maintainer email, and the license. Build the source tarball and run `R CMD check --as-cran` with no unexpected errors or warnings. Document check results and outstanding notes. Prepare final deliverables and the 5–10 minute video. Publish or submit only with explicit approval. |

The checkpoint is due Nov 23 at 11:59 p.m. Eastern and calls for actual repository
status, a repository link, the proposed change, a feedback request, and a video
plan. The final deliverables are due Dec 17 at 3:30 p.m. Eastern.

After the direct estimator passes its validation gates, consider exact sorted
counting and benchmark equivalence and runtime before enabling it. Treat
bootstrap inference as optional and contingent on coverage validation. Follow
the scope and deferral conditions in the specification.

## Milestone status · November 22, 2026

Phase 0 is complete at local commit `16e29be`. Phase 1 passed its estimator
review on November 22. The Section 8 example gave WR 4 and WINS agreed on
two datasets with weighted and crude analyses. The review corrected ambiguous
ID matching, status precedence, and probability rounding. Verification of the
source archive recorded 298 passing expectations and no failures or skips.
The maintainer approved the author, contact details, GPL-3 license and public
repository URLs. The subsequent macOS arm64 `R CMD check --as-cran` completed
with zero errors, zero warnings, and two notes covering CRAN incoming
(new submission and development version) and external clock verification.
Both manuals and all 298 test expectations passed. Repeat the check on the
release version and complete the planned cross-platform checks before release. Reproduction commands are in [AGENTIC_TUTORIAL.md](AGENTIC_TUTORIAL.md).

## Phase 2 status · November 25, 2026

Phase 2 is complete locally. The simulator implements the four specified
scenarios and validates named coefficient overrides. Both logistic fits use
the full cohort in temporal order. Individual stage and cumulative weights
agree with WeightIt 1.6.0 across the four scenarios. The direct estimator
accepts the weight object by ID, including with custom column mappings and
permuted rows. The package tests and local benchmark are documented in
[AGENTIC_TUTORIAL.md](AGENTIC_TUTORIAL.md). Phase 3 covers history-specific diagnostics.

The Phase 2 source and installed suites each passed 428 expectations, with
zero failures, test warnings, or skips. The macOS arm64 CRAN-style check
reported zero errors, zero warnings, and the same two incoming and clock
notes as Phase 1.


## Phase 3 status · November 25, 2026

Local diagnostics report counts, overlap, weights and ESS, scoped balance,
and fit and data flags. Hand calculations cover both conditional balance
strata and final 11/00 ESS. All three views are available. Scenario checks
and timings are in AGENTIC_TUTORIAL.md. The Phase 4 entry carries forward
interventional truth and Monte Carlo validation, as directed for this
diagnostics-only milestone.

The Phase 3 source and installed suites each passed 526 expectations with
zero failures, test warnings, or skips. The final macOS arm64 CRAN-style
check had zero errors, zero warnings, and two external check notes.

## Phase 4 status · November 25, 2026

Monte Carlo validation is complete for the requested Phase 4 scope.
The study used 500 replications in each of 16 scenario and size cells
and preserved all 32,000 WRs. The two reference distributions each
used one million independent pairs. The entire run, separate truth
audit, five figures, summaries, and reproduction commands are in
[the study directory](study/phase4/README.md).

The final vignette, cross-platform checks, and release preparation
remain pending. See the release gates in SPEC.md before advancing.

The Phase 4 source and installed suites each passed 598 expectations.
The macOS arm64 CRAN-style check reported zero errors, zero warnings,
and two external check notes. A clean repeat of the full experiment
reproduced the complete saved result.

## Phase 0–4 checkpoint · November 30, 2026

Checkpoint target is the existing public [longWR repository](https://github.com/NtMU-GM/longWR)
on main. The pre-push audit verified the three unpublished implementation
commits, the archived study, and the complete 598-expectation source suite.
Phase 5 release preparation remains pending.

## Phase 5 development status

The approved case-deletion analysis added a seventh exported function
(`8012b94`). The worked vignette and software comparisons followed in
`4952a0b`, and reproducible diagnostic figures in `958a470`. The
[tutorial](AGENTIC_TUTORIAL.md) and [verification record](AI_USAGE.md)
describe the documentation candidate and distinguish checks by revision.
The course distribution path is GitHub. The original CRAN and cross-platform
goals above remain separate from the checks completed on this candidate.
