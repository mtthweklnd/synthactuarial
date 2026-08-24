test_that("slice_valuation() produces valid snapshots satisfying all identities", {
  policies <- simulate_policies(n_policies = 40L, seed = 42)
  claims_sim <- simulate_claims(policies = policies, seed = 42)

  eval_dates <- as.Date(c("2023-06-30", "2023-12-31", "2024-06-30", "2024-12-31"))
  snaps <- slice_valuation(claims = claims_sim, eval_dates = eval_dates)

  expect_type(snaps, "list")
  expect_named(snaps, c("policies", "claims"))
  expect_s3_class(snaps$policies, "tbl_df")
  expect_s3_class(snaps$claims, "tbl_df")

  # Strict financial accounting identities verification
  expect_actuarial_identities(claims = snaps$claims, policies = snaps$policies)
})

test_that("slice_valuation() excludes IBNR claims at valuation date", {
  policies <- simulate_policies(n_policies = 100L, seed = 99)
  claims_sim <- simulate_claims(policies = policies, claim_probability = 0.8, seed = 99)

  mid_eval <- as.Date("2024-12-31")
  snaps <- slice_valuation(claims = claims_sim, eval_dates = mid_eval)

  expect_gt(nrow(snaps$claims), 0L)
  expect_equal(
    snaps$claims$reported_date <= mid_eval,
    rep(TRUE, nrow(snaps$claims))
  )
})

test_that("slice_valuation() correctly transitions closed claim reserves to zero", {
  policies <- simulate_policies(n_policies = 80L, seed = 123)
  claims_sim <- simulate_claims(policies = policies, claim_probability = 0.8, seed = 123)

  late_eval <- as.Date("2026-12-31")
  snaps <- slice_valuation(claims = claims_sim, eval_dates = late_eval)

  closed <- snaps$claims[snaps$claims$claim_status == "Closed", ]
  expect_gt(nrow(closed), 0L)
  zeros <- rep(0.00, nrow(closed))
  expect_equal(closed$gross_loss_reserve_amount, zeros)
  expect_equal(closed$gross_alae_reserve_amount, zeros)
  expect_equal(closed$net_loss_reserve_amount, zeros)
  expect_equal(closed$net_alae_reserve_amount, zeros)
  expect_equal(!is.na(closed$close_date), rep(TRUE, nrow(closed)))
})

