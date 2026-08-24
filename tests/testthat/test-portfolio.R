test_that("simulate_portfolio() generates complete portfolio with all entities", {
  res <- simulate_portfolio(n_policies = 30L, seed = 42)

  expect_type(res, "list")
  expect_named(res, c("policies", "claims", "master_policies", "claims_sim"))
  expect_s3_class(res$policies, "tbl_df")
  expect_s3_class(res$claims, "tbl_df")
  expect_s3_class(res$master_policies, "tbl_df")
  expect_s3_class(res$claims_sim, "actuarial_claims_sim")

  # Invariant checks across 100% of rows
  expect_actuarial_identities(claims = res$claims, policies = res$policies)
})

test_that("simulate_portfolio() respects custom eval_dates", {
  custom_dates <- as.Date(c("2023-06-30", "2024-06-30"))
  res <- simulate_portfolio(
    n_policies = 25L,
    start_date = as.Date("2023-01-01"),
    end_date = as.Date("2023-05-31"),
    eval_dates = custom_dates,
    seed = 100
  )

  expect_setequal(unique(res$policies$evaluation_date), custom_dates)
  expect_actuarial_identities(claims = res$claims, policies = res$policies)
})

test_that("simulate_portfolio() is reproducible with seed", {
  run1 <- simulate_portfolio(n_policies = 15L, seed = 555)
  run2 <- simulate_portfolio(n_policies = 15L, seed = 555)

  expect_identical(run1$policies, run2$policies)
  expect_identical(run1$claims, run2$claims)
  expect_identical(run1$master_policies, run2$master_policies)
})

test_that("simulate_portfolio() applies coherent schema across all output tables", {
  res_sql <- simulate_portfolio(n_policies = 15L, schema = "legacy_sql", seed = 42)
  expect_named(res_sql$master_policies, c(
    "POL_ID", "POL_NBR", "CARRIER_NM", "INSURED_NM", "LOB", "UW_ID",
    "EFF_DT", "EXP_DT", "WRTN_PREM", "EXPOSURE_AMT", "DED_AMT", "OCC_LMT", "AGG_LMT"
  ))
  expect_equal(
    names(res_sql$policies)[1:8],
    c("POL_NBR", "CARRIER_NM", "INSURED_NM", "LOB", "UW_ID", "EFF_DT", "EXP_DT", "EVAL_DT")
  )
  expect_equal(
    names(res_sql$claims)[1:6],
    c("CLM_NBR", "POL_NBR", "CARRIER_NM", "INSURED_NM", "CLM_NAME", "LOB")
  )

  res_rep <- simulate_portfolio(n_policies = 15L, schema = "reporting", seed = 42)
  expect_named(res_rep$master_policies, c(
    "Policy ID", "Policy Number", "Carrier Name", "Insured Name", "Line of Business", "Underwriter ID",
    "Effective Date", "Expiration Date", "Written Premium", "Exposure Amount", "Deductible",
    "Occurrence Limit", "Aggregate Limit"
  ))
  expect_equal(
    names(res_rep$policies)[1:8],
    c("Policy Number", "Carrier Name", "Insured Name", "Line of Business", "Underwriter ID", "Effective Date", "Expiration Date", "Evaluation Date")
  )
  expect_equal(
    names(res_rep$claims)[1:6],
    c("Claim Number", "Policy Number", "Carrier Name", "Insured Name", "Claimant Name", "Line of Business")
  )

  res_pascal <- simulate_portfolio(n_policies = 15L, schema = "pascal", seed = 42)
  expect_named(res_pascal$master_policies, c(
    "PolicyId", "PolicyNumber", "CarrierName", "InsuredName", "LineOfBusiness", "UnderwriterId",
    "EffectiveDate", "ExpirationDate", "WrittenPremium", "ExposureAmount", "DeductibleAmount",
    "OccurrenceLimit", "AggregateLimit"
  ))
  expect_equal(
    names(res_pascal$policies)[1:8],
    c("PolicyNumber", "CarrierName", "InsuredName", "LineOfBusiness", "UnderwriterId", "EffectiveDate", "ExpirationDate", "EvaluationDate")
  )
  expect_equal(
    names(res_pascal$claims)[1:6],
    c("ClaimNumber", "PolicyNumber", "CarrierName", "InsuredName", "ClaimantName", "LineOfBusiness")
  )

  res_dot <- simulate_portfolio(n_policies = 15L, schema = "terse_dot", seed = 42)
  expect_named(res_dot$master_policies, c(
    "pol.id", "pol.nbr", "carrier", "insured", "lob", "uw.id",
    "eff.date", "exp.date", "wrtn.prem", "exposure", "deductible", "occ.lmt", "agg.lmt"
  ))
  expect_equal(
    names(res_dot$policies)[1:8],
    c("pol.nbr", "carrier", "insured", "lob", "uw.id", "eff.date", "exp.date", "eval.date")
  )
  expect_equal(
    names(res_dot$claims)[1:6],
    c("clm.nbr", "pol.nbr", "carrier", "insured", "claimant", "lob")
  )
})

test_that("simulate_portfolio() errors on invalid schema", {
  expect_snapshot(
    error = TRUE,
    simulate_portfolio(n_policies = 10L, schema = "invalid_schema", seed = 1)
  )
})

