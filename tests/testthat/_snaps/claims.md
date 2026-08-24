# simulate_claims() errors on invalid inputs with snapshots

    Code
      simulate_claims(claim_probability = 1.5)
    Condition
      Error:
      ! `claim_probability` must be a single number between 0 and 1.
      x You supplied 1.5.

---

    Code
      simulate_claims(policies = data.frame(invalid_col = 1:5))
    Condition
      Error in `simulate_claims()`:
      ! `policies` data frame is missing required columns:
      x Missing: policy_number, line_of_business, carrier_name, insured_name, policy_effective_date, policy_expiration_date

---

    Code
      simulate_claims(max_claims_per_policy = -1L)
    Condition
      Error in `simulate_claims()`:
      ! `max_claims_per_policy` must be a single positive integer.
      x You supplied an object of class <integer> with value -1L.

---

    Code
      simulate_claims(ref_claim_size = -500)
    Condition
      Error:
      ! `ref_claim_size` must be a single positive number.
      x You supplied -500.

