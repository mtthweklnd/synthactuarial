# Specification: `synthactuarial`

## 1. Objective
Build a pure in-memory R package (`synthactuarial`) that provides an idiomatic, modular API for generating synthetic actuarial policies, continuous-time micro-level claims (occurrence, reporting delay, settlement, payment streams, and case reserve revisions via `{SynthETIC}` + `{SPLICE}`), and discrete multi-quarter point-in-time valuation snapshots.

---

## 2. Capability Map & Build Order

| Module ID | Primary Responsibility | Exported Functions | Internal Helpers | Depends On |
|---|---|---|---|---|
| `helpers` | Common math, formatting, ID generation, and test expectations | (None exported; test helpers in `tests/testthat/`) | `round_money()`, `make_id()`, `random_date()`, `expect_actuarial_identities()` | — |
| `policies` | Master policy exposure generation | `simulate_policies()` | `sample_lobs()`, `compute_premiums()` | `helpers` |
| `claims` | Micro-level claim simulation & S3 class | `simulate_claims()`, `print.actuarial_claims_sim()`, `format.actuarial_claims_sim()` | `new_actuarial_claims_sim()`, `validate_actuarial_claims_sim()`, `run_synthetic_splice()` | `helpers`, `policies` |
| `valuation` | Continuous-to-discrete quarterly slicing engine | `slice_valuation()` | `compute_paid_to_date()`, `compute_incurred_to_date()`, `calc_earned_premium()` | `helpers`, `claims` |
| `portfolio` | One-shot end-to-end simulation wrapper | `simulate_portfolio()` | — | `policies`, `claims`, `valuation` |

**Build Order:** `helpers` $\rightarrow$ `policies` $\rightarrow$ `claims` $\rightarrow$ `valuation` $\rightarrow$ `portfolio`.

---

## 3. Function Signatures & Behavioral Contracts

### A. `simulate_policies()`
Generates master policy records.

```r
simulate_policies(
  n_policies           = 1000L,
  start_date           = as.Date("2023-01-01"),
  end_date             = as.Date("2025-12-31"),
  lines_of_business    = c("Workers Compensation", "General Liability",
                           "Commercial Auto", "Property", "Professional Liability"),
  lob_probabilities    = c(0.30, 0.25, 0.20, 0.15, 0.10),
  policy_duration_days = 365L,
  carriers             = c("Acme Insurance Co", "National Mutual Group",
                           "Pacific Indemnity Corp", "Atlantic Risk Partners"),
  seed                 = NULL
)
```

- **Validation / Preconditions:**
  - `n_policies` must be a positive single integer.
  - `start_date` must be before or equal to `end_date`.
  - `lines_of_business` and `lob_probabilities` must be equal length and sum to 1.
- **Postconditions / Return:**
  - Tidy tibble (`tbl_df`) of exactly `n_policies` rows.
  - Policy expiration dates equal `policy_effective_date + policy_duration_days`.
  - Written premiums, exposures, deductibles, and limits populated with realistic scales per line of business.

---

### B. `simulate_claims()`
Simulates micro-level claims bound to policies using `{SynthETIC}` and `{SPLICE}`.

```r
simulate_claims(
  policies              = NULL,
  claim_probability     = 0.35,
  max_claims_per_policy = 3L,
  ref_claim_size        = 150000,
  time_unit             = 1/4,
  include_revisions     = TRUE,
  include_alae          = TRUE,
  recovery_probability  = 0.20,
  seed                  = NULL
)
```

- **Validation / Preconditions:**
  - If `policies` is `NULL`, automatically calls `simulate_policies()` with defaults.
  - `claim_probability` must be a numeric in $(0, 1]$.
  - `policies` data frame must contain `policy_number`, `policy_effective_date`, `policy_expiration_date`, `line_of_business`, `carrier_name`, and `insured_name`.
- **Postconditions / Return:**
  - S3 object of class `actuarial_claims_sim`.
  - All claim `loss_date` values strictly lie in `[policy_effective_date, policy_expiration_date]`.
  - Contains elements: `$master_claims`, `$transactions`, `$incurred_history`, `$policies`.

---

### C. `slice_valuation()`
Slices continuous development streams into discrete valuation snapshots.

```r
slice_valuation(
  claims      = NULL,
  policies    = NULL,
  eval_dates  = seq(as.Date("2023-03-31"), as.Date("2026-12-31"), by = "quarter"),
  origin_date = as.Date("2023-01-01"),
  time_unit   = 1/4
)
```

- **Valuation Logic:**
  - Excludes IBNR claims ($t_{\text{notif}} > t_{\text{eval}}$).
  - Status is `Open` if $t_{\text{notif}} \le t_{\text{eval}} < t_{\text{settle}}$.
  - Status is `Closed` if $t_{\text{settle}} \le t_{\text{eval}}$ and no post-settlement payment $\le t_{\text{eval}}$.
  - Status is `Reopened` if $t_{\text{settle}} \le t_{\text{eval}}$ and a subsequent payment occurs $\le t_{\text{eval}}$.
  - Case reserve is $0.00$ on `Closed` claims, and $\max(0, \text{latest\_incurred} - \text{cumulative\_paid})$ on `Open`/`Reopened`.
  - Pro-rata daily earned premium:
    $$\text{earned\_premium} = \text{written\_premium} \times \frac{\max\bigl(0, \min(T, \text{policy\_expiration\_date}) - \text{policy\_effective\_date}\bigr)}{\text{policy\_expiration\_date} - \text{policy\_effective\_date}}$$
- **Return:** Named `list(policies = tbl_df, claims = tbl_df)` where each data frame contains evaluation snapshots partitioned across `eval_dates`.

---

### D. `simulate_portfolio()`
One-shot integration wrapper.

```r
simulate_portfolio(
  n_policies        = 1000L,
  start_date        = as.Date("2023-01-01"),
  end_date          = as.Date("2026-12-31"),
  eval_dates        = NULL,
  claim_probability = 0.35,
  ref_claim_size    = 150000,
  seed              = 42
)
```

- **Return:** Named `list(policies = ..., claims = ..., master_policies = ..., claims_sim = ...)`.

---

## 4. Testing Strategy & Custom Assertions

### Test Location
- `tests/testthat/helper-identities.R`
- `tests/testthat/test-policies.R`
- `tests/testthat/test-claims.R`
- `tests/testthat/test-valuation.R`
- `tests/testthat/test-portfolio.R`

### Core Expectations & Accounting Invariants
- `expect_actuarial_identities(claims_df, policies_df)`:
  - 100% of rows satisfy $\text{gross\_loss\_incurred} = \text{gross\_loss\_paid} + \text{gross\_loss\_reserve}$.
  - 100% of rows satisfy $\text{net\_loss\_incurred} = \text{net\_loss\_paid} + \text{net\_loss\_reserve}$.
  - 100% of closed claims have `gross_loss_reserve_amount == 0.00`.
  - 100% of claims have `reported_date <= evaluation_date` (no IBNR leakage).
  - 100% of policies have `earned_premium <= written_premium`.
- Snapshot testing for all error messages (`expect_snapshot(error = TRUE)`).

---

## 5. Boundaries & Guardrails

- **Always:** Use base pipe `|>`, single-line anonymous functions `\() ...`, clean up RNG state with `withr::local_seed()`, and export with complete roxygen2 documentation.
- **Ask first:** Modifying public exported function names or introducing new dependencies.
- **Never:** Include database I/O, file writing side-effects, pkgdown site generation, or global environment mutations.
