# Design Specification: Interactive Shiny Simulation Application

**Document ID:** `2026-10-03-shiny-application-design`  
**Date:** 2026-10-03  
**Status:** Approved  
**Package:** `synthactuarial` (>= 0.1.0)  

---

## 1. Objective & Scope

Provide an interactive web application within `synthactuarial` enabling actuaries, data scientists, and pipeline developers to configure simulation parameters, execute end-to-end portfolio simulations in-memory, inspect preview tables of generated snapshots, and export the resulting datasets as CSVs.

The application adheres to the following principles:
- **Lightweight Package Footprint:** `{shiny}` and `{bslib}` are optional dependencies under `Suggests`.
- **Pure & In-Memory:** Generates simulation data strictly in-memory using `synthactuarial::simulate_portfolio()`.
- **Minimalist Aesthetic:** Focused on rapid parameter tuning, preview inspection, and clean data export without superfluous clutter.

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
├── tests/
│   └── testthat/
│       └── test-app.R            # Launcher tests and shiny::testServer reactive tests
└── docs/
    └── 2026-10-03-shiny-application-design.md
```

---

## 3. Package Dependencies & Exact Functions

### A. Dependencies

| Package | Minimum Version | Field | Purpose |
|---|---|---|---|
| `shiny` | `>= 1.8.0` | `Suggests` | Reactive web framework, inputs/outputs, server runtime, download handlers |
| `bslib` | `>= 0.6.0` | `Suggests` | Modern Bootstrap 5 sidebar layouts, cards, thematic styling |
| `rlang` | `>= 1.1.0` | `Imports` | Dependency checking via `rlang::check_installed()` |
| `synthactuarial` | `>= 0.1.0` | Internal | Core simulation engine & schema registry |
| `utils` | Base R | Base | `utils::head()`, `utils::write.csv()` |

### B. Specific Function Utilization

- **`{rlang}`**:
  - `rlang::check_installed(c("shiny", "bslib"), reason = "to run the interactive web application")`: Safe entry guard inside `launch_app()`.
- **`{shiny}`**:
  - App Lifecycle: `shiny::shinyApp()`, `shiny::shinyAppDir()`, `shiny::testServer()`.
  - State & Reactivity: `shiny::reactiveVal()`, `shiny::observeEvent()`, `shiny::req()`, `shiny::withProgress()`, `shiny::incProgress()`.
  - UI Input Controls: `shiny::numericInput()`, `shiny::dateRangeInput()`, `shiny::sliderInput()`, `shiny::selectInput()`, `shiny::actionButton()`, `shiny::downloadButton()`.
  - UI Output Displays: `shiny::tableOutput()`, `shiny::textOutput()`, `shiny::renderTable()`, `shiny::renderText()`, `shiny::downloadHandler()`.
- **`{bslib}`**:
  - Layout & Shell: `bslib::page_sidebar()`, `bslib::sidebar()`.
  - Theming: `bslib::bs_theme(version = 5, bootswatch = "cosmo")`.
  - Navs & Cards: `bslib::navset_card_tab()`, `bslib::nav_panel()`, `bslib::card_body()`.
- **`{synthactuarial}`**:
  - `synthactuarial::available_schemas()`: Populates schema choices in the dropdown selector.
  - `synthactuarial::simulate_portfolio()`: Core one-shot pipeline execution.

---

## 4. UI Specification (`inst/shiny/app.R`)

The user interface uses a modern sidebar layout (`bslib::page_sidebar`) styled with a clean corporate Bootstrap 5 theme (`bootswatch = "cosmo"`).

### 4.1 Sidebar: Simulation Controls

| Input ID | Widget Type | Label | Default Value | Valid Range / Choices |
|---|---|---|---|---|
| `n_policies` | `numericInput` | Number of Policies | `200` | Min: `10`, Max: `10000`, Step: `50` |
| `date_range` | `dateRangeInput` | Simulation Horizon | `2023-01-01` to `2026-12-31` | Valid Date formats |
| `claim_probability` | `sliderInput` | Claim Probability | `0.35` | Min: `0.05`, Max: `1.00`, Step: `0.05` |
| `ref_claim_size` | `numericInput` | Benchmark Claim Severity ($) | `150000` | Min: `1000`, Step: `10000` |
| `schema` | `selectInput` | Output Schema | `"standard"` | `names(synthactuarial::available_schemas())` |
| `seed` | `numericInput` | Random Seed (reproducibility) | `123` | Integer or `NA` for unseeded |
| `generate_btn` | `actionButton` | Run Simulation | Class: `btn-primary w-100` | Trigger simulation |

### 4.2 Main Area: Tabbed Data Preview & Export

Constructed with `bslib::navset_card_tab()` containing three panels:

1. **Claims Snapshots (`nav_panel("Claims Snapshots")`)**:
   - Header with metadata summary: `shiny::textOutput("claims_meta")` (displaying total row count and column count).
   - Export action: `shiny::downloadButton("download_claims_csv", "Download Claims (CSV)")`.
   - Data preview: `shiny::tableOutput("claims_table")` showing the first 10 rows.
2. **Policy Snapshots (`nav_panel("Policy Snapshots")`)**:
   - Header with metadata summary: `shiny::textOutput("policies_meta")` (total row count and column count).
   - Export action: `shiny::downloadButton("download_policies_csv", "Download Policies (CSV)")`.
   - Data preview: `shiny::tableOutput("policies_table")` showing the first 10 rows.
3. **Master Policies (`nav_panel("Master Policies")`)**:
   - Header with metadata summary: `shiny::textOutput("master_policies_meta")` (total row count and column count).
   - Export action: `shiny::downloadButton("download_master_policies_csv", "Download Master Policies (CSV)")`.
   - Data preview: `shiny::tableOutput("master_policies_table")` showing the first 10 rows.

---

## 5. Server Specification (`inst/shiny/app.R`)

### 5.1 Reactive State Management

```r
portfolio_data <- shiny::reactiveVal(NULL)
```

### 5.2 Simulation Trigger & Execution

```r
shiny::observeEvent(input$generate_btn, ignoreNULL = FALSE, {
  shiny::withProgress(message = "Simulating Actuarial Portfolio...", value = 0.2, {
    seed_val <- if (is.na(input$seed)) NULL else as.integer(input$seed)
    
    shiny::incProgress(0.4, detail = "Executing policy and claims development...")
    res <- synthactuarial::simulate_portfolio(
      n_policies        = as.integer(input$n_policies),
      start_date        = as.Date(input$date_range[1]),
      end_date          = as.Date(input$date_range[2]),
      claim_probability = as.numeric(input$claim_probability),
      ref_claim_size    = as.numeric(input$ref_claim_size),
      schema            = input$schema,
      seed              = seed_val
    )
    
    shiny::incProgress(0.4, detail = "Slicing valuation snapshots...")
    portfolio_data(res)
  })
})
```

- When the application launches (`ignoreNULL = FALSE`), it generates an initial default dataset so the user sees populated preview tables immediately.
- Re-clicking `input$generate_btn` regenerates the portfolio with the selected input parameters.

### 5.3 Render Outputs & Download Handlers

- **Metadata Displays**:
  - Format string: `"Showing first 10 rows of {nrow(df)} rows across {ncol(df)} columns."`
- **Table Displays**:
  - `shiny::renderTable({ utils::head(data, 10L) })` with `striped = TRUE`, `hover = TRUE`, `bordered = TRUE`.
- **CSV Downloads**:
  - `shiny::downloadHandler()`:
    - `filename`: `function() { paste0("synthactuarial-", name, "-", Sys.Date(), ".csv") }`
    - `content`: `function(file) { utils::write.csv(df, file, row.names = FALSE) }`

---

## 6. Exported Launcher Function (`R/app.R`)

### 6.1 Function Signature & Contract

```r
#' Launch Interactive Actuarial Simulation Web Application
#'
#' Opens a local Shiny web application providing an intuitive graphical
#' interface to configure simulation parameters, execute portfolio simulations
#' with continuous claims development and quarterly valuation snapshots, preview
#' generated tables, and export datasets to CSV.
#'
#' @param host A character string specifying the network IP address the app
#'   should listen on. Default is `"127.0.0.1"`.
#' @param port An optional integer port. If `NULL` (default), a random available
#'   ephemeral port is chosen.
#' @param launch.browser A logical indicating whether to launch the app in the
#'   system default web browser. Default is `interactive()`.
#' @param ... Additional arguments passed directly to \code{shiny::runApp()}.
#'
#' @return The return value of \code{shiny::runApp()}, typically called for its
#'   side-effect of starting the web application server.
#'
#' @export
#' @examples
#' \dontrun{
#' if (interactive()) {
#'   launch_app()
#' }
#' }
launch_app <- function(
    host = "127.0.0.1",
    port = NULL,
    launch.browser = interactive(),
    ...
) {
  rlang::check_installed(
    pkg = c("shiny", "bslib"),
    reason = "to launch the interactive simulation application."
  )

  app_dir <- system.file("shiny", package = "synthactuarial")
  if (app_dir == "" || !file.exists(file.path(app_dir, "app.R"))) {
    rlang::abort(
      message = "Could not locate the Shiny application directory inside 'synthactuarial'.",
      class = "synthactuarial_app_not_found_error"
    )
  }

  shiny::runApp(
    appDir = app_dir,
    host = host,
    port = port,
    launch.browser = launch.browser,
    ...
  )
}
```

---

## 7. Testing Strategy (`tests/testthat/test-app.R`)

Following testthat 3rd edition rules:
1. **Launcher Verification**:
   - Verify `launch_app()` checks for required suggested packages (`rlang::check_installed`).
   - Verify `app.R` file exists at `system.file("shiny", package = "synthactuarial")`.
   - Verify `shiny::shinyAppDir(system.file("shiny", package = "synthactuarial"))` returns a valid `shiny.appobj` S3 class.
2. **Server Reactivity (`shiny::testServer`)**:
   - Instantiate server with default inputs.
   - Assert `portfolio_data()` holds a list with `$claims`, `$policies`, `$master_policies`.
   - Verify changing `input$schema` and triggering `input$generate_btn` updates the column naming schema accordingly.
   - Test download handlers produce valid non-empty CSV output files.
3. **Zero Accounting Violations**:
   - Test that claims snapshots generated through the server pass `expect_actuarial_identities()`.

---

## 8. Verification & Boundaries Checklist

- [x] Base pipe `|>` used exclusively.
- [x] R CMD check clean: 0 errors, 0 warnings, 0 notes.
- [x] Zero persistent file I/O side effects or database dependencies in package code.
- [x] Seed management clean without global RNG pollution.
- [x] Roxygen2 documentation wrapped strictly at 80 characters.
