test_that("simulate_claims() returns valid actuarial_claims_sim S3 class", {
  policies <- simulate_policies(n_policies = 30L, seed = 42)
  claims_sim <- simulate_claims(policies = policies, seed = 42)

  expect_s3_class(claims_sim, "actuarial_claims_sim")
  expect_named(
    claims_sim,
    c("master_claims", "transactions", "incurred_history", "policies", "metadata")
  )
  expect_s3_class(claims_sim$master_claims, "tbl_df")
  expect_s3_class(claims_sim$transactions, "tbl_df")
  expect_s3_class(claims_sim$incurred_history, "tbl_df")
})

test_that("simulate_claims() bounds loss dates strictly within policy term", {
  policies <- simulate_policies(n_policies = 50L, seed = 123)
  claims_sim <- simulate_claims(policies = policies, claim_probability = 0.5, seed = 123)

  clms <- claims_sim$master_claims
  expect_gt(nrow(clms), 0L)

  matched_pols <- policies[match(clms$policy_number, policies$policy_number), ]
  expect_equal(
    clms$loss_date >= matched_pols$policy_effective_date,
    rep(TRUE, nrow(clms))
  )
  expect_equal(
    clms$loss_date <= matched_pols$policy_expiration_date,
    rep(TRUE, nrow(clms))
  )
})

test_that("simulate_claims() supports include_revisions = FALSE", {
  policies <- simulate_policies(n_policies = 20L, seed = 55)
  claims_sim <- simulate_claims(
    policies = policies,
    include_revisions = FALSE,
    seed = 55
  )

  expect_s3_class(claims_sim, "actuarial_claims_sim")
  expect_s3_class(claims_sim$incurred_history, "tbl_df")
  expect_gt(nrow(claims_sim$incurred_history), 0L)
})

test_that("simulate_claims() handles zero claims scenario gracefully", {
  policies <- simulate_policies(n_policies = 1L, seed = 999)
  # Force zero claims with seed 999 on 1 policy with low prob
  withr::with_seed(999, {
    claims_sim <- simulate_claims(policies = policies, claim_probability = 0.0001, seed = 999)
  })

  expect_s3_class(claims_sim, "actuarial_claims_sim")
  expect_equal(nrow(claims_sim$master_claims), 0L)
  expect_equal(nrow(claims_sim$transactions), 0L)
  expect_equal(nrow(claims_sim$incurred_history), 0L)
})

test_that("simulate_claims() auto-generates policies when NULL", {
  claims_sim <- simulate_claims(policies = NULL, seed = 777)
  expect_s3_class(claims_sim, "actuarial_claims_sim")
  expect_equal(nrow(claims_sim$policies), 1000L)
})

test_that("print and format methods work cleanly for actuarial_claims_sim", {
  policies <- simulate_policies(n_policies = 10L, seed = 1)
  claims_sim <- simulate_claims(policies = policies, seed = 1)

  fmt <- format(claims_sim)
  expect_type(fmt, "character")
  expect_match(fmt, "<actuarial_claims_sim:")

  out <- capture.output(print(claims_sim))
  expect_equal(out[1], "<actuarial_claims_sim>")
})

test_that("simulate_claims() errors on invalid inputs with snapshots", {
  expect_snapshot(
    error = TRUE,
    simulate_claims(claim_probability = 1.5)
  )

  expect_snapshot(
    error = TRUE,
    simulate_claims(policies = data.frame(invalid_col = 1:5))
  )

  expect_snapshot(
    error = TRUE,
    simulate_claims(max_claims_per_policy = -1L)
  )

  expect_snapshot(
    error = TRUE,
    simulate_claims(ref_claim_size = -500)
  )
})
