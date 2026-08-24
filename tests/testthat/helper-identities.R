#' Custom testthat expectation for actuarial financial identities
#'
#' Asserts that accounting identities hold for 100% of records in claim and policy snapshots.
expect_actuarial_identities <- function(claims = NULL, policies = NULL) {
  if (!is.null(claims) && nrow(claims) > 0) {
    # 1. Gross Incurred Loss Identity
    expected_gross_incurred <- round(claims$gross_loss_paid_amount + claims$gross_loss_reserve_amount, 2)
    expect_equal(
      claims$gross_loss_incurred_amount,
      expected_gross_incurred,
      tolerance = 1e-4,
      info = "Gross loss incurred does not equal gross loss paid + gross loss reserve."
    )

    # 2. Gross Incurred ALAE Identity
    expected_gross_alae <- round(claims$gross_alae_paid_amount + claims$gross_alae_reserve_amount, 2)
    expect_equal(
      claims$gross_alae_incurred_amount,
      expected_gross_alae,
      tolerance = 1e-4,
      info = "Gross ALAE incurred does not equal gross ALAE paid + gross ALAE reserve."
    )

    # 3. Net Loss Paid Identity
    expected_net_paid <- round(pmax(0, claims$gross_loss_paid_amount - claims$gross_recovered_amount), 2)
    expect_equal(
      claims$net_loss_paid_amount,
      expected_net_paid,
      tolerance = 1e-4,
      info = "Net loss paid does not match pmax(0, gross_loss_paid - gross_recovered)."
    )

    # 4. Net Incurred Loss Identity
    expected_net_incurred <- round(claims$net_loss_paid_amount + claims$net_loss_reserve_amount, 2)
    expect_equal(
      claims$net_loss_incurred_amount,
      expected_net_incurred,
      tolerance = 1e-4,
      info = "Net loss incurred does not equal net loss paid + net loss reserve."
    )

    # 5. Net Incurred ALAE Identity
    expected_net_alae_incurred <- round(claims$net_alae_paid_amount + claims$net_alae_reserve_amount, 2)
    expect_equal(
      claims$net_alae_incurred_amount,
      expected_net_alae_incurred,
      tolerance = 1e-4,
      info = "Net ALAE incurred does not equal net ALAE paid + net ALAE reserve."
    )

    # 6. Case Reserves on Closed Claims must strictly be 0.00 across all buckets
    closed_claims <- claims[claims$claim_status == "Closed", ]
    if (nrow(closed_claims) > 0) {
      zeros <- rep(0.00, nrow(closed_claims))
      expect_equal(
        closed_claims$gross_loss_reserve_amount,
        zeros,
        tolerance = 1e-4,
        info = "Closed claims have non-zero gross loss reserve."
      )
      expect_equal(
        closed_claims$gross_alae_reserve_amount,
        zeros,
        tolerance = 1e-4,
        info = "Closed claims have non-zero gross ALAE reserve."
      )
      expect_equal(
        closed_claims$net_loss_reserve_amount,
        zeros,
        tolerance = 1e-4,
        info = "Closed claims have non-zero net loss reserve."
      )
      expect_equal(
        closed_claims$net_alae_reserve_amount,
        zeros,
        tolerance = 1e-4,
        info = "Closed claims have non-zero net ALAE reserve."
      )
    }

    # 7. IBNR Filtering: reported_date <= evaluation_date
    if ("reported_date" %in% names(claims) && "evaluation_date" %in% names(claims)) {
      diff_days <- as.integer(claims$reported_date - claims$evaluation_date)
      expect_lte(
        max(diff_days),
        0L
      )
    }
  }

  if (!is.null(policies) && nrow(policies) > 0) {
    # 8. Earned Premium bounds: 0 <= earned_premium <= written_premium
    expect_gte(
      min(policies$earned_premium),
      0.00
    )
    expect_lte(
      max(policies$earned_premium - policies$written_premium),
      0.01
    )
  }

  invisible(TRUE)
}
