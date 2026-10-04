# Code Review Findings: `synthactuarial`

## Summary

The package design, functional modularity, and actuarial accounting identities are well-constructed and verified across test suites. However, deep critical review identified **two blocking flaws** (silent date range corruption via base R `sample()` on length-1 vectors, and runtime crashes on `NA` schema parameters) along with several edge-case input validation gaps and potential arithmetic anomalies.

---

## Change Map & Architecture Overview

- **`R/schemas.R`**: Core schema transformation engine (`apply_schema()`) and registry (`available_schemas()`). Translates canonical internal names to preset dictionaries (`legacy_sql`, `reporting`, `pascal`, `terse_dot`) or custom user-supplied mappings.
- **`R/policies.R`**: Master policy exposure generator (`simulate_policies()`) generating terms, lines of business, written premiums, limits, and deductibles.
- **`R/claims.R`**: Micro-level continuous-time claim simulator (`simulate_claims()`) coupling policy terms to `{SynthETIC}` and `{SPLICE}` event histories.
- **`R/valuation.R`**: Point-in-time valuation slicer (`slice_valuation()`) implementing IBNR filtering, lifecycle transitions (`Open` $\to$ `Closed` $\to$ `Reopened`), reserve zeroing, and pro-rata earned premium.
- **`R/portfolio.R`**: End-to-end integration wrapper (`simulate_portfolio()`).

---

## Critical Issues (Blocking)

### 1. Silent Date Range Data Corruption via Base R `sample()` Length-1 Trap
- **Files & Lines**:
  - `R/policies.R:184-189` in `random_date()`
  - `R/claims.R:121-125` in `simulate_claims()`
- **Problem**:
  In base R, if `x` has length 1 and is numeric/integer, `sample(x, n, replace = TRUE)` draws from `1:x` rather than `c(x)`.
  - In `random_date(n, start, end)`: When `start == end` (e.g. `start_date = as.Date("2024-01-01"), end_date = as.Date("2024-01-01")`), `as.integer(start):as.integer(end)` evaluates to a scalar integer (e.g., `19723`). `sample(19723, n, replace = TRUE)` samples random integers between `1` and `19723`, generating corrupted effective dates spanning 1970 to 2024 instead of all matching `2024-01-01`.
  - In `simulate_claims()`: When a policy has equal effective and expiration dates (`eff == exp`), `sample(eff:exp, 1)` samples from `1:eff`, placing claim loss dates decades in the past (e.g. 1972).
- **Remediation**:
  Replace unsafe `sample(x:y, ...)` with scalar offset arithmetic:
  ```r
  random_date <- function(n, start, end) {
    span <- as.integer(end) - as.integer(start)
    as.Date(as.integer(start) + sample.int(span + 1L, n, replace = TRUE) - 1L, origin = "1970-01-01")
  }
  ```
  And in `simulate_claims()`:
  ```r
  claim_loss_dates <- as.Date(vapply(claim_policy_idx, function(idx) {
    eff <- as.integer(policies$policy_effective_date[idx])
    exp <- as.integer(policies$policy_expiration_date[idx])
    span <- exp - eff
    eff + sample.int(span + 1L, 1L) - 1L
  }, integer(1)), origin = "1970-01-01")
  ```

### 2. Unhandled `NA` Inputs Crash with Cryptic Runtime Condition Errors
- **Files & Lines**: `R/schemas.R:69-73` in `apply_schema()`
- **Problem**:
  Passing `schema = NA_character_` produces `schema_key <- NA_character_`. The evaluation `if (schema_key == "standard")` evaluates `if (NA)`, causing a runtime crash: `Error in if (schema_key == "standard") : missing value where TRUE/FALSE needed`. Furthermore, named schema vectors containing `NA` target names (e.g. `c(policy_id = NA_character_)`) corrupt column headers in returned tibbles.
- **Remediation**:
  Add an explicit `anyNA(schema)` guard in `apply_schema()` before branch evaluation:
  ```r
  if (anyNA(schema)) {
    rlang::abort("`schema` cannot contain missing (NA) values.", call = rlang::caller_env())
  }
  ```

---

## Required Changes

### 1. `validate_count()` Crashes on Non-Finite (`Inf`/`NaN`) Inputs
- **Files & Lines**: `R/policies.R:168-176`
- **Problem**: Passing `Inf` causes `as.integer(Inf)` to evaluate to `NA_integer_` with a coercion warning. Then `as.integer(x) != x` evaluates to `NA`, causing `if (NA)` to fail with `missing value where TRUE/FALSE needed`.
- **Remediation**: Add `!is.finite(x)` before integer comparison in `validate_count()`.

### 2. Division-by-Zero Producing `NaN` Earned Premium on Zero-Duration Policies
- **Files & Lines**: `R/valuation.R:109-114`
- **Problem**: If custom or user-provided policy data contains same-day terms (`policy_effective_date == policy_expiration_date`), `exp_num - eff_num == 0`, leading to `0 / 0 = NaN` in `earned_frac`.
- **Remediation**: Guard against zero denominator using `pmax(1L, exp_num - eff_num)` or explicit `dplyr::if_else()`.

### 3. Missing 0-Row Guard in `validate_policies_df()`
- **Files & Lines**: `R/claims.R:338-365`
- **Problem**: When given an empty data frame with valid column names, `min(policies$policy_effective_date)` returns `Inf` with a warning, cascading into an invalid `origin_date = as.Date(Inf)` and corrupting simulation metadata.
- **Remediation**: Assert `nrow(df) > 0` in `validate_policies_df()`.

### 4. Missing Cardinality Validation on Date Arguments
- **Files & Lines**: `R/policies.R:58-70`
- **Problem**: `inherits(start_date, "Date")` does not verify `length(start_date) == 1L` or `!is.na(start_date)`. Passing vectors of length > 1 or `NA` produces length mismatch warnings or crashes downstream comparison `start_date > end_date`.
- **Remediation**: Check `length(start_date) == 1L && !is.na(start_date)` for both `start_date` and `end_date`.

---

## Suggestions

### 1. Vectorized / Pre-Aggregated Resummarization in `slice_valuation()`
- **Files & Lines**: `R/valuation.R:152-186`
- **Note**: Re-filtering and re-aggregating `txn_df` with `group_by` and `slice_max` inside every single iteration of the `eval_dates` loop incurs unnecessary allocation overhead ($O(K \cdot N)$). Pre-indexing or cumulative aggregation across discrete evaluation dates will yield performance gains for large simulation runs.

### 2. Strict Named Vector Validation in `apply_schema()`
- **Files & Lines**: `R/schemas.R:90-91`
- **Note**: A vector like `c("a" = "x", "unnamed")` satisfies `!is.null(names(schema))` with an empty name `""`. Adding `all(nzchar(names(schema)))` ensures custom schema mappings are strictly valid.

---

## Verdict

**Request Changes** (Addressing Blocking and Required Changes before next release).
