# Package Intent & Domain Specification: `synthactuarial`

## 1. Overview & Statement of Intent

`synthactuarial` is a standalone R package designed to provide a clean, composable, in-memory API for generating realistic synthetic actuarial policies, micro-level claim occurrence and development trajectories, and discrete multi-quarter valuation snapshots.

### Core Intent Summary

- **Outcome:** A standalone R package providing an idiomatic, in-memory functional pipeline (`simulate_policies()`, `simulate_claims()`, `slice_valuation()`, and `simulate_portfolio()`) that encapsulates `{SynthETIC}` and `{SPLICE}`.
- **User:** Actuarial developers, data engineers, and quantitative analysts requiring realistic test fixtures, mock data, and reserving dynamics without writing 400+ lines of low-level distribution orchestration code.
- **Why Now:** Decouple complex stochastic simulation math and heavy simulation dependencies from downstream ingestion, transformation, and loss modeling pipelines.
- **Success:** An idiomatic R package with comprehensive unit tests (`testthat`) producing tidy data frames that strictly satisfy canonical financial identities (`gross_incurred = paid + reserve`, ALAE balance, pro-rata daily earned premium, and IBNR emergence).
- **Constraint:** Strictly in-memory computation (zero persistence side effects such as DuckDB or file I/O).
- **Out of Scope:** Database connections/writes, Parquet/CSV file persistence, `_targets` pipeline execution, and parameter estimation/calibration against empirical external claims.

---

## 2. Domain Architecture & Functional Workflow

The simulation follows a 3-tier actuarial lifecycle:

```mermaid
flowchart TD
    A["simulate_policies(...)"] -->|policies tibble| B["simulate_claims(policies, ...)"]
    B -->|claims_sim S3 object| C["slice_valuation(claims, policies, eval_dates)"]
    C -->|snapshots| D["List: $policies, $claims (Multi-Quarter Tidy Data)"]
    
    subgraph One-Shot Wrapper
    E["simulate_portfolio(...)"] -.-> A
    E -.-> B
    E -.-> C
    end
```

---

## 3. Function Signatures & Argument Specifications

### A. `simulate_policies()` — Master Policy Generation

Generates master policy records with realistic terms, lines of business, policy limits, deductibles, and written premiums.

```r
simulate_policies(
  n_policies            = 1000L,
  start_date            = as.Date("2023-01-01"),
  end_date              = as.Date("2025-12-31"),
  lines_of_business     = c("Workers Compensation", "General Liability", 
                            "Commercial Auto", "Property", "Professional Liability"),
  lob_probabilities     = c(0.30, 0.25, 0.20, 0.15, 0.10),
  policy_duration_days  = 365L,
  carriers              = c("Acme Insurance Co", "National Mutual Group", 
                            "Pacific Indemnity Corp", "Atlantic Risk Partners"),
  seed                  = NULL
)
```

**Output Schema (`tbl_df`):**
- `policy_id` (integer)
- `policy_number` (character)
- `carrier_name` (character)
- `insured_name` (character)
- `line_of_business` (character)
- `underwriter_id` (character)
- `policy_effective_date` (Date)
- `policy_expiration_date` (Date)
- `written_premium` (numeric)
- `exposure_amount` (numeric)
- `deductible_amount` (numeric)
- `occurrence_limit` (numeric)
- `aggregate_limit` (numeric)

---

### B. `simulate_claims()` — Micro-Level Claims Development

Binds claims strictly within active policy terms and executes `{SynthETIC}` + `{SPLICE}` to model continuous-time loss development trajectories (reporting delays, settlement timing, transaction payment streams, and case estimate revisions).

```r
simulate_claims(
  policies              = NULL,             # Master policies tibble (or auto-generated if NULL)
  claim_probability     = 0.35,             # Probability a policy incurs at least 1 claim
  max_claims_per_policy = 3L,               # Max claim count cap per policy
  ref_claim_size        = 150000,           # Benchmark claim severity for SynthETIC
  time_unit             = 1/4,              # Time unit in years (0.25 = quarterly)
  include_revisions     = TRUE,             # Simulate SPLICE major/minor adjuster revisions
  include_alae          = TRUE,             # Simulate Allocated Loss Adjustment Expenses
  recovery_probability  = 0.20,             # Probability of salvage/subrogation for eligible LOBs
  seed                  = NULL
)
```

