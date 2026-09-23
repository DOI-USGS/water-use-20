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
#'
#' @return tibble; category, source, value (mgd)
#'
build_sankey_flows <- function(flows_config, averaged_wide, averaged_wide_2020,
                               raw_csvs) {
  # "D" (USDA-suppressed) shows up in the aquaculture columns; as.numeric()
  # turns it into NA, same as the rest of the pipeline's aquaculture handling
  sum_column <- function(df, col) sum(suppressWarnings(as.numeric(df[[col]])), na.rm = TRUE)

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
