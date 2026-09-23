#' Build the national 1985-2020 water use time series by category and source
#'
#' 1985-2015 from the USGS county files (fresh + saline, mapped to categories
#' by `codes_config`); 2020 from the Sankey flows.
#'
#' @param historic df; `p1_historic_county_raw_df`
#' @param codes_config tibble; `p0_timeseries_codes_config`
#' @param flows_2020 tibble; `p2_sankey_flows_tbl`
#' @param states chr; state abbreviations to keep
#'
#' @return tibble; year, category, source, value (Mgal/d)
#'
build_wu_timeseries <- function(historic, codes_config, flows_2020, states) {
  historic_tbl <- tibble::as_tibble(historic) |>
    dplyr::filter(State %in% states) |>
    tidyr::pivot_longer(-c(Year, State), names_to = "column", values_to = "value") |>
    tidyr::separate_wider_regex(
      column, c(code = "[A-Z]+", "-W", source = "GW|SW", salinity = "Fr|Sa")
    ) |>
    dplyr::inner_join(codes_config,
                      by = dplyr::join_by(code, dplyr::between(Year, start_year, end_year))) |>
    dplyr::summarise(value = sum(value, na.rm = TRUE), .by = c(Year, category, source)) |>
    dplyr::transmute(year = Year, category,
                     source = dplyr::if_else(source == "GW", "Groundwater", "Surface water"),
                     value)

  flows_2020 |>
    tibble::as_tibble() |>
    # Sankey marks domestic with a caption asterisk
    dplyr::transmute(year = 2020L, category = sub("\\*$", "", category), source, value) |>
    dplyr::bind_rows(historic_tbl) |>
    dplyr::arrange(category, year, source)
}
