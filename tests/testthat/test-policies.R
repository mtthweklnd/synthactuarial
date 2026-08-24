test_that("simulate_policies() generates expected structure and columns", {
  policies <- simulate_policies(n_policies = 50L, seed = 42)

  expect_s3_class(policies, "tbl_df")
  expect_equal(nrow(policies), 50L)

  expected_cols <- c(
    "policy_id", "policy_number", "carrier_name", "insured_name",
    "line_of_business", "underwriter_id", "policy_effective_date",
    "policy_expiration_date", "written_premium", "exposure_amount",
    "deductible_amount", "occurrence_limit", "aggregate_limit"
  )
  expect_named(policies, expected_cols)
})

test_that("simulate_policies() enforces date duration and bounds", {
  start <- as.Date("2024-01-01")
  end <- as.Date("2024-12-31")
  duration <- 180L

  policies <- simulate_policies(
    n_policies = 100L,
    start_date = start,
    end_date = end,
    policy_duration_days = duration,
    seed = 101
  )

  expect_equal(
    as.integer(policies$policy_expiration_date - policies$policy_effective_date),
    rep(duration, 100L)
  )

  expect_equal(policies$policy_effective_date >= start, rep(TRUE, 100L))
  expect_equal(policies$policy_effective_date <= end, rep(TRUE, 100L))
})

test_that("simulate_policies() is deterministic when seed is provided", {
  res1 <- simulate_policies(n_policies = 20L, seed = 999)
  res2 <- simulate_policies(n_policies = 20L, seed = 999)

  expect_identical(res1, res2)
})

test_that("simulate_policies() rejects invalid inputs with snapshot errors", {
  expect_snapshot(
    error = TRUE,
    simulate_policies(n_policies = -5L)
  )

  expect_snapshot(
    error = TRUE,
    simulate_policies(start_date = "2024-01-01", end_date = "2025-01-01")
  )

  expect_snapshot(
    error = TRUE,
    simulate_policies(start_date = as.Date("2025-01-01"), end_date = as.Date("2024-01-01"))
  )

  expect_snapshot(
    error = TRUE,
    simulate_policies(lines_of_business = c("Auto"), lob_probabilities = c(0.5, 0.5))
  )

  expect_snapshot(
    error = TRUE,
    simulate_policies(lines_of_business = c("Auto", "Prop"), lob_probabilities = c(0.5, 0.8))
  )

  expect_snapshot(
    error = TRUE,
    simulate_policies(schema = "invalid_schema")
  )
})

test_that("simulate_policies() respects schema argument presets", {
  pols_sql <- simulate_policies(n_policies = 10L, schema = "legacy_sql", seed = 42)
  expect_named(pols_sql, c(
    "POL_ID", "POL_NBR", "CARRIER_NM", "INSURED_NM", "LOB", "UW_ID",
    "EFF_DT", "EXP_DT", "WRTN_PREM", "EXPOSURE_AMT", "DED_AMT", "OCC_LMT", "AGG_LMT"
  ))

  pols_rep <- simulate_policies(n_policies = 10L, schema = "reporting", seed = 42)
  expect_named(pols_rep, c(
    "Policy ID", "Policy Number", "Carrier Name", "Insured Name", "Line of Business", "Underwriter ID",
    "Effective Date", "Expiration Date", "Written Premium", "Exposure Amount", "Deductible",
    "Occurrence Limit", "Aggregate Limit"
  ))

  pols_pascal <- simulate_policies(n_policies = 10L, schema = "pascal", seed = 42)
  expect_named(pols_pascal, c(
    "PolicyId", "PolicyNumber", "CarrierName", "InsuredName", "LineOfBusiness", "UnderwriterId",
    "EffectiveDate", "ExpirationDate", "WrittenPremium", "ExposureAmount", "DeductibleAmount",
    "OccurrenceLimit", "AggregateLimit"
  ))

  pols_dot <- simulate_policies(n_policies = 10L, schema = "terse_dot", seed = 42)
  expect_named(pols_dot, c(
    "pol.id", "pol.nbr", "carrier", "insured", "lob", "uw.id",
    "eff.date", "exp.date", "wrtn.prem", "exposure", "deductible", "occ.lmt", "agg.lmt"
  ))
})