test_that("slice_valuation() correctly models Open -> Closed -> Reopened lifecycle transitions", {
  origin <- as.Date("2024-01-01")
  days_per_unit <- 365.25 * (1 / 4)

  pol <- tibble::tibble(
    policy_id = 1L,
    policy_number = "POL-000001",
    carrier_name = "Acme Insurance Co",
    insured_name = "Test Client Corp",
    line_of_business = "Commercial Auto",
    underwriter_id = "UW-001",
    policy_effective_date = as.Date("2024-01-01"),
    policy_expiration_date = as.Date("2024-12-31"),
    written_premium = 40000,
    exposure_amount = 500000,
    deductible_amount = 2500,
    occurrence_limit = 1000000,
    aggregate_limit = 2000000
  )

  # Construct deterministic simulation fixture:
  # Claim occurred at t=0.5 (~2024-02-15), notified t=0.6, settled t=2.0 (~2024-07-01)
  # Pmt 1 at t=1.0 ($20,000) [before settlement]
  # Pmt 2 at t=3.0 ($15,000) [after settlement -> triggers Reopened state at t >= 3.0]
  clm <- tibble::tibble(
    claim_id = 1L,
    claim_number = "CLM-000001",
    policy_number = "POL-000001",
    carrier_name = "Acme Insurance Co",
    insured_name = "Test Client Corp",
    claimant_name = "Claimant 0001",
    line_of_business = "Commercial Auto",
    coverage_type = "Collision",
    loss_cause = "Vehicle Collision",
    accident_state = "CA",
    adjuster_id = "ADJ-001",
    catastrophe_code = NA_character_,
    loss_date = origin + as.integer(round(0.5 * days_per_unit)),
    occurrence_time = 0.5,
    notif_time = 0.6,
    settlement_time = 2.0,
    claim_size = 50000,
    reported_date = origin + as.integer(round(0.6 * days_per_unit)),
    settlement_date = origin + as.integer(round(2.0 * days_per_unit)),
    has_recovery = FALSE,
    recovery_rate = 0.0
  )

  txns <- tibble::tibble(
    claim_no = c(1L, 1L),
    payment_time = c(1.0, 3.0),
    payment_inflated = c(20000, 15000)
  )

  incurred_hist <- tibble::tibble(
    claim_no = 1L,
    txn_time = 0.6,
    incurred = 50000
  )

  sim_obj <- structure(
    list(
      master_claims = clm,
      transactions = txns,
      incurred_history = incurred_hist,
      policies = pol,
      metadata = list(
        origin_date = origin,
        time_unit = 1 / 4,
        days_per_unit = days_per_unit,
        n_claims = 1L,
        n_policies = 1L,
        ref_claim_size = 150000,
        include_alae = TRUE
      )
    ),
    class = "actuarial_claims_sim"
  )

  # State 1: Open (t=1.2, after pmt 1, before settlement at t=2.0)
  eval_open <- origin + as.integer(round(1.2 * days_per_unit))
  snap_open <- slice_valuation(claims = sim_obj, eval_dates = eval_open)
  expect_equal(snap_open$claims$claim_status, "Open")
  expect_identical(is.na(snap_open$claims$close_date), TRUE)
  expect_equal(snap_open$claims$gross_loss_paid_amount, 20000)
  expect_equal(snap_open$claims$gross_loss_reserve_amount, 30000)
  expect_equal(snap_open$claims$gross_loss_incurred_amount, 50000)
  expect_actuarial_identities(claims = snap_open$claims, policies = snap_open$policies)

  # State 2: Closed (t=2.2, after settlement at t=2.0, before pmt 2 at t=3.0)
  eval_closed <- origin + as.integer(round(2.2 * days_per_unit))
  snap_closed <- slice_valuation(claims = sim_obj, eval_dates = eval_closed)
  expect_equal(snap_closed$claims$claim_status, "Closed")
  expect_equal(snap_closed$claims$close_date, clm$settlement_date)
  expect_equal(snap_closed$claims$gross_loss_paid_amount, 20000)
  expect_equal(snap_closed$claims$gross_loss_reserve_amount, 0.00)
  expect_equal(snap_closed$claims$gross_loss_incurred_amount, 20000)
  expect_actuarial_identities(claims = snap_closed$claims, policies = snap_closed$policies)

  # State 3: Reopened (t=3.5, after pmt 2 at t=3.0 > settlement at t=2.0)
  eval_reopened <- origin + as.integer(round(3.5 * days_per_unit))
  snap_reopened <- slice_valuation(claims = sim_obj, eval_dates = eval_reopened)
  expect_equal(snap_reopened$claims$claim_status, "Reopened")
  expect_identical(is.na(snap_reopened$claims$close_date), TRUE)
  expect_equal(snap_reopened$claims$gross_loss_paid_amount, 35000)
  expect_equal(snap_reopened$claims$gross_loss_reserve_amount, 15000)
  expect_equal(snap_reopened$claims$gross_loss_incurred_amount, 50000)
  expect_actuarial_identities(claims = snap_reopened$claims, policies = snap_reopened$policies)
})

test_that("slice_valuation() computes exact pro-rata earned premium arithmetic", {
  # 365-day policy with written premium = 36500
  fixture_pol <- tibble::tibble(
    policy_number = "POL-000001",
    carrier_name = "Acme Insurance Co",
    insured_name = "Test Client Corp",
    line_of_business = "Commercial Auto",
    underwriter_id = "UW-001",
    policy_effective_date = as.Date("2024-01-01"),
    policy_expiration_date = as.Date("2024-12-31"),
    written_premium = 36500,
    exposure_amount = 500000,
    deductible_amount = 5000,
    occurrence_limit = 1000000,
    aggregate_limit = 2000000
  )

  claims_sim <- simulate_claims(policies = fixture_pol, seed = 10)

  # Eval halfway through the term (182 days)
  eval_halfway <- as.Date("2024-07-01")
  snaps_halfway <- slice_valuation(claims = claims_sim, eval_dates = eval_halfway)

  expect_equal(nrow(snaps_halfway$policies), 1L)
  # Exactly 182 days / 365 days * 36500 = 18200.00
  expect_equal(snaps_halfway$policies$earned_premium, 18200.00)
  expect_equal(snaps_halfway$policies$is_policy_inforce, TRUE)

  # Eval after policy expired
  eval_post <- as.Date("2025-06-30")
  snaps_post <- slice_valuation(claims = claims_sim, eval_dates = eval_post)
  expect_equal(snaps_post$policies$earned_premium, 36500.00)
  expect_equal(snaps_post$policies$is_policy_inforce, FALSE)
})