**Output Structure (`actuarial_claims_sim` S3 class):**
- `$master_claims`: Claim-level metadata (loss date, notification date, settlement date, line of business, coverage type, loss cause, accident state).
- `$transactions`: Exact transaction payment event stream (`claim_no`, `txn_time`, `payment_amount`, `payment_inflated`).
- `$incurred_history`: Timeline of case estimate revisions over continuous time.
- `$policies`: The master policies data frame used for generation.

---

### C. `slice_valuation()` — Continuous-to-Discrete Valuation Slicing

Evaluates the continuous claim streams and policy terms at discrete snapshot dates (e.g. quarterly accounting closes).

```r
slice_valuation(
  claims                = NULL,             # Output from simulate_claims()
  policies              = NULL,             # Output from simulate_policies()
  eval_dates            = seq(as.Date("2023-03-31"), as.Date("2026-12-31"), by = "quarter"),
  origin_date           = as.Date("2023-01-01"),
  time_unit             = 1/4
)
```

**Accounting & Valuation Rules at Date $T$:**
1. **IBNR Filtering:** If $t_{\text{notif}} > t_{\text{eval}}$, claim is not yet reported and is excluded from snapshot $T$.
2. **Claim Status:**
   - `Open`: $t_{\text{notif}} \le t_{\text{eval}} < t_{\text{settle}}$.
   - `Closed`: $t_{\text{settle}} \le t_{\text{eval}}$ and no post-settlement payment occurred before $T$.
   - `Reopened`: $t_{\text{settle}} \le t_{\text{eval}}$ but a subsequent payment occurred on or before $T$.
3. **Cumulative Paid Loss:** Sum of payments with `payment_time <= t_eval`.
4. **Active Case Reserve:**
   - $0.00$ if `claim_status == "Closed"`.
   - $\max\bigl(0.00, \text{latest\_incurred}(t_{\text{eval}}) - \text{cumulative\_paid}(t_{\text{eval}})\bigr)$ if `Open` or `Reopened`.
5. **Gross Incurred Loss:** $\text{gross\_loss\_incurred\_amount} = \text{gross\_loss\_paid\_amount} + \text{gross\_loss\_reserve\_amount}$.
6. **Pro-Rata Earned Premium:**
   $$\text{earned\_premium} = \text{written\_premium} \times \frac{\max\bigl(0, \min(T, \text{policy\_expiration\_date}) - \text{policy\_effective\_date}\bigr)}{\text{policy\_expiration\_date} - \text{policy\_effective\_date}}$$

**Output (`list`):**
- `$policies`: Tidy tibble of all multi-quarter policy snapshots evaluated at each date in `eval_dates`.
- `$claims`: Tidy tibble of all multi-quarter reported claim snapshots evaluated at each date in `eval_dates`.

---

### D. `simulate_portfolio()` — End-to-End Convenience Wrapper

Combines policy simulation, claims development, and valuation slicing into a single zero-configuration function call.

```r
simulate_portfolio(
  n_policies            = 1000L,
  start_date            = as.Date("2023-01-01"),
  end_date              = as.Date("2026-12-31"),
  eval_dates            = NULL,             # Defaults to quarterly dates across start_date..end_date
  claim_probability     = 0.35,
  ref_claim_size        = 150000,
  seed                  = 42
)
```

---

## 4. Canonical Financial Identities

The generated outputs are guaranteed to satisfy the following accounting identities across all evaluation dates:

1. $\text{gross\_loss\_incurred\_amount} = \text{gross\_loss\_paid\_amount} + \text{gross\_loss\_reserve\_amount}$
2. $\text{gross\_alae\_incurred\_amount} = \text{gross\_alae\_paid\_amount} + \text{gross\_alae\_reserve\_amount}$
3. $\text{net\_loss\_paid\_amount} = \max(0, \text{gross\_loss\_paid\_amount} - \text{gross\_recovered\_amount})$
4. $\text{net\_loss\_incurred\_amount} = \text{net\_loss\_paid\_amount} + \text{net\_loss\_reserve\_amount}$
5. $\text{net\_alae\_incurred\_amount} = \text{net\_alae\_paid\_amount} + \text{net\_alae\_reserve\_amount}$

---

## 5. Package Dependencies & Infrastructure

- **Target Package Name:** `synthactuarial`
- **Imports:** `SynthETIC`, `SPLICE`, `dplyr`, `rlang`, `tibble`
- **Suggests:** `testthat (>= 3.0.0)`, `covr`
- **Side Effects:** Zero disk I/O, zero global environment mutations.
