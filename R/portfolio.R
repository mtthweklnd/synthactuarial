#' Simulate End-to-End Actuarial Portfolio and Valuation Snapshots
#'
#' Provides a one-shot convenience pipeline that generates master policy
#' exposures, simulates micro-level claim occurrences and continuous-time
#' development trajectories using \code{SynthETIC} and \code{SPLICE}, and
#' slices the development history into multi-quarter valuation snapshots.
#'
#' @param n_policies An integer specifying the number of master policies.
#'   Default is `1000L`.
#' @param start_date A \code{Date} object for the earliest policy effective
#'   date. Default is `as.Date("2023-01-01")`.
#' @param end_date A \code{Date} object for the simulation horizon end date.
#'   Default is `as.Date("2026-12-31")`.
#' @param eval_dates An optional \code{Date} vector of discrete valuation
#'   snapshot dates. If `NULL`, defaults to quarterly evaluation dates across
#'   the simulation horizon.
#' @param claim_probability A numeric probability in (0, 1] that a policy
#'   incurs at least one claim. Default is `0.35`.
#' @param ref_claim_size A numeric benchmark reference claim severity for
#'   \code{SynthETIC}. Default is `150000`.
#' @param schema A character string specifying the column naming schema
#'   (e.g., \code{"standard"}, \code{"legacy_sql"}, \code{"reporting"},
#'   \code{"pascal"}, \code{"terse_dot"}) or a custom named character vector.
#'   Default is \code{"standard"}.
#' @param seed An optional integer random seed for deterministic reproduction.
#'
#' @return A named list containing:
#'   \item{policies}{Tidy tibble of multi-quarter policy snapshots across
#'     `eval_dates`.}
#'   \item{claims}{Tidy tibble of multi-quarter reported claim snapshots
#'     satisfying canonical actuarial financial identities.}
#'   \item{master_policies}{The underlying master policies tibble.}
#'   \item{claims_sim}{The underlying \code{actuarial_claims_sim} object
#'     containing complete micro-level continuous event histories.}
#'
#' @export
#' @examples
#' portfolio <- simulate_portfolio(n_policies = 20L, seed = 123)
#' names(portfolio)
#' head(portfolio$claims)
simulate_portfolio <- function(
    n_policies = 1000L,
    start_date = as.Date("2023-01-01"),
    end_date = as.Date("2026-12-31"),
    eval_dates = NULL,
    claim_probability = 0.35,
    ref_claim_size = 150000,
    schema = "standard",
    seed = NULL
) {
  if (!is.null(seed)) {
    withr::local_seed(seed)
  }

  if (is.null(eval_dates)) {
    eval_dates <- seq(
      as.Date(start_date) + 90L,
      as.Date(end_date),
      by = "quarter"
    )
  }

  pols <- simulate_policies(
    n_policies = n_policies,
    start_date = start_date,
    end_date = end_date,
    schema = "standard",
    seed = NULL
  )

  clms <- simulate_claims(
    policies = pols,
    claim_probability = claim_probability,
    ref_claim_size = ref_claim_size,
    seed = NULL
  )

  snaps <- slice_valuation(
    claims = clms,
    policies = pols,
    eval_dates = eval_dates,
    schema = schema
  )

  list(
    policies = snaps$policies,
    claims = snaps$claims,
    master_policies = apply_schema(pols, schema = schema),
    claims_sim = clms
  )
}
