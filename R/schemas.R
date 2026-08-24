#' List Available Column Naming Schemas
#'
#' Returns a character vector of supported column naming schema identifiers,
#' including standard clean snake_case and realistic legacy, reporting, and
#' system presets.
#'
#' @param include_aliases A logical indicating whether to include recognized
#'   preset aliases (such as \code{"screaming"}, \code{"title"}, and
#'   \code{"dot_case"}). Default is \code{FALSE}.
#'
#' @return A character vector of schema identifier strings.
#'
#' @export
#' @examples
#' available_schemas()
#' available_schemas(include_aliases = TRUE)
available_schemas <- function(include_aliases = FALSE) {
  canonical <- c("standard", "legacy_sql", "reporting", "pascal", "terse_dot")
  if (isTRUE(include_aliases)) {
    c(canonical, "screaming", "title", "dot_case")
  } else {
    canonical
  }
}

#' Apply Column Naming Schema to Actuarial Data
#'
#' Transforms column names of policy, claim, or valuation snapshot data frames
#' to match realistic source system formats, reporting headers, or legacy
#' shorthand schemas.
#'
#' @param data A \code{data.frame} or \code{\link[tibble]{tibble}} whose
#'   columns are to be renamed.
#' @param schema A character string specifying a preset schema name (one of
#'   \code{"standard"}, \code{"legacy_sql"}, \code{"reporting"},
#'   \code{"pascal"}, \code{"terse_dot"}, or aliases like \code{"screaming"},
#'   \code{"title"}, \code{"dot_case"}), or a named character vector of custom
#'   mappings \code{c(old_name = "new_name", ...)}. Default is
#'   \code{"standard"}.
#'
#' @return A \code{\link[tibble]{tibble}} with columns renamed according to the
#'   specified schema. Unmapped columns are preserved with their original names.
#'
#' @export
#' @examples
#' pols <- simulate_policies(n_policies = 5L, seed = 42)
#' apply_schema(pols, schema = "legacy_sql")
#' apply_schema(pols, schema = "reporting")
#' apply_schema(pols, schema = "pascal")
#' apply_schema(pols, schema = "terse_dot")
apply_schema <- function(data, schema = "standard") {
  if (!is.data.frame(data)) {
    rlang::abort(
      c(
        "`data` must be a data frame or tibble.",
        "x" = sprintf("You supplied an object of class <%s>.", class(data)[1])
      ),
      call = rlang::caller_env()
    )
  }

  if (is.null(schema)) {
    return(tibble::as_tibble(data))
  }

  if (is.character(schema) && length(schema) == 1L && !is.null(names(schema))) {
    # Single named element: treat as custom map
    mapping <- schema
  } else if (is.character(schema) && length(schema) == 1L) {
    schema_key <- tolower(trimws(schema))
    if (schema_key == "standard") {
      return(tibble::as_tibble(data))
    }

    schema_key <- resolve_schema_alias(schema_key)
    dicts <- schema_dictionaries()

    if (!schema_key %in% names(dicts)) {
      valid <- paste(available_schemas(include_aliases = TRUE), collapse = ", ")
      rlang::abort(
        c(
          sprintf("Unknown `schema`: '%s'.", schema),
          "i" = sprintf("Must be one of: %s.", valid)
        ),
        call = rlang::caller_env()
      )
    }

    mapping <- dicts[[schema_key]]
  } else if (is.character(schema) && length(schema) > 1L && !is.null(names(schema))) {
    mapping <- schema
  } else {
    rlang::abort(
      c(
        "`schema` must be a valid schema name string or a named character vector.",
        "x" = sprintf("You supplied an object of class <%s>.", class(schema)[1])
      ),
      call = rlang::caller_env()
    )
  }

  current_cols <- names(data)
  new_cols <- vapply(current_cols, function(col) {
    if (col %in% names(mapping)) {
      unname(mapping[[col]])
    } else {
      col
    }
  }, character(1), USE.NAMES = FALSE)

  names(data) <- new_cols
  tibble::as_tibble(data)
}

resolve_schema_alias <- function(key) {
  switch(
    key,
    "screaming" = "legacy_sql",
    "title" = "reporting",
    "dot_case" = "terse_dot",
    key
  )
}

