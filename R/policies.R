#' Simulate Master Policy Exposures
#'
#' Generates a tidy tibble of synthetic master insurance policy records with
#' realistic policy terms, lines of business, policy limits, deductibles, and
#' written premiums.
#'
#' @param n_policies An integer specifying the number of policies to generate.
#'   Default is `1000L`.
#' @param start_date A \code{Date} object for the earliest policy effective
#'   date. Default is `as.Date("2023-01-01")`.
#' @param end_date A \code{Date} object for the latest policy effective date.
#'   Default is `as.Date("2025-12-31")`.
#' @param lines_of_business A character vector of lines of business. Default
#'   includes Workers' Compensation, General Liability, Commercial Auto,
#'   Property, and Professional Liability.
#' @param lob_probabilities A numeric vector of sampling probabilities for
#'   each line of business, summing to 1.
#' @param policy_duration_days An integer duration of each policy in days.
#'   Default is `365L`.
#' @param carriers A character vector of issuing carrier names.
#' @param schema A character string specifying the column naming schema
#'   (e.g., \code{"standard"}, \code{"legacy_sql"}, \code{"reporting"},
#'   \code{"pascal"}, \code{"terse_dot"}) or a custom named character vector.
#'   Default is \code{"standard"}.
#' @param seed An optional integer random seed for deterministic reproduction.
#'
#' @return A \code{\link[tibble]{tibble}} containing `n_policies` rows with
#'   policy metadata, effective terms, coverage limits, and written premiums.
#'
#' @export
#' @examples
#' policies <- simulate_policies(n_policies = 50L, seed = 123)
#' head(policies)
simulate_policies <- function(
    n_policies = 1000L,
    start_date = as.Date("2023-01-01"),
    end_date = as.Date("2025-12-31"),
    lines_of_business = c(
      "Workers Compensation", "General Liability",
      "Commercial Auto", "Property", "Professional Liability"
    ),
    lob_probabilities = c(0.30, 0.25, 0.20, 0.15, 0.10),
    policy_duration_days = 365L,
    carriers = c(
      "Acme Insurance Co", "National Mutual Group",
      "Pacific Indemnity Corp", "Atlantic Risk Partners"
    ),
    schema = "standard",
    seed = NULL
) {
  if (!is.null(seed)) {
    withr::local_seed(seed)
  }

  n_policies <- validate_count(n_policies)
  policy_duration_days <- validate_count(policy_duration_days)

  if (!inherits(start_date, "Date") || !inherits(end_date, "Date")) {
    rlang::abort(
      c(
        "`start_date` and `end_date` must be Date objects.",
        "x" = sprintf(
          "`start_date` is <%s>, `end_date` is <%s>.",
          class(start_date)[1],
          class(end_date)[1]
        )
      ),
      call = rlang::caller_env()
    )
  }

  if (start_date > end_date) {
    rlang::abort(
      c(
        "`start_date` must be earlier than or equal to `end_date`.",
        "x" = sprintf("`start_date` (%s) is later than `end_date` (%s).", start_date, end_date)
      ),
      call = rlang::caller_env()
    )
  }

  if (length(lines_of_business) != length(lob_probabilities)) {
    rlang::abort(
      c(
        "`lines_of_business` and `lob_probabilities` must have the same length.",
        "x" = sprintf(
          "`lines_of_business` has length %d, but `lob_probabilities` has length %d.",
          length(lines_of_business),
          length(lob_probabilities)
        )
      ),
      call = rlang::caller_env()
    )
  }

  if (abs(sum(lob_probabilities) - 1.0) > 1e-5) {
    rlang::abort(
      c(
        "`lob_probabilities` must sum to 1.",
        "x" = sprintf("Probabilities sum to %s.", format(sum(lob_probabilities), digits = 4))
      ),
      call = rlang::caller_env()
    )
  }

  eff_dates <- random_date(n_policies, start_date, end_date)
  exp_dates <- eff_dates + policy_duration_days

  lob_sample <- sample(
    lines_of_business,
    n_policies,
    replace = TRUE,
    prob = lob_probabilities
  )

  premiums <- round_money(dplyr::case_when(
    lob_sample == "Workers Compensation" ~ stats::runif(n_policies, 10000, 350000),
    lob_sample == "General Liability" ~ stats::runif(n_policies, 8000, 250000),
    lob_sample == "Commercial Auto" ~ stats::runif(n_policies, 15000, 300000),
    lob_sample == "Property" ~ stats::runif(n_policies, 12000, 450000),
    TRUE ~ stats::runif(n_policies, 5000, 200000)
  ))

  exposures <- round_money(premiums * stats::runif(n_policies, 8.0, 25.0))
  deductibles <- sample(
    c(1000, 2500, 5000, 10000, 25000),
    n_policies,
    replace = TRUE,
    prob = c(0.3, 0.3, 0.2, 0.15, 0.05)
  )

  occ_limits <- sample(
    c(500000, 1000000, 2000000),
    n_policies,
    replace = TRUE,
    prob = c(0.3, 0.5, 0.2)
  )

  agg_limits <- occ_limits * sample(
    c(2, 3),
    n_policies,
    replace = TRUE,
    prob = c(0.7, 0.3)
  )

  out <- tibble::tibble(
    policy_id = seq_len(n_policies),
    policy_number = make_id("POL", n_policies),
    carrier_name = sample(carriers, n_policies, replace = TRUE),
    insured_name = sprintf("Commercial Client %04d Corp", seq_len(n_policies)),
    line_of_business = lob_sample,
    underwriter_id = sprintf("UW-%03d", sample(1:20, n_policies, replace = TRUE)),
    policy_effective_date = eff_dates,
    policy_expiration_date = exp_dates,
    written_premium = premiums,
    exposure_amount = exposures,
    deductible_amount = deductibles,
    occurrence_limit = occ_limits,
    aggregate_limit = agg_limits
  )

  apply_schema(out, schema = schema)
}

validate_count <- function(x,
                           arg = rlang::caller_arg(x),
                           call = rlang::caller_env()) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || x <= 0 || as.integer(x) != x) {
    rlang::abort(
      c(
        sprintf("`%s` must be a single positive integer.", arg),
        "x" = sprintf("You supplied an object of class <%s> with value %s.", class(x)[1], deparse(x)[1])
      ),
      call = call
    )
  }
  as.integer(x)
}

round_money <- function(x) {
  round(x, 2)
}

random_date <- function(n, start, end) {
  as.Date(
    sample(as.integer(start):as.integer(end), n, replace = TRUE),
    origin = "1970-01-01"
  )
}

make_id <- function(prefix, n, width = 6L) {
  sprintf("%s-%s", prefix, formatC(seq_len(n), width = width, flag = "0"))
}
