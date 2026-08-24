# apply_schema() errors cleanly on invalid inputs with snapshots

    Code
      apply_schema("not_a_dataframe", schema = "standard")
    Condition
      Error:
      ! `data` must be a data frame or tibble.
      x You supplied an object of class <character>.

---

    Code
      apply_schema(tibble::tibble(x = 1), schema = "non_existent_schema")
    Condition
      Error:
      ! Unknown `schema`: 'non_existent_schema'.
      i Must be one of: standard, legacy_sql, reporting, pascal, terse_dot, screaming, title, dot_case.

---

    Code
      apply_schema(tibble::tibble(x = 1), schema = 12345)
    Condition
      Error:
      ! `schema` must be a valid schema name string or a named character vector.
      x You supplied an object of class <numeric>.

---

    Code
      apply_schema(tibble::tibble(x = 1), schema = c("unnamed", "vector"))
    Condition
      Error:
      ! `schema` must be a valid schema name string or a named character vector.
      x You supplied an object of class <character>.

