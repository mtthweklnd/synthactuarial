# synthactuarial

<!-- badges: start -->
<!-- badges: end -->

`synthactuarial` is a standalone R package for generating realistic synthetic insurance policy exposures, micro-level claim occurrences and loss development trajectories (using `{SynthETIC}` and `{SPLICE}`), and discrete multi-quarter valuation snapshots.

## Overview

Generating realistic test data and mock fixtures for actuarial pipelines typically requires hundreds of lines of distribution orchestration and domain math. `synthactuarial` encapsulates this complexity into a clean, composable, in-memory R interface.

### Simulation Lifecycle

```mermaid
flowchart TD
    A["simulate_policies(...)"] -->|policies tibble| B["simulate_claims(policies, ...)"]
    B -->|claims_sim S3 object| C["slice_valuation(claims, policies, eval_dates)"]
    C -->|snapshots| D["List: $policies, $claims (Multi-Quarter Tidy Data)"]
    
    subgraph One-Shot Convenience
    E["simulate_portfolio(...)"] -.-> A
    E -.-> B
    E -.-> C
    end
```

## Core Functions

- `simulate_policies()`: Generates master insurance policies across commercial lines (Workers' Comp, General Liability, Commercial Auto, Property, Professional Liability) with realistic limits, deductibles, and written premiums.
- `simulate_claims()`: Binds claims strictly within active policy terms and runs micro-level claims reserving simulations using `{SynthETIC}` and `{SPLICE}` (reporting delays, settlement timing, transaction payment streams, and major/minor case estimate revisions).
- `slice_valuation()`: Evaluates continuous development streams at discrete snapshot dates (e.g. quarterly accounting closes), applying IBNR filtering, claim status transitions (`Open`, `Closed`, `Reopened`), and pro-rata earned premium.
- `simulate_portfolio()`: End-to-end wrapper executing all three stages in a single function call.

## Canonical Financial Identities

All generated snapshots are guaranteed to satisfy standard actuarial accounting identities:

1. $\text{gross\_loss\_incurred\_amount} = \text{gross\_loss\_paid\_amount} + \text{gross\_loss\_reserve\_amount}$
2. $\text{gross\_alae\_incurred\_amount} = \text{gross\_alae\_paid\_amount} + \text{gross\_alae\_reserve\_amount}$
3. $\text{net\_loss\_paid\_amount} = \max(0, \text{gross\_loss\_paid\_amount} - \text{gross\_recovered\_amount})$
4. $\text{net\_loss\_incurred\_amount} = \text{net\_loss\_paid\_amount} + \text{net\_loss\_reserve\_amount}$
5. $\text{net\_alae\_incurred\_amount} = \text{net\_alae\_paid\_amount} + \text{net\_alae\_reserve\_amount}$

## Installation

```r
# Install from source repository
# remotes::install_local(".")
```

## Quickstart Example

```r
library(synthactuarial)

# 1. Composable pipe workflow
my_policies <- simulate_policies(n_policies = 500, start_date = as.Date("2024-01-01"))

my_claims <- simulate_claims(
  policies = my_policies,
  claim_probability = 0.35,
  ref_claim_size = 150000
)

my_snapshots <- slice_valuation(
  claims = my_claims,
  policies = my_policies,
  eval_dates = seq(as.Date("2024-03-31"), as.Date("2025-12-31"), by = "quarter")
)

# 2. One-shot portfolio simulation
fixture <- simulate_portfolio(n_policies = 1000, seed = 42)
```
