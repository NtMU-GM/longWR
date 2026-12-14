# AI usage log

Record the prompt, agent actions, commands and observed results, failures and
recoveries, and any decisions requiring student review for each milestone.

## 2026-11-22 · Phase 0

### Prompt

> Read AGENTS.md and SPEC.md completely.
>
> Execute Phase 0 only:
>
> 1. Inspect the development environment, including R, Git, and required R packages.
> 2. Identify and resolve missing dependencies.
> 3. Initialize the longWR R package structure.
> 4. Initialize the local Git repository.
> 5. Create DEVELOPMENT_PLAN.md with milestones and acceptance criteria.
> 6. Initialize AI_USAGE.md to document the agentic coding process.
> 7. Verify that the initial package can be loaded successfully.
>
> Do not implement any statistical methods yet.
> Do not push to GitHub.
>
> Report completed tasks, verification results, remaining issues, and
> recommended next steps before proceeding to Phase 1.

### Actions and decisions

- Codex read both project instructions in full and inspected the workspace and
  adjacent project files. The original proposal document is in the parent
  directory. No legacy package checkout was identified there.
- Initialized the local repository on `main` and selected `0.1.0.9000` as the
  scaffold version ahead of the specification's 0.1.0 release target.
- Added package-level documentation and a namespace smoke test. Author and
  maintainer fields await approved attribution and contact details. The
  license field is provisional pending a license decision.
- Used a Git- and build-ignored `.r-library/` for additional R dependencies.

### Environment and verification

- Inspected R and Rscript 4.4.1 (macOS arm64), Git 2.51.0, and Pandoc 3.12.
  The existing R library provided stats 4.4.1, roxygen2 7.3.2, ggplot2 4.0.0,
  knitr 1.51, rmarkdown 2.30, and pkgload 1.4.0.
