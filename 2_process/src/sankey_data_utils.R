#' Assemble the source/use Sankey's (category, source, value) flows table
#'
#' Sums the configured column out of whichever table each row names: "wide"/
#' "wide_2020" pull from the already-built averaged wide tables, anything
#' else looks up a raw csv in `raw_csvs`. Duplicate category/source rows are summed.
#'
#' @param flows_config tibble; `p0_sankey_flows_config` (category, source,
#' table, column)
#' @param averaged_wide df; `p2_averaged_wu_wide`
#' @param averaged_wide_2020 df; `p2_averaged_wu_wide_2020`
#' @param raw_csvs named list; file paths for every `table` value that isn't
#' "wide"/"wide_2020", named to match `flows_config$table`
#' @param lower48_only lgl; if `TRUE`, drop AK, HI and territories (by HUC12 or state)
#'
#' @return tibble; category, source, value (mgd)
#'
build_sankey_flows <- function(flows_config, averaged_wide, averaged_wide_2020,
                               raw_csvs, lower48_only = FALSE) {
  # "D" (USDA-suppressed) shows up in the aquaculture columns; as.numeric()
  # turns it into NA, same as the rest of the pipeline's aquaculture handling
  sum_column <- function(df, col) {
    if (lower48_only) df <- filter_lower48(df)
    sum(suppressWarnings(as.numeric(df[[col]])), na.rm = TRUE)
  }

  flows_config |>
    rowwise() |>
    mutate(
      value = switch(table,
        wide = sum_column(averaged_wide, column),
        wide_2020 = sum_column(averaged_wide_2020, column),
        sum_column(readr::read_csv(raw_csvs[[table]], show_col_types = FALSE), column)
      )
    ) |>
    ungroup() |>
    # one flow per category/source
    summarise(value = sum(value), .by = c(category, source))
}

#' Keep only lower-48 (+ DC) rows of a HUC12- or state-level table
#'
#' HUC12 tables drop HUC2 19-22 (AK, HI, PR, Pacific); state tables keep the
#' lower 48 + DC.
#'
#' @param df df; table with a `HUC`, `huc12`/`huc12b` or `STATE` column
#'
#' @return df; lower-48 rows only
#'
filter_lower48 <- function(df) {
  df <- tibble::as_tibble(df)
  huc_col <- grep("^(HUC|huc12b?)$", names(df), ignore.case = TRUE, value = TRUE)[1]
  if (!is.na(huc_col)) {
    huc2 <- substr(stringr::str_pad(as.character(df[[huc_col]]), 12, pad = "0"), 1, 2)
    return(df[!huc2 %in% c("19", "20", "21", "22"), ])
  }
  if ("STATE" %in% names(df)) {
    return(df[df[["STATE"]] %in% c(setdiff(state.abb, c("AK", "HI")), "DC"), ])
  }
  stop("No HUC12 or STATE column to filter to the lower 48.")
}
