# Tasks: Configurable Column Naming Schemas

## Task 1: Create `R/schemas.R` with dictionary maps, `available_schemas()`, and `apply_schema()`

**Description:** Implement `R/schemas.R` containing schema mappings for `"standard"`, `"legacy_sql"` (SCREAMING shorthand), `"reporting"` (Title Case), `"pascal"` (PascalCase API names), and `"terse_dot"` (lowercase dot shorthand), along with exported functions `available_schemas()` and `apply_schema(data, schema = "standard")`.

**Acceptance criteria:**
- [x] `available_schemas()` returns a character vector of supported schema names (`c("standard", "legacy_sql", "reporting", "pascal", "terse_dot")`) with recognized aliases (e.g., `"screaming"`, `"title"`, `"dot_case"`).
- [x] `apply_schema(data, schema)` renames columns of `data` according to the requested schema.
- [x] Supports custom named character vectors passed to `schema`.
- [x] If `schema = "standard"`, column names are returned unchanged.
- [x] Columns not present in the schema mapping dictionary are retained as-is.
- [x] Invalid schema input types or unknown schema names trigger an informative `rlang::abort()` error.
- [x] Both exported functions have full roxygen2 documentation wrapped at 80 characters.
- [x] Internal dictionary helpers have no roxygen blocks.

**Verification:**
- [x] Tests pass: `Rscript -e "devtools::test_active_file('R/schemas.R')"`
- [x] Roxygen document: `Rscript -e "devtools::document()"`

**Dependencies:** None

**Files likely touched:**
- `R/schemas.R`

**Estimated scope:** Medium (1-2 files)

---

## Task 2: Implement unit tests for `R/schemas.R` in `tests/testthat/test-schemas.R`

**Description:** Write comprehensive unit tests for schema discovery and column renaming across all supported presets, aliases, custom mappings, edge cases, and error conditions.

**Acceptance criteria:**
- [x] Tests `available_schemas()` returns expected schema list.
- [x] Tests `apply_schema()` correctly transforms standard policy columns for all 4+ presets.
- [x] Tests `apply_schema()` correctly transforms standard claim valuation snapshot columns for all 4+ presets.
- [x] Tests `apply_schema()` with `schema = "standard"` returns identical tibbles.
- [x] Tests `apply_schema()` with custom named vector mapping.
- [x] Tests snapshot errors on invalid `data` or invalid `schema` values using `expect_snapshot(error = TRUE)`.
- [x] Uses testthat 3rd edition expectations (`expect_equal`, `expect_named`, `expect_s3_class`, `expect_identical`).

**Verification:**
- [x] Tests pass: `Rscript -e "devtools::test_active_file('tests/testthat/test-schemas.R')"`

**Dependencies:** Task 1

**Files likely touched:**
- `tests/testthat/test-schemas.R`

**Estimated scope:** Medium (1 file)

---

## Checkpoint: Foundation
- [x] `Rscript -e "devtools::test_active_file('tests/testthat/test-schemas.R')"` passes 100%
- [x] All schema mappings tested for complete column coverage across policy and claim datasets

---

## Task 3: Integrate `schema` parameter into `simulate_policies()`

**Description:** Add `schema = "standard"` parameter to `simulate_policies()` in `R/policies.R`, applying `apply_schema()` on output. Update tests in `tests/testthat/test-policies.R`.

**Acceptance criteria:**
- [x] `simulate_policies()` accepts `schema = "standard"` defaulting to existing behavior.
- [x] Passing `schema = "legacy_sql"` (or any other preset) returns policy data with renamed columns.
- [x] Update roxygen documentation for `schema` parameter.
- [x] Unit tests in `test-policies.R` verify default and alternate schemas.

**Verification:**
- [x] Tests pass: `Rscript -e "devtools::test_active_file('tests/testthat/test-policies.R')"`

**Dependencies:** Task 1, Task 2

**Files likely touched:**
- `R/policies.R`
- `tests/testthat/test-policies.R`

**Estimated scope:** Small (2 files)

---

## Task 4: Integrate `schema` parameter into `slice_valuation()`

**Description:** Add `schema = "standard"` parameter to `slice_valuation()` in `R/valuation.R`, applying `apply_schema()` on both `$policies` and `$claims` snapshot tibbles before return. Update tests in `tests/testthat/test-valuation.R`.

**Acceptance criteria:**
- [x] `slice_valuation()` accepts `schema = "standard"` defaulting to existing behavior.
- [x] Valuation calculations and financial identities strictly run on internal standard names before applying schema at the end.
- [x] Passing `schema = "legacy_sql"` renames both `$policies` and `$claims` with coherent naming.
- [x] Update roxygen documentation for `schema` parameter.
- [x] Unit tests in `test-valuation.R` verify default, alternate schemas, and error handling.

**Verification:**
- [x] Tests pass: `Rscript -e "devtools::test_active_file('tests/testthat/test-valuation.R')"`

**Dependencies:** Task 1, Task 2

**Files likely touched:**
- `R/valuation.R`
- `tests/testthat/test-valuation.R`

**Estimated scope:** Small (2 files)

---

## Task 5: Integrate `schema` parameter into `simulate_portfolio()`

**Description:** Add `schema = "standard"` parameter to `simulate_portfolio()` in `R/portfolio.R`, forwarding `schema` to `simulate_policies()` and `slice_valuation()`. Update tests in `tests/testthat/test-portfolio.R`.

**Acceptance criteria:**
- [x] `simulate_portfolio()` accepts `schema = "standard"`.
- [x] `$policies`, `$claims`, and `$master_policies` all reflect the selected schema.
- [x] Update roxygen documentation.
- [x] Unit tests in `test-portfolio.R` verify coherent schemas across all portfolio outputs.

**Verification:**
- [x] Tests pass: `Rscript -e "devtools::test_active_file('tests/testthat/test-portfolio.R')"`

**Dependencies:** Task 3, Task 4

**Files likely touched:**
- `R/portfolio.R`
- `tests/testthat/test-portfolio.R`

**Estimated scope:** Small (2 files)

---

## Checkpoint: Integration
- [x] `Rscript -e "devtools::test()"` passes all tests across all modules
- [x] Output pairs in `slice_valuation()` and `simulate_portfolio()` share identical schema styles

---

## Task 6: Package Documentation and Export Check

**Description:** Run roxygen2 documentation generation and verify NAMESPACE exports and man pages.

**Acceptance criteria:**
- [x] `NAMESPACE` exports `apply_schema()` and `available_schemas()`.
- [x] Man pages generated cleanly for `apply_schema.Rd`, `available_schemas.Rd`, `simulate_policies.Rd`, `slice_valuation.Rd`, and `simulate_portfolio.Rd`.

**Verification:**
- [x] `Rscript -e "devtools::document()"`

**Dependencies:** Tasks 1-5

**Files likely touched:**
- `NAMESPACE`

**Estimated scope:** XS (Generated files)

---

## Task 7: Formatting & Full R CMD Check Cleanliness

**Description:** Format code with `air format .` and run complete `devtools::check()`, ensuring 0 errors, 0 warnings, 0 notes.

**Acceptance criteria:**
- [x] Code formatted properly according to project standards.
- [x] `R CMD check` completes with `Status: OK` (0 errors, 0 warnings, 0 notes).

**Verification:**
- [x] `Rscript -e "devtools::document()"`
- [x] `R CMD check`

**Dependencies:** Task 6

**Files likely touched:**
- Package-wide

**Estimated scope:** XS

---

## Checkpoint: Complete
- [x] All acceptance criteria met
- [x] 0 errors, 0 warnings, 0 notes in R CMD check
