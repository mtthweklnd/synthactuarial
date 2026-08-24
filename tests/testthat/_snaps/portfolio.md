# simulate_portfolio() errors on invalid schema

    Code
      simulate_portfolio(n_policies = 10L, schema = "invalid_schema", seed = 1)
    Condition
      Error in `slice_valuation()`:
      ! Unknown `schema`: 'invalid_schema'.
      i Must be one of: standard, legacy_sql, reporting, pascal, terse_dot, screaming, title, dot_case.

