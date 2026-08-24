# simulate_policies() rejects invalid inputs with snapshot errors

    Code
      simulate_policies(n_policies = -5L)
    Condition
      Error in `simulate_policies()`:
      ! `n_policies` must be a single positive integer.
      x You supplied an object of class <integer> with value -5L.

---

    Code
      simulate_policies(start_date = "2024-01-01", end_date = "2025-01-01")
    Condition
      Error:
      ! `start_date` and `end_date` must be Date objects.
      x `start_date` is <character>, `end_date` is <character>.

---

    Code
      simulate_policies(start_date = as.Date("2025-01-01"), end_date = as.Date(
        "2024-01-01"))
    Condition
      Error:
      ! `start_date` must be earlier than or equal to `end_date`.
      x `start_date` (2025-01-01) is later than `end_date` (2024-01-01).

---

    Code
      simulate_policies(lines_of_business = c("Auto"), lob_probabilities = c(0.5, 0.5))
    Condition
      Error:
      ! `lines_of_business` and `lob_probabilities` must have the same length.
      x `lines_of_business` has length 1, but `lob_probabilities` has length 2.

---

    Code
      simulate_policies(lines_of_business = c("Auto", "Prop"), lob_probabilities = c(
        0.5, 0.8))
    Condition
      Error:
      ! `lob_probabilities` must sum to 1.
      x Probabilities sum to 1.3.

---

    Code
      simulate_policies(schema = "invalid_schema")
    Condition
      Error in `simulate_policies()`:
      ! Unknown `schema`: 'invalid_schema'.
      i Must be one of: standard, legacy_sql, reporting, pascal, terse_dot, screaming, title, dot_case.

