test_that("available_schemas() returns valid canonical schemas and aliases", {
  canonical <- available_schemas()
  expect_equal(
    canonical,
    c("standard", "legacy_sql", "reporting", "pascal", "terse_dot")
  )

  with_aliases <- available_schemas(include_aliases = TRUE)
  expect_equal(
    with_aliases,
    c("standard", "legacy_sql", "reporting", "pascal", "terse_dot", "screaming", "title", "dot_case")
  )
})

test_that("apply_schema() with standard returns identical tibble", {
  pols <- simulate_policies(n_policies = 5L, seed = 42)
  res <- apply_schema(pols, schema = "standard")

  expect_s3_class(res, "tbl_df")
  expect_identical(names(res), names(pols))
  expect_identical(res, pols)

  res_null <- apply_schema(pols, schema = NULL)
  expect_identical(res_null, pols)
})

test_that("apply_schema() transforms master policies across all presets", {
  pols <- simulate_policies(n_policies = 5L, seed = 42)

  # legacy_sql / screaming
  res_sql <- apply_schema(pols, schema = "legacy_sql")
  expect_named(res_sql, c(
    "POL_ID", "POL_NBR", "CARRIER_NM", "INSURED_NM", "LOB", "UW_ID",
    "EFF_DT", "EXP_DT", "WRTN_PREM", "EXPOSURE_AMT", "DED_AMT", "OCC_LMT", "AGG_LMT"
  ))
  res_screaming <- apply_schema(pols, schema = "screaming")
  expect_identical(res_sql, res_screaming)

  # reporting / title
  res_rep <- apply_schema(pols, schema = "reporting")
  expect_named(res_rep, c(
    "Policy ID", "Policy Number", "Carrier Name", "Insured Name", "Line of Business", "Underwriter ID",
    "Effective Date", "Expiration Date", "Written Premium", "Exposure Amount", "Deductible",
    "Occurrence Limit", "Aggregate Limit"
  ))
  res_title <- apply_schema(pols, schema = "title")
  expect_identical(res_rep, res_title)

  # pascal
  res_pascal <- apply_schema(pols, schema = "pascal")
  expect_named(res_pascal, c(
    "PolicyId", "PolicyNumber", "CarrierName", "InsuredName", "LineOfBusiness", "UnderwriterId",
    "EffectiveDate", "ExpirationDate", "WrittenPremium", "ExposureAmount", "DeductibleAmount",
    "OccurrenceLimit", "AggregateLimit"
  ))

  # terse_dot / dot_case
  res_dot <- apply_schema(pols, schema = "terse_dot")
  expect_named(res_dot, c(
    "pol.id", "pol.nbr", "carrier", "insured", "lob", "uw.id",
    "eff.date", "exp.date", "wrtn.prem", "exposure", "deductible", "occ.lmt", "agg.lmt"
  ))
  res_dot_alias <- apply_schema(pols, schema = "dot_case")
  expect_identical(res_dot, res_dot_alias)
})

test_that("apply_schema() transforms claim valuation snapshots coherently", {
  pols <- simulate_policies(n_policies = 10L, seed = 42)
  clms <- simulate_claims(policies = pols, seed = 42)
  snaps <- slice_valuation(claims = clms, eval_dates = as.Date("2024-12-31"))

  claim_snap <- snaps$claims
  expect_gt(nrow(claim_snap), 0L)

  # legacy_sql
  claim_sql <- apply_schema(claim_snap, schema = "legacy_sql")
  expect_equal(
    names(claim_sql)[1:6],
    c("CLM_NBR", "POL_NBR", "CARRIER_NM", "INSURED_NM", "CLM_NAME", "LOB")
  )
  expect_equal(
    names(claim_sql)[17:22],
    c("PD_LOSS", "CASE_RESV", "INC_LOSS", "ALAE_PD", "ALAE_RESV", "ALAE_INC")
  )

  # reporting
  claim_rep <- apply_schema(claim_snap, schema = "reporting")
  expect_equal(
    names(claim_rep)[1:6],
    c("Claim Number", "Policy Number", "Carrier Name", "Insured Name", "Claimant Name", "Line of Business")
  )
  expect_equal(
    names(claim_rep)[17:22],
    c("Gross Loss Paid", "Gross Loss Reserve", "Gross Loss Incurred", "Gross ALAE Paid", "Gross ALAE Reserve", "Gross ALAE Incurred")
  )

  # pascal
  claim_pascal <- apply_schema(claim_snap, schema = "pascal")
  expect_equal(
    names(claim_pascal)[1:6],
    c("ClaimNumber", "PolicyNumber", "CarrierName", "InsuredName", "ClaimantName", "LineOfBusiness")
  )
  expect_equal(
    names(claim_pascal)[17:22],
    c("GrossLossPaidAmount", "GrossLossReserveAmount", "GrossLossIncurredAmount", "GrossAlaePaidAmount", "GrossAlaeReserveAmount", "GrossAlaeIncurredAmount")
  )

  # terse_dot
  claim_dot <- apply_schema(claim_snap, schema = "terse_dot")
  expect_equal(
    names(claim_dot)[1:6],
    c("clm.nbr", "pol.nbr", "carrier", "insured", "claimant", "lob")
  )
  expect_equal(
    names(claim_dot)[17:22],
    c("pd.loss", "case.resv", "inc.loss", "alae.pd", "alae.resv", "alae.inc")
  )
})

test_that("apply_schema() supports custom named character vector mappings", {
  df <- tibble::tibble(
    policy_number = "POL-001",
    custom_col = 123
  )

  custom_map <- c(policy_number = "POLICY_KEY", custom_col = "MY_NUMBER")
  res <- apply_schema(df, schema = custom_map)

  expect_named(res, c("POLICY_KEY", "MY_NUMBER"))
  expect_equal(res$POLICY_KEY, "POL-001")
})

test_that("apply_schema() preserves unmapped columns", {
  df <- tibble::tibble(
    policy_number = "POL-001",
    extra_field = "EXTRA"
  )

  res <- apply_schema(df, schema = "legacy_sql")
  expect_named(res, c("POL_NBR", "extra_field"))
})

test_that("apply_schema() errors cleanly on invalid inputs with snapshots", {
  expect_snapshot(
    error = TRUE,
    apply_schema("not_a_dataframe", schema = "standard")
  )

  expect_snapshot(
    error = TRUE,
    apply_schema(tibble::tibble(x = 1), schema = "non_existent_schema")
  )

  expect_snapshot(
    error = TRUE,
    apply_schema(tibble::tibble(x = 1), schema = 12345)
  )

  expect_snapshot(
    error = TRUE,
    apply_schema(tibble::tibble(x = 1), schema = c("unnamed", "vector"))
  )
})
