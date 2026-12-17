# How I used AI to build longWR

**Mingyuan Kang · BIOSTAT 615 · Fall 2026**

## 1. Tools

| Tool | Models | How I used it |
|---|---|---|
| ChatGPT | GPT-6.2 Sol, GPT-6.2 Astra | I worked with ChatGPT to refine my research question, plan each stage and write prompts for Codex. It also reviewed Codex’s work and helped me draft `AI_USAGE.md`. |
| Codex in VS Code | GPT-6.2 Astra, GPT-6.2 Sol, GPT-6 | Codex wrote most of the R code, automated tests and documentation. It ran simulations, fixed bugs and handled Git commits and merges. I approved pushes to GitHub. |
| Gemini | Neon | I occasionally asked Gemini for a second opinion on plans from ChatGPT or Codex. |

## 2. Workflow

My proposal for IPTWWinDiag focused on simulations and plots. I wanted to see how poor overlap and extreme weights affected the win ratio (WR) after inverse probability of treatment weighting (IPTW). I asked ChatGPT to challenge my plan one question at a time. We discussed what WINS already did and how much I could finish in a semester.

Professor Kang raised the same question about WINS in his feedback on my proposal. WINS could already calculate the WR if I supplied the weights. After talking it over with ChatGPT, I decided to focus on estimating those weights in a longitudinal study. A patient’s response to the first treatment could affect both the next treatment decision and the outcome.

By the checkpoint, longWR could compare patients treated at both visits with those treated at neither. I still had to supply the weights, so I asked Codex to add sequential IPTW to address time-varying confounding.

I put the statistical requirements in `SPEC.md` and worked with ChatGPT to draft one prompt per milestone. My first prompt to Codex included the line “Do not implement any statistical methods yet.” At that point, I just wanted the package to install and load.

In `AGENTS.md`, I asked Codex to test each change and compare results with WINS and WeightIt where applicable. After each stage, I sent Codex’s report and test results to ChatGPT for an independent review. Sometimes I consulted Gemini before deciding what to change, what to retest and when to move on.

## 3. Representative Episodes

**Two fields named `w`.** All 153 initial checks passed. Before starting the simulator, I asked Codex to audit the estimator. It found that the function silently used the first of two fields named `w`. Codex changed it to reject the input and added a regression test.

**A failed Monte Carlo run.** I asked Codex to compare four estimators with a separately calculated reference WR. The first full run saved its results and then stopped with a parse error. The script had changed while R was reading it. Codex kept the output and reran the final script. The two runs matched exactly. Codex also recomputed all 64 summaries from the 32,000 estimates.

**Why I added case deletion.** At the checkpoint, I asked about adding an Rcpp benchmark. Professor Kang thought the R code was probably fast enough and asked what longWR offered someone already using WeightIt and WINS.

Together, those packages reproduced the WR on the test data. That brought me back to my original concern about extreme weights. Would the largest weights identify the most influential patients?

I asked Codex to add a case-deletion sensitivity analysis. When Codex removed patients 10, 372 and 552 one at a time, the refitted weights matched WeightIt and the WRs matched WINS to numerical precision.

## 4. Division of Labor

I chose to include patients from all four treatment histories in the weight models, even those who switched treatment and contributed no outcome pairs. I asked for two estimates after each deletion. Holding weights fixed isolates the effect of losing pairs. Refitting both models also lets the other patients’ weights change.

Codex implemented both versions and wrote the automated tests. I reviewed the simulation results, decided what to verify in R and interpreted the balance diagnostics and deletion rankings.

## 5. Verification

I decided which results to verify and worked with ChatGPT on the R scripts in `verification/`. I ran the checks myself and compared the output with my own calculations.

The four-patient example was small enough to work through each pair. Two wins, one loss and one tie gave an expected WR of 2.00 with equal weights and (8 + 4) / 3 = 4.00 with unequal weights. I used `stopifnot()` to confirm that `longwr_estimate()` returned both values.

For the duplicate-field test, I put both sets of weights in one list under the name `w`. Either answer would have looked plausible. I confirmed that the function stopped with an error requiring exactly one `w` field.

Of 1,000 simulated patients (`poor_overlap`, seed 615), 318 received treatment at neither visit. I calculated their effective sample size with `sum(w00)^2 / sum(w00^2)` and got 31.90, the same as longWR.

To check balance at the second visit, I calculated the weighted standardized mean difference for `L1` using a separate R function. The overall value (+0.01) hid differences in opposite directions. I got +0.21 for patients untreated at the first visit and −0.14 for those treated.

When I ran the full deletion scan, I checked patient 552, who received treatment only at the first visit. Since this patient contributed no pairs, I expected the fixed-weight WR to stay at 1.63. It did. Refitting the models raised it to 1.67, a 2.06% increase based on the unrounded estimates.

I ranked patients twice, once by weight and once by absolute change in log WR after refitting. The second ranking matched longWR’s for all 1,000 patients. Only four patients appeared in both top-ten lists. Patient 724 ranked 124th by weight and 10th by change.

## 6. Evidence

- [verification/check_win_ratio.R](verification/check_win_ratio.R) compares the four-patient calculation with longWR.
- [verification/check_duplicate_weight_fields.R](verification/check_duplicate_weight_fields.R) checks that longWR rejects duplicate `w` fields.
- [verification/check_ess_smd_and_rankings.R](verification/check_ess_smd_and_rankings.R) checks effective sample size, balance and rankings.
- [verification/check_subject_552_deletion.R](verification/check_subject_552_deletion.R) reproduces both calculations for patient 552.
- [verification/presentation_demo.R](verification/presentation_demo.R) shows separate deletions of patients 10, 372 and 552.

## 7. Reflection

Codex could turn a prompt into a working R function very quickly. What took me longer was deciding what I wanted the function to do and how I’d know it was right. Leaving one patient out sounded simple until I had to decide what should happen to everyone else’s weights.

Working in stages gave me time to understand each function before building on it. ChatGPT’s reviews and an occasional second opinion from Gemini helped me decide what to check. I still had to judge whether the results made sense. I’d tell a classmate to pick one small example and write down the expected answer before running the code.
