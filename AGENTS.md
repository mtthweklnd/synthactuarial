# Project: synthactuarial

## Tech Stack
- R (>= 4.1.0)
- Core Dependencies: `{SynthETIC}` (>= 1.1.0), `{SPLICE}` (>= 1.1.0), `{dplyr}`, `{rlang}`, `{tibble}`
- Testing & Tooling: `{devtools}`, `{testthat}` 3rd edition, `{roxygen2}`, `{withr}`

## Commands
- Document package: `Rscript -e "devtools::document()"`
- Run all tests: `Rscript -e "devtools::test()"`
- Run single test file: `Rscript -e "devtools::test_active_file('R/{name}.R')"`
- Run single test by desc: `Rscript -e "devtools::test_active_file('R/{name}.R', desc = '{desc}')"`
- Load all interactively: `Rscript -e "devtools::load_all()"`
- Full R CMD check: `Rscript -e "devtools::check()"`
- Format code: `air format .`

## Code Conventions
- Use the base pipe operator (`|>`) exclusively; do not use the magrittr pipe (`%>%`).
- Use single-line anonymous functions `\() ...`; for all other cases use `function() {...}`.
- Every user-facing function must be exported and documented with roxygen2 comments wrapped at 80 characters.
- Internal helper functions must not have roxygen doc blocks.
- Output type stability: always return tidy tibbles/data frames or designated S3 classes (`actuarial_claims_sim`).
- Functions must be pure and in-memory: zero database writes, zero file I/O side effects, zero global environment mutations.
- Seed management: simulation functions accepting `seed` must set and restore RNG state cleanly without global pollution.

## Testing Conventions
- Tests for `R/{name}.R` must live in `tests/testthat/test-{name}.R`.
- Use testthat 3rd edition (`Config/testthat/edition: 3`).
- Write self-contained tests; manage temporary state with `{withr}` (`local_options()`, `local_seed()`).
- Avoid `expect_true()` and `expect_false()` in favor of specific expectations (`expect_equal()`, `expect_identical()`, `expect_s3_class()`, `expect_named()`).
- Test errors using `expect_snapshot(error = TRUE)`.
- Use custom test helper `expect_actuarial_identities()` in `tests/testthat/helper-identities.R` to verify accounting balance across 100% of rows.

## Domain Identities & Rules
1. Gross Incurred Loss: `gross_loss_incurred_amount = gross_loss_paid_amount + gross_loss_reserve_amount`
2. Gross Incurred ALAE: `gross_alae_incurred_amount = gross_alae_paid_amount + gross_alae_reserve_amount`
3. Net Loss Paid: `net_loss_paid_amount = max(0, gross_loss_paid_amount - gross_recovered_amount)`
4. Net Incurred Loss: `net_loss_incurred_amount = net_loss_paid_amount + net_loss_reserve_amount`
5. Pro-Rata Daily Earned Premium:
   `earned_premium = written_premium * max(0, min(eval_date, expiration_date) - effective_date) / (expiration_date - effective_date)`
6. Claim Status at evaluation date $T$:
   - `Open`: `notif_time <= eval_time < settle_time`
   - `Closed`: `settle_time <= eval_time` (and no post-settlement payment before $T$)
   - `Reopened`: `settle_time <= eval_time` and subsequent payment occurs on/before $T$
   - Case reserve on `Closed` claims must strictly be `0.00`.
7. IBNR Filtering: Exclude claims where notification date is after evaluation date ($t_{\text{notif}} > t_{\text{eval}}$).

## Boundaries
- Never introduce database dependencies (e.g. DuckDB, DBI) or file I/O functions into package modules.
- Do not add `_pkgdown.yml` or pkgdown build artifacts.
- Keep R CMD check completely clean: 0 errors, 0 warnings, 0 notes.