test_that("slice_valuation() handles zero claims simulation cleanly", {
  policies <- simulate_policies(
    n_policies = 10L,
    start_date = as.Date("2023-01-01"),
    end_date = as.Date("2023-12-31"),
    seed = 42
  )
  # Force 0 claims
  empty_sim <- structure(
    list(
      master_claims = tibble::tibble(),
      transactions = tibble::tibble(),
      incurred_history = tibble::tibble(),
      policies = policies,
      metadata = list(
        origin_date = as.Date("2023-01-01"),
        time_unit = 1/4,
        days_per_unit = 91.3125,
        n_claims = 0L,
        n_policies = 10L
      )
    ),
    class = "actuarial_claims_sim"
  )

  snaps <- slice_valuation(claims = empty_sim, eval_dates = as.Date("2024-12-31"))
  expect_equal(nrow(snaps$claims), 0L)
  expect_equal(nrow(snaps$policies), 10L)
})

test_that("slice_valuation() errors on invalid inputs with snapshots", {
  expect_snapshot(
    error = TRUE,
    slice_valuation(claims = NULL)
  )

  expect_snapshot(
    error = TRUE,
    slice_valuation(claims = "not_a_sim_object")
  )

  expect_snapshot(
    error = TRUE,
    slice_valuation(
      claims = simulate_claims(simulate_policies(n_policies = 5L, seed = 1), seed = 1),
      eval_dates = as.Date(character())
    )
  )

  expect_snapshot(
    error = TRUE,
    slice_valuation(
      claims = list(master_claims = tibble::tibble(), transactions = tibble::tibble(), incurred_history = tibble::tibble()),
      eval_dates = as.Date("2024-12-31")
    )
  )

  expect_snapshot(
    error = TRUE,
    slice_valuation(
      claims = simulate_claims(simulate_policies(n_policies = 5L, seed = 1), seed = 1),
      schema = "invalid_schema"
    )
  )
})

test_that("slice_valuation() applies coherent schemas to both policies and claims", {
  pols <- simulate_policies(n_policies = 20L, seed = 42)
  claims_sim <- simulate_claims(policies = pols, seed = 42)
  evals <- as.Date(c("2023-12-31", "2024-12-31"))

  # legacy_sql
  snaps_sql <- slice_valuation(claims = claims_sim, eval_dates = evals, schema = "legacy_sql")
  expect_equal(
    names(snaps_sql$policies)[1:8],
    c("POL_NBR", "CARRIER_NM", "INSURED_NM", "LOB", "UW_ID", "EFF_DT", "EXP_DT", "EVAL_DT")
  )
  expect_equal(
    names(snaps_sql$claims)[1:6],
    c("CLM_NBR", "POL_NBR", "CARRIER_NM", "INSURED_NM", "CLM_NAME", "LOB")
  )

  # reporting
  snaps_rep <- slice_valuation(claims = claims_sim, eval_dates = evals, schema = "reporting")
  expect_equal(
    names(snaps_rep$policies)[1:8],
    c("Policy Number", "Carrier Name", "Insured Name", "Line of Business", "Underwriter ID", "Effective Date", "Expiration Date", "Evaluation Date")
  )
  expect_equal(
    names(snaps_rep$claims)[1:6],
    c("Claim Number", "Policy Number", "Carrier Name", "Insured Name", "Claimant Name", "Line of Business")
  )

  # pascal
  snaps_pascal <- slice_valuation(claims = claims_sim, eval_dates = evals, schema = "pascal")
  expect_equal(
    names(snaps_pascal$policies)[1:8],
    c("PolicyNumber", "CarrierName", "InsuredName", "LineOfBusiness", "UnderwriterId", "EffectiveDate", "ExpirationDate", "EvaluationDate")
  )
  expect_equal(
    names(snaps_pascal$claims)[1:6],
    c("ClaimNumber", "PolicyNumber", "CarrierName", "InsuredName", "ClaimantName", "LineOfBusiness")
  )

  # terse_dot
  snaps_dot <- slice_valuation(claims = claims_sim, eval_dates = evals, schema = "terse_dot")
  expect_equal(
    names(snaps_dot$policies)[1:8],
    c("pol.nbr", "carrier", "insured", "lob", "uw.id", "eff.date", "exp.date", "eval.date")
  )
  expect_equal(
    names(snaps_dot$claims)[1:6],
    c("clm.nbr", "pol.nbr", "carrier", "insured", "claimant", "lob")
  )
})

