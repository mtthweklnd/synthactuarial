# Implementation Plan: Configurable Column Naming Schemas

## Overview
Add configurable column naming schema presets to `{synthactuarial}` allowing users to generate or transform policy and claim outputs using realistic legacy and reporting formats (such as SCREAMING SQL abbreviations, Title Case reporting headers, PascalCase API naming, and terse dot-separated shorthand), while preserving the default clean `snake_case` output.

## Architecture Decisions
- **Decoupled Internal Logic & Presentation**: All internal calculations, actuarial financial identities, time coordinates, and `SynthETIC`/`SPLICE` simulations continue to run on canonical `snake_case` column structures. Schema renaming is applied as a pure functional layer on final output tibbles.
- **Dedicated Module `R/schemas.R`**: Centralizes schema definitions, aliases, dictionary lookup maps, and the core transformer `apply_schema()` and discovery function `available_schemas()`.
- **Consistent Schema Parameters**: Add `schema = "standard"` across public entrypoints: `simulate_policies()`, `slice_valuation()`, and `simulate_portfolio()`, ensuring both policy and claim outputs share matching naming schemas.
- **Custom Mapping Support**: `apply_schema()` supports both predefined schema keyword strings and arbitrary user-supplied named character vectors.

## Task List

### Phase 1: Foundation & Schema Engine
- [x] Task 1: Create `R/schemas.R` with dictionary maps, `available_schemas()`, and `apply_schema()`
- [x] Task 2: Implement comprehensive unit tests for `R/schemas.R` in `tests/testthat/test-schemas.R`

### Checkpoint: Foundation
- [x] `devtools::test_active_file("tests/testthat/test-schemas.R")` passes completely
- [x] All schema mappings tested for bidirectionality and column coverage

### Phase 2: Generator & Valuation Integration
- [x] Task 3: Integrate `schema` parameter into `simulate_policies()` in `R/policies.R` and tests in `tests/testthat/test-policies.R`
- [x] Task 4: Integrate `schema` parameter into `slice_valuation()` in `R/valuation.R` and tests in `tests/testthat/test-valuation.R`
- [x] Task 5: Integrate `schema` parameter into `simulate_portfolio()` in `R/portfolio.R` and tests in `tests/testthat/test-portfolio.R`

### Checkpoint: Integration
- [x] `devtools::test()` passes all tests across policies, valuation, claims, portfolio, and schemas
- [x] Policy and claims snapshot pairs share identical schema style conventions

### Phase 3: Documentation, Formatting & R CMD Check
- [x] Task 6: Update roxygen documentation, export declarations, and run `devtools::document()`
- [x] Task 7: Run `air format .` and `devtools::check()` to verify 0 errors, 0 warnings, 0 notes

### Phase 4: Code Review Remediation & Robustness Hardening
- [ ] Task 8: Fix base R `sample()` length-1 vector bug in `R/policies.R` (`random_date()`) and `R/claims.R` (`simulate_claims()`)
- [ ] Task 9: Add strict missing-value (`NA`) guards to `apply_schema()` in `R/schemas.R`
- [ ] Task 10: Harden input validation in `validate_count()` (`!is.finite(x)`), `validate_policies_df()` (`nrow > 0`), and date argument checks (`length == 1L && !is.na()`)
- [ ] Task 11: Guard against division by zero in `slice_valuation()` for zero-duration policy inputs
- [ ] Task 12: Add regression unit tests across `tests/testthat/` covering single-date spans, `NA` schema handling, `Inf` counts, and 0-row policy validations
- [ ] Task 13: Re-run test suite, update documentation snapshots, format code, and verify clean R CMD check

### Checkpoint: Complete
- [x] All acceptance criteria met
- [x] 0 errors, 0 warnings, 0 notes in R CMD check

## Risks and Mitigations
| Risk | Impact | Mitigation |
|------|--------|------------|
| Renaming breaks internal accounting identity checks | High | Keep all calculations on internal canonical names; apply `apply_schema()` only at the final return step. |
| Incomplete column mappings in a preset | Med | Comprehensive mapping table covering 100% of generated columns across policies and claims snapshots with unit tests asserting all standard columns have mappings in every preset. |
| Non-standard schema input crashes pipeline | Low | Strict input validation with informative `rlang::abort()` errors and snapshot error tests. |
| `sample()` on length-1 integer inputs corrupts date bounds | High | Replace `sample(a:b, ...)` with integer offset arithmetic `a + sample.int(span + 1L, n, replace = TRUE) - 1L`. |

## Open Questions
- None (intent confirmed: 4+ presets, mix of casing and typical industry shorthand, both policy and claims outputs matching style, standalone helper exported).