schema_dictionaries <- function() {
  list(
    legacy_sql = c(
      policy_id = "POL_ID",
      policy_number = "POL_NBR",
      carrier_name = "CARRIER_NM",
      insured_name = "INSURED_NM",
      line_of_business = "LOB",
      underwriter_id = "UW_ID",
      policy_effective_date = "EFF_DT",
      policy_expiration_date = "EXP_DT",
      evaluation_date = "EVAL_DT",
      written_premium = "WRTN_PREM",
      earned_premium = "EARN_PREM",
      exposure_amount = "EXPOSURE_AMT",
      deductible_amount = "DED_AMT",
      occurrence_limit = "OCC_LMT",
      aggregate_limit = "AGG_LMT",
      is_policy_inforce = "INFORCE_FLG",
      claim_id = "CLM_ID",
      claim_number = "CLM_NBR",
      claimant_name = "CLM_NAME",
      coverage_type = "CVG_TYP",
      loss_cause = "LOSS_CAUSE",
      accident_state = "LOSS_STATE",
      adjuster_id = "ADJ_ID",
      catastrophe_code = "CAT_CD",
      loss_date = "LOSS_DT",
      reported_date = "REP_DT",
      close_date = "CLS_DT",
      settlement_date = "SETTLE_DT",
      claim_status = "CLM_STAT",
      claim_size = "CLM_AMT",
      has_recovery = "RECOV_FLG",
      recovery_rate = "RECOV_PCT",
      occurrence_time = "OCC_TIME",
      notif_time = "NOTIF_TIME",
      settlement_time = "SETTLE_TIME",
      gross_loss_paid_amount = "PD_LOSS",
      gross_loss_reserve_amount = "CASE_RESV",
      gross_loss_incurred_amount = "INC_LOSS",
      gross_alae_paid_amount = "ALAE_PD",
      gross_alae_reserve_amount = "ALAE_RESV",
      gross_alae_incurred_amount = "ALAE_INC",
      gross_recovered_amount = "SALV_SUBRO",
      net_loss_paid_amount = "NET_PD_LOSS",
      net_loss_reserve_amount = "NET_CASE_RESV",
      net_loss_incurred_amount = "NET_INC_LOSS",
      net_alae_paid_amount = "NET_ALAE_PD",
      net_alae_reserve_amount = "NET_ALAE_RESV",
      net_alae_incurred_amount = "NET_ALAE_INC"
    ),
    reporting = c(
      policy_id = "Policy ID",
      policy_number = "Policy Number",
      carrier_name = "Carrier Name",
      insured_name = "Insured Name",
      line_of_business = "Line of Business",
      underwriter_id = "Underwriter ID",
      policy_effective_date = "Effective Date",
      policy_expiration_date = "Expiration Date",
      evaluation_date = "Evaluation Date",
      written_premium = "Written Premium",
      earned_premium = "Earned Premium",
      exposure_amount = "Exposure Amount",
      deductible_amount = "Deductible",
      occurrence_limit = "Occurrence Limit",
      aggregate_limit = "Aggregate Limit",
      is_policy_inforce = "Policy In Force",
      claim_id = "Claim ID",
      claim_number = "Claim Number",
      claimant_name = "Claimant Name",
      coverage_type = "Coverage Type",
      loss_cause = "Loss Cause",
      accident_state = "Accident State",
      adjuster_id = "Adjuster ID",
      catastrophe_code = "Catastrophe Code",
      loss_date = "Loss Date",
      reported_date = "Reported Date",
      close_date = "Close Date",
      settlement_date = "Settlement Date",
      claim_status = "Claim Status",
      claim_size = "Claim Size",
      has_recovery = "Has Recovery",
      recovery_rate = "Recovery Rate",
      occurrence_time = "Occurrence Time",
      notif_time = "Notification Time",
      settlement_time = "Settlement Time",
      gross_loss_paid_amount = "Gross Loss Paid",
      gross_loss_reserve_amount = "Gross Loss Reserve",
      gross_loss_incurred_amount = "Gross Loss Incurred",
      gross_alae_paid_amount = "Gross ALAE Paid",
      gross_alae_reserve_amount = "Gross ALAE Reserve",
      gross_alae_incurred_amount = "Gross ALAE Incurred",
      gross_recovered_amount = "Gross Recovered",
      net_loss_paid_amount = "Net Loss Paid",
      net_loss_reserve_amount = "Net Loss Reserve",
      net_loss_incurred_amount = "Net Loss Incurred",
      net_alae_paid_amount = "Net ALAE Paid",
      net_alae_reserve_amount = "Net ALAE Reserve",
      net_alae_incurred_amount = "Net ALAE Incurred"
    ),
    pascal = c(
      policy_id = "PolicyId",
      policy_number = "PolicyNumber",
      carrier_name = "CarrierName",
      insured_name = "InsuredName",
      line_of_business = "LineOfBusiness",
      underwriter_id = "UnderwriterId",
      policy_effective_date = "EffectiveDate",
      policy_expiration_date = "ExpirationDate",
      evaluation_date = "EvaluationDate",
      written_premium = "WrittenPremium",
      earned_premium = "EarnedPremium",
      exposure_amount = "ExposureAmount",
      deductible_amount = "DeductibleAmount",
      occurrence_limit = "OccurrenceLimit",
      aggregate_limit = "AggregateLimit",
      is_policy_inforce = "IsPolicyInforce",
      claim_id = "ClaimId",
      claim_number = "ClaimNumber",
      claimant_name = "ClaimantName",
      coverage_type = "CoverageType",
      loss_cause = "LossCause",
      accident_state = "AccidentState",
      adjuster_id = "AdjusterId",
      catastrophe_code = "CatastropheCode",
      loss_date = "LossDate",
      reported_date = "ReportedDate",
      close_date = "CloseDate",
      settlement_date = "SettlementDate",
      claim_status = "ClaimStatus",
      claim_size = "ClaimSize",
      has_recovery = "HasRecovery",
      recovery_rate = "RecoveryRate",
      occurrence_time = "OccurrenceTime",
      notif_time = "NotifTime",
      settlement_time = "SettlementTime",
      gross_loss_paid_amount = "GrossLossPaidAmount",
      gross_loss_reserve_amount = "GrossLossReserveAmount",
      gross_loss_incurred_amount = "GrossLossIncurredAmount",
      gross_alae_paid_amount = "GrossAlaePaidAmount",
      gross_alae_reserve_amount = "GrossAlaeReserveAmount",
      gross_alae_incurred_amount = "GrossAlaeIncurredAmount",
      gross_recovered_amount = "GrossRecoveredAmount",
      net_loss_paid_amount = "NetLossPaidAmount",
      net_loss_reserve_amount = "NetLossReserveAmount",
      net_loss_incurred_amount = "NetLossIncurredAmount",
      net_alae_paid_amount = "NetAlaePaidAmount",
      net_alae_reserve_amount = "NetAlaeReserveAmount",
      net_alae_incurred_amount = "NetAlaeIncurredAmount"
    ),
    terse_dot = c(
      policy_id = "pol.id",
      policy_number = "pol.nbr",
      carrier_name = "carrier",
      insured_name = "insured",
      line_of_business = "lob",
      underwriter_id = "uw.id",
      policy_effective_date = "eff.date",
      policy_expiration_date = "exp.date",
      evaluation_date = "eval.date",
      written_premium = "wrtn.prem",
      earned_premium = "earn.prem",
      exposure_amount = "exposure",
      deductible_amount = "deductible",
      occurrence_limit = "occ.lmt",
      aggregate_limit = "agg.lmt",
      is_policy_inforce = "inforce",
      claim_id = "clm.id",
      claim_number = "clm.nbr",
      claimant_name = "claimant",
      coverage_type = "cov.type",
      loss_cause = "cause",
      accident_state = "state",
      adjuster_id = "adj.id",
      catastrophe_code = "cat.code",
      loss_date = "loss.date",
      reported_date = "rep.date",
      close_date = "cls.date",
      settlement_date = "settle.date",
      claim_status = "clm.status",
      claim_size = "clm.amt",
      has_recovery = "recov.flag",
      recovery_rate = "recov.pct",
      occurrence_time = "occ.time",
      notif_time = "notif.time",
      settlement_time = "settle.time",
      gross_loss_paid_amount = "pd.loss",
      gross_loss_reserve_amount = "case.resv",
      gross_loss_incurred_amount = "inc.loss",
      gross_alae_paid_amount = "alae.pd",
      gross_alae_reserve_amount = "alae.resv",
      gross_alae_incurred_amount = "alae.inc",
      gross_recovered_amount = "salvage",
      net_loss_paid_amount = "net.pd.loss",
      net_loss_reserve_amount = "net.case.resv",
      net_loss_incurred_amount = "net.inc.loss",
      net_alae_paid_amount = "net.alae.pd",
      net_alae_reserve_amount = "net.alae.resv",
      net_alae_incurred_amount = "net.alae.inc"
    )
  )
}