- The sandbox blocked writes to `.git` and the initial package index was
  inaccessible. With escalation, `git init --initial-branch=main` succeeded
  and CRAN installed testthat 3.3.2, WeightIt 1.6.0, WINS 1.5.1, and their
  indexed dependencies. CRAN's binary index omitted gsl for R 4.4. Installed
  the [official macOS arm64 binary for gsl 2.1-8](https://cloud.r-project.org/bin/macosx/big-sur-arm64/contrib/4.4/gsl_2.1-8.tgz)
  directly into `.r-library/`.
- Loaded every inspected R namespace and verified that
  `WeightIt::weightitMSM` and `WINS::win.stat` are available. Statistical
  reference comparisons are scheduled for Phase 3.
- `R_LIBS_USER="$PWD/.r-library" R CMD INSTALL --install-tests .` succeeded.
  In a fresh `Rscript --vanilla` process, `library(longWR)` loaded version
  0.1.0.9000. The first smoke test failed because `getNamespaceName()`
  returned a named character vector. After removing the name before
  comparison, the installed test run reported one pass and zero failures.
  `testthat::test_local(".", reporter = "summary")` also passed. R emitted
  a startup warning that testthat was built under R 4.4.3.
- `R CMD build` succeeded in a temporary directory. The source archive
  contained the package files and tests and excluded the local R library
  and project-only records.
- Confirmed the new Git repository is on `main` with no commits or remotes.

### Student review

Student review has not yet been recorded. The next review should confirm that
the milestone gates match the specification and that the local test commands
are reproducible. The user will need to supply approved author and maintainer
details before release.

## 2026-11-22 · Phase 1

- Codex (GPT-6.2-astra) worked from the user's request to checkpoint the
  scaffold, implement shared schema validation and the direct weighted
  estimator, test the Section 8 example, generate help, and stop after Phase 1.
- Read AGENTS.md, SPEC.md, and DEVELOPMENT_PLAN.md. Verified the Git exclusions
  for the local library, package tarball, check directory, and R history.
  Committed the scaffold locally as `16e29be` before implementing the module.
- Validated all mapped rows before selecting regimes. Chose positional numeric
  weights with optional ID names and ID matching for a weight object containing
  `id` and `w`. Zero-weight subjects still contribute to observed counts.
  Implemented separate log-scale mass sums for wins, losses, and ties to retain
  small categories and distinguish structural zeros from floating-point limits.
- Ran the schema tests first, reran the source suite during implementation,
  regenerated the function help and namespace with roxygen2, and installed
  with tests. Roxygen initially skipped the hand-authored package overview.
  Converted it to generated documentation and reran roxygen2 successfully.
- The installed help example returned 4. WINS 1.5.1 reproduced the weighted
  WR of 4, crude WR of 2, and directional probabilities on the Section 8 data.
  The final installed suite reported 153 passing expectations, 0 failures,
  0 test warnings, and 0 skips. R separately reported that testthat was built
  under R 4.4.3 on this R 4.4.1 installation.
- The tutorial records reproducible commands and review exercises. Independent
  student review of this implementation is pending.

### Phase 1 review before Phase 2

The user asked Codex (GPT-6.2-astra) to audit the existing estimator, add
independent and boundary tests, improve comments and help, correct verified
defects, and commit Phase 1 locally. Student review of the changes is pending.

- Re-read all three governing documents. Traced 11/00 selection, binary-first
  comparison, per-regime normalization, category probabilities, and WR against
  sections 2.4 and 8. The original 153 expectations passed before edits.
- Reproduced duplicate weight fields silently selecting the first vector and
  distinct numeric IDs printing as the same weight name. Reject ambiguous
  names and lossy mixed ID conversions while retaining exact numeric keys.
  Also reject a matrix of factor IDs before converting factor levels to text.
- Reproduced an invalid weight masked by an absent regime and a positive
  probability underflow masking a structural zero. Validate all supplied
  weight values first and preserve a one-sided status with the underflow in
  its reason. Renormalize the three log masses as a partition to correct an
  observed all-tie probability of 1.0000000000000002. The first round of
  regression tests recorded nine failed expectations before these fixes.
- Verified crude WR 2 and weighted WR 4 for the manual fixture. WINS 1.5.1
  agreed for both methods on two fixtures, including interleaved arms of
  unequal size. WINS checks use digit 12 and tolerance 1e-10. A separate
  expanded-frequency comparison checked all 81 assignments of three outcome
  levels to four subjects. Tested a pair count above 32-bit integer range
  using a zero-weight regime to avoid enumerating billions of pairs.
- Generated roxygen help, ran the source suite, built the tarball and installed
  it into a temporary library. A path assertion initially compared the macOS
  temporary-directory alias with its resolved path. The rerun compared both
  resolved paths and verified the installed copy. Rd checks, documentation
  consistency and code-usage checks reported no issues. The installed example
  returned 4. The installed suite reported 298 passes, 0 failures, 0 test
  warnings, and 0 skips. R 4.4.1 separately warned that testthat was built
  under 4.4.3.
- Both the preliminary check with `--no-manual` and the final standard
  `R CMD check` stopped with one missing-metadata error for Author and
  Maintainer. License remains TBD. Verification was local on macOS arm64.
- The project-library reinstall encountered a leftover installation lock with
  empty staging directories. Moved the lock aside and installed the verified
  tarball locally. The project-library test run also passed all 298 expectations.

### Approved metadata and CRAN-style check · November 22, 2026

The maintainer approved the author name, email, GPL-3 license and existing
public repository. Codex (GPT-6.2-astra) updated DESCRIPTION, regenerated the
package overview, and verified the installed Author, Maintainer, License, URL
and BugReports fields. The checkout's LICENSE matches the public repository's
Git blob `f288702d2fa16d3cdf0035b15a9fcbc552cd88e7`. R distributes the GPL-3
text, so the package archive declares the standard license in DESCRIPTION.

The first online `R CMD check --as-cran` completed with four notes. The macOS
system Tidy from 2006 rejected HTML5 markup and the check directory contained
a residual installation lock. Installed HTML Tidy 5.8.0 via Homebrew and V8
8.0.1 in the local R library for documentation checks, then checked the same
tarball in a fresh directory. The PDF and HTML manuals, examples, installation
and 298 test expectations passed, including WINS checks.

The final macOS arm64 check under R 4.4.1 reported 0 errors, 0 warnings and
2 notes. CRAN incoming reported a new submission and the large component in
the planned development version 0.1.0.9000. Keep the planned 0.1.0 version for
release. R could not verify current time against its external service. A
separate inspection of all 18 archive entries found zero future timestamps
relative to the local clock. The timestamp check was enabled on both runs.

### Phase 0 and Phase 1 efficiency and documentation audit · November 22, 2026

The user asked Codex (GPT-6.2-astra) to audit the scaffold and all existing
Phase 1 code under the updated AGENTS.md, retain the direct algorithm and
public interface, profile before refactoring, and include the project
instructions in the local commit. The agent read AGENTS.md and SPEC.md in
full, inspected the namespace, package documentation, internal helpers,
estimator, tests, and installation/check setup. Independent human review of
the audit is pending.

- Phase 0 has package metadata, help, and a test harness. The only runtime
  analysis entry point is the Phase 1 estimator. Full-cohort ID validation
  and weight alignment precede regime selection. Schema validation's repeated
  column-name scans and data-frame growth had small absolute timings on the
  measured examples. The audit retained those validation paths.
- Before editing, a 1 ms Rprof sample of ten calls on a 4,000-row cohort
  attributed about 47% of samples to log-mass summation (inclusive). The
  original implementation allocated 82.1 MiB cumulatively per call. Keep
  log-sum-exp to preserve tiny positive masses and structural zeros.
  Move repeated binary-event comparisons outside the per-subject loop.
  Directly sum the weights selected by each logical category and keep the
  original summation order. Document the pair-loop time and workspace bounds
  in the exported help and link to the worked example from package help.
- Timed seven warmed calls per version at each of three sizes and measured
  allocations separately. At four million pairs the median went from 109
  to 77 ms and allocations from 324.5 to 232.5 MiB. The tutorial includes
  all three results, the fixture, and reproduction commands.
- Compared complete results to commit dc62307 with R's identical() on all
  three benchmark fixtures and 512 small fixed-seed datasets. These used
  crude, zero, integer, and extreme finite weights and exercised all seven
  result statuses. Every comparison passed.
- Ran the source suite after the loop change and again after regenerating
  the help. Built the tarball and ran an online R CMD check --as-cran under
  macOS arm64 with R 4.4.1. All 298 expectations passed, including the WINS
  comparisons, with zero failures, test warnings, or skips. The source test
  runner separately reported that testthat was built under R 4.4.3. Examples
  and both manuals passed. Check status was 0 errors, 0 warnings and 2 notes
  for CRAN incoming (new submission and development version) and inability
  to verify the external clock.
- Moved the estimator link into the package overview text so roxygen also
  retains the existing repository links. Rebuilt and rechecked the final
  archive. A stale local installation lock contained empty staging directories.
  Moved it aside, installed the archive in the project library, and confirmed
  all 298 installed expectations passed. Executed the tutorial benchmark
  block separately and reproduced the allocation totals and exact comparisons.

### GitHub checkpoint publication · November 23, 2026

The maintainer authorized publication of completed Phases 0 and 1 to the
existing public repository. Codex (GPT-6.2-sol) fetched its two commits,
audited both histories, and reconciled the independently initialized branches
with a merge. The GPL-3 license matched in both trees. The merge retained both
sets of ignore rules and clarified the current estimator and installation
instructions in README.md.

The pre-publication audit reviewed six commits and 48 distinct tracked blobs.
The scan found no credential patterns, absolute personal filesystem paths,
tracked local libraries, or generated build and check artifacts. Local commit
metadata uses the approved public maintainer address. The pre-existing remote
history already contains an institutional author address. The source suite
passed 298 expectations with zero failures, test warnings, or skips. R
separately reported the testthat build-version warning documented above.

### Phase 2 · November 25, 2026

The maintainer requested the two-decision simulator and unstabilized
sequential weights, verification against WeightIt, and a local commit.
Codex (GPT-6.2-sol) read AGENTS.md, SPEC.md and DEVELOPMENT_PLAN.md.
Independent student review of the implementation is pending.

- Returned simulated rows in the existing wide schema with true assignment
  probabilities and DGM metadata. The four named scenarios use the specified
  coefficients. Custom lists override feedback coefficients. Explicit seeds
  restore the caller's .Random.seed binding. The help describes the R
  Box-Muller generator's separate cached draw.
- Reused schema validation and the direct estimator's keyed-weight contract.
  Fit both logistic models over the full cohort. Stored original-scale
  inverse probabilities and cumulative weights. Fit problems and boundary
  signals are recorded per stage. Rank-deficient or nonconverged stages
  yield unusable weights. Near-boundary fits and realized probabilities
  below 0.01 are flagged without truncation. When R 4.4.1's ordinary
  inverse logit returned zero for a representable subnormal probability,
  switched to evaluating the signed predictor with log.p and exponentiating.
- Tested the simulator and weights separately, then reran the whole suite
  after generating roxygen2 help. The source suite passed 428 expectations
  with zero failures, test warnings, or skips. The local test runner
  separately reported that testthat was built under R 4.4.3. Verified an
  analytical cell-count example and the exact feedback draw order. Compared
  the individual stage and cumulative weights to WeightIt 1.6.0 across
  4,000 subjects. The largest relative cumulative discrepancy was 8.66e-15.
  On a separate 400-row synthetic fixture, WINS 1.5.1 agreed with the fitted
  sequential WR of 1.378178385642917 within 1e-10.
- The tutorial records scenario history counts, observed-probability minima
  and median timings of seven runs. At n = 10,000, simulation took about
  2 ms and fitting took 12 ms with one baseline and one updated covariate on
  this arm64 Mac. These timings cover simulation and fitting separately
  and exclude the direct estimator.
- Built the final source tarball after updating README.md and ran
  R CMD check --as-cran on macOS arm64 with R 4.4.1. It passed all 428
  installed expectations, examples, and both manuals. Result was 0 errors,
  0 warnings, and 2 notes covering the new submission and development
  version, and inability to verify the external clock.

### Phase 3 · Longitudinal weight diagnostics · November 25, 2026

The maintainer requested the Section 5 diagnostics and three descriptive
plot views, with hand verification and a local commit. Codex (GPT-6.2-sol)
read AGENTS.md, SPEC.md, and DEVELOPMENT_PLAN.md. Independent student
review of the new implementation is pending.

- Reused the schema and factored out the existing keyed weight alignment
  and chronological history counts. The first test run caught a stale
  reference to the moved ID vector and a changed error-message match.
  Fixed both and reran the unchanged Phase 0–2 suite successfully.
- Added fitted treatment-one probabilities to new weight objects. Earlier
  objects reconstruct scores from the realized probabilities and report
  that source. This preserves tiny fitted scores for newer objects when
  realized probabilities round to one.
- Used the square root of the mean of the two unweighted sample variances
  as the fixed SMD denominator for each comparison. Group means and ESS
  use scaled weights. Invalid groups retain labelled descriptive rows.
  Failed fits retain the crude and available stage-specific comparisons,
  while their model warnings and failure reasons are exposed in the result.
- Verified history-specific SMDs and ESS by hand, including ESS 25/13 in
  history 00. Compared regime ESS independently with WeightIt 1.6.0 in all
  four scenarios. Existing WeightIt and WINS checks still passed. Exercised
  empty, singleton and zero-variance groups, failed models, extreme weights
  and ID permutations. The tutorial records the four scenario results and
  median elapsed times of 16, 23 and 120 ms at 1,000, 10,000 and 100,000 rows.
- Rendered and inspected all three views. The local Cairo device could
  not load its X11 libraries, so PDF rendering and rasterized previews
  were used for inspection. A fallback Rplots.pdf appeared in the first
  archive and triggered a top-level-file NOTE. Moved it to temporary
  storage, excluded that generated filename from Git and R builds, and
  rebuilt the source archive. The checked-in tests use a null PDF device.
- The source and installed suites each passed 526 expectations with zero
  failures, test warnings, or skips. The source run separately warned
  that testthat was built under R 4.4.3. The final macOS arm64 check with
  R 4.4.1 passed the examples and both manuals, with zero errors, zero
  warnings, and two notes for CRAN incoming and external clock verification.

### Phase 4 · Monte Carlo statistical validation · November 25, 2026

The maintainer requested independent interventional truth and a full
Monte Carlo study before release work. Codex (GPT-6.2-sol) read AGENTS.md,
SPEC.md, and DEVELOPMENT_PLAN.md. Independent student review of this
implementation is pending.

- Factored the structural covariate and endpoint equations into shared
  helpers. The simulator's fixed-seed draw-order test still passes.
  Interventional outcomes use independent draws for 11 and 00. The
  analytical null sets reference WR to 1, and the empirical null draw
  independently checks the result. Identical interventional distributions
  share truth. The RNG uses distinct substreams for reference groups and
  a separate stream for observed cohorts.
- Reused each observed cohort for the four estimators. The two fitted
  methods share the stage-0 fit. The separate omit-L1 fit changes only
  stage 1. Kept fit and estimate statuses in the raw records and used
  explicit denominators for finite and log-scale metrics.
- The first pilot install lacked the regenerated export. Regenerated the
  namespace and help, then the 160-cohort pilot ran in 4.037 s. Its Rprof
  sample attributed about 88% of time to the direct estimator, and Rprofmem
  counted 286.8 MiB of cumulative allocation on one 3,000-subject
  poor-overlap cohort. The sandbox blocked a system query from macOS
  time, so collected full process resources through an approved command.
- Estimated shared reference WR 1.748212 (MCSE 0.003634). The empirical
  null WR was 0.997755 against exact WR 1. The independent audit integrated
  the endpoint draws conditionally on fresh covariate pairs and agreed.
  The study kept all 32,000 requested estimates, all positive and finite.
  Poor overlap at 200 subjects showed lower raw-WR RMSE for omit-L1 than
  sequential weighting, alongside larger bias and worse log-WR RMSE.
- Generated and visually inspected all five 300 dpi plots. Fixed ggplot2
  warnings from attaching unused manual scales. The first CRAN-style
  check caught a non-ASCII plot label and an unused utils entry. Escaped
  the label and removed the redundant Imports entry before a fresh check.
- An edit to the study runner while the first full process was reading
  the script caused a parse error after saving the full study. Started
  a fresh run with the finalized script and saved the first study separately
  for exact comparison.
- The clean full rerun exited successfully and reproduced the whole
  first study object exactly. It took 195.864 s in R and 196.59 s
  wall clock including startup and output. Maximum resident set size
  was 588,693,504 bytes. Independently recomputed performance metrics
  for all 64 cells from the raw replicate records.
- Source and installed suites each passed 598 expectations with zero
  failures, test warnings, or skips. The source runner separately
  warned about the testthat build version under R 4.4.1. The final
  macOS arm64 R CMD check --as-cran had zero errors, zero warnings,
  and two notes for CRAN incoming and external clock verification.

### Phase 0–4 GitHub checkpoint · November 30, 2026

The maintainer authorized publishing the completed development checkpoint to
the existing public repository. Codex (GPT-6.2-sol) fetched origin/main
and verified it was an ancestor of local main. The audit covered the three
unpublished implementation commits and 63 changed file versions, including
the serialized synthetic study object and figure metadata. It found no
credential patterns, personal filesystem paths, tracked local R libraries,
or build and check artifacts. The study session log retains standard macOS
BLAS and LAPACK paths as environment provenance.

The full source suite passed 598 expectations with zero failures, test
warnings, or skips. R 4.4.1 separately reported the existing testthat
build-version warning. The archived study audit verified all 32,000
estimates and recomputed the metrics for all 64 cells. This checkpoint
updates documentation and reuses the verified Phase 4 study and CRAN-style
check. The Phase 4 check had zero errors, zero warnings, and two notes.

## Phase 5 · Case-deletion sensitivity

The maintainer approved Option B and asked Codex (GPT-6.2-sol) to implement
separate fixed-weight and refitted-weight deletions without changing the
estimand or committing the work. The Phase 5 decision document defined the
method, output and acceptance checks. The local implementation started from
`807565d` and retained the existing schema, weight fit and pair estimator.

- Added `longwr_sensitivity()` for full-cohort and selected-ID scans. The
  function aligns the original weights by ID, starts each deletion from
  the original cohort, and refits both models on all remaining subjects.
  It retains the two estimate statuses and reasons plus the refit diagnostics.
  Log changes, ranks and crossings require the relevant usable estimates.
- Verified hand-calculated fixed weights and replicated one refit with
  independent logistic fits and explicit pair enumeration. Tests cover ID
  alignment, custom column mappings, switchers, empty regimes, failed
  fits, zero, infinite and undefined WRs, ties in rank, and strict crossings.
- Sourced the implementation at `807565d` separately and ran a manual
  deletion loop for the 1,000-subject poor-overlap cohort at seed 615.
  Original WR was 1.632667403011. Fixed and refitted WRs were respectively
  1.415843312001 and 1.447949182588 for ID 10, 1.533751998655 and
  1.577854400428 for ID 372, and 1.632667403011 and 1.666279916003
  for ID 552. Both WR vectors and the estimate and fit statuses matched
  exactly across the full scan. The refitted range was 1.447949 to 1.666280.
  All 268 switchers kept the original fixed-weight WR. The largest difference
  between refitted values for the three IDs after row reversal and ID matching
  was 8.22e-15. The full scan took 10.483 s and the three-ID call took 0.046 s
  on macOS arm64 with R 4.4.1.
- WeightIt 1.6.0 matched individual refitted weights for the three IDs
  within 9.33e-15 relative difference. Using those weights, WINS 1.5.1
  matched the fixed and refitted WRs within 2.91e-14 absolute difference.
- The source and installed test suites each passed 683 expectations,
  including 85 for sensitivity. There were zero failures, test warnings
  or skips. R separately reported the existing testthat build-version
  warning. `R CMD check --no-manual` returned Status OK and ran the new help
  examples. Repository indexes were inaccessible during the dependency check,
  which completed with local dependencies. The full vignette and human
  review are pending.

## Phase 5 · Case-deletion vignette

At the maintainer's request, Codex built an English vignette showing why
deleting a subject with zero outcome pairs can change the refitted WR.
On the same cohort, WeightIt reproduced all 1,000 cumulative weights,
BuyseTest and WINS reproduced the original WR, and cobalt reproduced both
within-history SMDs. Codex reran the comparison script and reproduced
the saved CSV exactly. Both README examples and the vignette ran against
a clean installation. All 683 test expectations passed, and
`R CMD check --no-manual` returned OK. These checks were performed by
Codex. Independent human verification has not been reported.
