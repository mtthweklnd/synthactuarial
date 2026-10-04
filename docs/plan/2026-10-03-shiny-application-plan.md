# Implementation Plan: Interactive Shiny Simulation Application

**Document ID:** `2026-10-03-shiny-application-plan`  
**Date:** 2026-10-03  
**Status:** Pending Review  
**Spec Reference:** [`docs/spec/2026-10-03-shiny-application-design.md`](file:///home/matt/Documents/coding-projects/synthactuarial/docs/spec/2026-10-03-shiny-application-design.md)  
**Package:** `synthactuarial` (>= 0.1.0)  

---

## 1. Overview & Objective

Provide an interactive web application within `{synthactuarial}` that allows actuaries, data scientists, and test pipeline engineers to configure simulation parameters, execute end-to-end portfolio simulations in-memory, inspect snapshot previews, and export generated data as CSVs.

The application follows the design finalized in [`docs/spec/2026-10-03-shiny-application-design.md`](file:///home/matt/Documents/coding-projects/synthactuarial/docs/spec/2026-10-03-shiny-application-design.md):
- **Suggested Dependencies:** `{shiny}` (>= 1.8.0) and `{bslib}` (>= 0.6.0) under `Suggests`.
- **In-Memory Core Engine:** Direct integration with `synthactuarial::simulate_portfolio()`.
- **Minimalist Aesthetic:** Rapid tuning via `bslib::page_sidebar()` layout with Bootstrap 5 `cosmo` theme, tabbed preview cards, and CSV downloads.
- **Strict Accounting Integrity:** 100% adherence to canonical actuarial identities on generated claims.

---

## 2. Architecture & File Layout

```
synthactuarial/
├── DESCRIPTION                   # Add shiny (>= 1.8.0), bslib (>= 0.6.0) to Suggests
├── NAMESPACE                     # Export launch_app()
├── R/
│   └── app.R                     # Exported launch_app() helper function
├── inst/
│   └── shiny/
│       └── app.R                 # Shiny UI & Server definition (bslib::page_sidebar)
├── man/
│   └── launch_app.Rd             # Generated roxygen documentation
├── tests/
│   └── testthat/
│       └── test-app.R            # Launcher tests and shiny::testServer reactive tests
└── docs/
    ├── spec/
    │   └── 2026-10-03-shiny-application-design.md
    └── plan/
        └── 2026-10-03-shiny-application-plan.md
```

---

## 3. Implementation Phases & Task Breakdown

### Phase 1: Package Metadata & Dependencies
- **Task 1.1: Update `DESCRIPTION`**:
  - Add `shiny (>= 1.8.0)` and `bslib (>= 0.6.0)` to the `Suggests` field.
  - Verify `rlang (>= 1.1.0)` is present in `Imports` (already satisfied).

### Phase 2: Exported Launcher Function (`R/app.R`)
- **Task 2.1: Implement `launch_app()`**:
  - Arguments: `host = "127.0.0.1"`, `port = NULL`, `launch.browser = interactive()`, `...`.
  - Guard dependencies using:
    ```r
    rlang::check_installed(
      pkg = c("shiny", "bslib"),
      reason = "to launch the interactive simulation application."
    )
    ```
  - Locate app directory via `system.file("shiny", package = "synthactuarial")`.
  - Handle missing app directory cleanly with typed error:
    ```r
    rlang::abort(
      message = "Could not locate the Shiny application directory inside 'synthactuarial'.",
      class = "synthactuarial_app_not_found_error"
    )
    ```
  - Invoke `shiny::runApp(appDir = app_dir, host = host, port = port, launch.browser = launch.browser, ...)`.
- **Task 2.2: Roxygen Documentation**:
  - Author complete roxygen2 comments wrapped strictly at 80 characters.
  - Document all parameters, return value, export tag, and runnable/non-interactive examples wrapped in `\dontrun{}`.
- **Task 2.3: Update Package Namespace and Docs**:
  - Run `devtools::document()` or parse roxygen to export `launch_app` in `NAMESPACE` and generate `man/launch_app.Rd`.

### Phase 3: Interactive Shiny Application (`inst/shiny/app.R`)
- **Task 3.1: UI Layout (`bslib::page_sidebar`)**:
  - Bootstrap 5 theming: `bslib::bs_theme(version = 5, bootswatch = "cosmo")`.
  - Title: `"synthactuarial | Portfolio Simulation Studio"`.
  - Sidebar inputs (`bslib::sidebar()`):
    - `shiny::numericInput("n_policies", "Number of Policies", value = 200, min = 10, max = 10000, step = 50)`
    - `shiny::dateRangeInput("date_range", "Simulation Horizon", start = "2023-01-01", end = "2026-12-31")`
    - `shiny::sliderInput("claim_probability", "Claim Probability", min = 0.05, max = 1.00, value = 0.35, step = 0.05)`
    - `shiny::numericInput("ref_claim_size", "Benchmark Claim Severity ($)", value = 150000, min = 1000, step = 10000)`
    - `shiny::selectInput("schema", "Output Schema", choices = names(synthactuarial::available_schemas()), selected = "standard")`
    - `shiny::numericInput("seed", "Random Seed (reproducibility)", value = 123, step = 1)`
    - `shiny::actionButton("generate_btn", "Run Simulation", class = "btn-primary w-100")`
  - Tabbed cards (`bslib::navset_card_tab()`):
    - **Panel 1: "Claims Snapshots"**: `textOutput("claims_meta")`, `downloadButton("download_claims_csv", "Download Claims (CSV)")`, `tableOutput("claims_table")`.
    - **Panel 2: "Policy Snapshots"**: `textOutput("policies_meta")`, `downloadButton("download_policies_csv", "Download Policies (CSV)")`, `tableOutput("policies_table")`.
    - **Panel 3: "Master Policies"**: `textOutput("master_policies_meta")`, `downloadButton("download_master_policies_csv", "Download Master Policies (CSV)")`, `tableOutput("master_policies_table")`.
- **Task 3.2: Server Logic**:
  - Reactive container: `portfolio_data <- shiny::reactiveVal(NULL)`.
  - Simulation observer:
    - `shiny::observeEvent(input$generate_btn, ignoreNULL = FALSE, { ... })`.
    - Wrap execution in `shiny::withProgress(message = "Simulating Actuarial Portfolio...", value = 0.2, { ... })`.
    - Resolve seed: `seed_val <- if (is.na(input$seed)) NULL else as.integer(input$seed)`.
    - Call `synthactuarial::simulate_portfolio()` with all sanitized parameters.
    - Set `portfolio_data(res)`.
  - Output renderers:
    - Text outputs: `shiny::renderText()` displaying `"Showing first 10 rows of {nrow(df)} rows across {ncol(df)} columns."`.
    - Table outputs: `shiny::renderTable({ utils::head(df, 10L) }, striped = TRUE, hover = TRUE, bordered = TRUE)`.
  - Download handlers:
    - Three `shiny::downloadHandler()` implementations returning CSV files via `utils::write.csv(df, file, row.names = FALSE)`.
    - Consistent filename formatting: `synthactuarial-<name>-YYYY-MM-DD.csv`.
- **Task 3.3: App Bundle Wrap**:
  - End `inst/shiny/app.R` with `shiny::shinyApp(ui = ui, server = server)`.

### Phase 4: Test Suite & Quality Assurance (`tests/testthat/test-app.R`)
- **Task 4.1: Launcher Verification**:
  - Verify `launch_app()` validates package presence.
  - Verify app directory discovery finds `inst/shiny/app.R`.
  - Verify `shiny::shinyAppDir(system.file("shiny", package = "synthactuarial"))` creates a valid S3 object inheriting from `"shiny.appobj"`.
  - Test missing app directory error using `expect_snapshot(error = TRUE)` or matching class `synthactuarial_app_not_found_error`.
- **Task 4.2: Reactive Server Tests (`shiny::testServer`)**:
  - Test initial simulation fires on startup (`ignoreNULL = FALSE`).
  - Verify `portfolio_data()` returns a list containing `$claims`, `$policies`, `$master_policies`.
  - Verify changing `session$setInputs(schema = "legacy_sql")` and triggering `session$setInputs(generate_btn = 1)` updates output column schemas (e.g., `CLM_ID`, `LOSS_PAID`).
  - Verify changing `n_policies` alters the generated master policy counts.
  - Verify CSV download handlers produce non-empty files with expected CSV headers.
- **Task 4.3: Accounting Identity Assertions**:
  - Run `expect_actuarial_identities(portfolio_data()$claims)` in `testServer` to guarantee 100% financial balance.

### Phase 5: Code Formatting, Linting & R CMD Check
- **Task 5.1: Format Code**:
  - Execute `air format .` to maintain clean codebase formatting.
- **Task 5.2: Run Test Suite**:
  - Run `testthat::test_local('.')` to ensure all 200+ existing tests and new app tests pass.
- **Task 5.3: Run Full R CMD Check**:
  - Verify 0 errors, 0 warnings, 0 notes.

---

## 4. Checkpoints & Gate Criteria

| Checkpoint | Gate Criteria | Verification Command |
|---|---|---|
| **Checkpoint 1: Scaffolding** | `DESCRIPTION` updated, `R/app.R` created, `NAMESPACE` and `man/` documented | `Rscript -e "devtools::document()"` |
| **Checkpoint 2: App Definition** | `inst/shiny/app.R` created with valid syntax, UI tree, and reactive server | `Rscript -e "shiny::shinyAppDir('inst/shiny')"` |
| **Checkpoint 3: Test Suite** | All launcher and reactive `testServer` tests in `tests/testthat/test-app.R` pass | `Rscript -e "testthat::test_file('tests/testthat/test-app.R')"` |
| **Checkpoint 4: Full Suite** | All package tests pass with 0 regressions, all accounting identities hold | `Rscript -e "testthat::test_local('.')"` |
| **Checkpoint 5: R CMD Check** | Code formatted, package clean: 0 errors, 0 warnings, 0 notes | `air format . && devtools::check()` |

---

## 5. Risks & Mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| `{shiny}` / `{bslib}` not installed in standard user environments | Low | Kept in `Suggests`. `launch_app()` guards with informative `rlang::check_installed()` prompt explaining why they are needed. |
| Reactive simulation freezes the browser on high policy counts | Medium | Default `n_policies` set to conservative `200L`. `numericInput` capped at `10000L` with `step = 50L`. UI displays `shiny::withProgress()`. |
| Random seed pollutes global R session RNG | High | Handled cleanly by `synthactuarial::simulate_portfolio()`, which scopes seeds with `withr::local_seed()`. |
| Headless CI / R CMD check fails on interactive app execution | High | Tests use headless `shiny::testServer()` without opening sockets, external ports, or browser windows. |
| Incurred/paid accounting imbalance in UI outputs | High | Enforce `expect_actuarial_identities()` directly on output tables in tests. |

---

## 6. Definition of Done

1. [ ] `DESCRIPTION` includes `shiny` and `bslib` in `Suggests`.
2. [ ] `launch_app()` is exported in `NAMESPACE` and documented in `man/launch_app.Rd`.
3. [ ] `inst/shiny/app.R` provides an interactive `bslib::page_sidebar` UI and reactive server.
4. [ ] `tests/testthat/test-app.R` tests launcher validation, missing directory handling, server reactivity, schema changes, and accounting identities.
5. [ ] `air format .` runs cleanly.
6. [ ] Full package test suite passes 100%.
7. [ ] R CMD check passes with 0 errors, 0 warnings, 0 notes.
