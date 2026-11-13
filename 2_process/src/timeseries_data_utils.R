#' Tidy the historic county withdrawals to long format
#'
#' @param historic df; `p1_historic_county_raw_df`
#' @param codes_config tibble; `p0_timeseries_codes_config`
#' @param states chr; state abbreviations to keep
#'
#' @return tibble; year, category, source, salinity ("Fresh"/"Saline"), value
#'
tidy_historic_withdrawals <- function(historic, codes_config, states) {
  tibble::as_tibble(historic) |>
    filter(State %in% states) |>
    pivot_longer(-c(Year, State), names_to = "column", values_to = "value") |>
    tidyr::separate_wider_regex(
      column, c(code = "[A-Z]+", "-W", source = "GW|SW", salinity = "Fr|Sa")
    ) |>
    # between() joins need dplyr (not supported by tidytable)
    dplyr::inner_join(codes_config,
                      by = dplyr::join_by(code, dplyr::between(Year, start_year, end_year))) |>
    summarise(value = sum(value, na.rm = TRUE), .by = c(Year, category, source, salinity)) |>
    transmute(year = Year, category,
              source = if_else(source == "GW", "Groundwater", "Surface water"),
              salinity = if_else(salinity == "Fr", "Fresh", "Saline"),
              value)
}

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
  historic_tbl <- tidy_historic_withdrawals(historic, codes_config, states) |>
    summarise(value = sum(value), .by = c(year, category, source))

  flows_2020 |>
    tibble::as_tibble() |>
    # Sankey marks domestic with a caption asterisk
    dplyr::transmute(year = 2020L, category = sub("\\*$", "", category), source, value) |>
    dplyr::bind_rows(historic_tbl) |>
    dplyr::arrange(category, year, source)
}

#' Build the national 1985-2020 time series for one source by salinity
#'
#' 2020 fresh is the Sankey total for `water_source` less `saline_2020`.
#'
#' @param historic df; `p1_historic_county_raw_df`
#' @param codes_config tibble; `p0_timeseries_codes_config`
#' @param flows_2020 tibble; `p2_sankey_flows_tbl`
#' @param water_source chr; "Groundwater" or "Surface water"
#' @param saline_2020 num; 2020 saline withdrawals for `water_source` (Mgal/d)
#' @param states chr; state abbreviations to keep
#'
#' @return tibble; year, salinity, value (Mgal/d)
#'
build_salinity_timeseries <- function(historic, codes_config, flows_2020, water_source,
                                      saline_2020, states) {
  total_2020 <- sum(flows_2020[["value"]][flows_2020[["source"]] == water_source])

  tidy_historic_withdrawals(historic, codes_config, states) |>
    filter(source == water_source) |>
    summarise(value = sum(value), .by = c(year, salinity)) |>
    bind_rows(tibble::tibble(year = 2020L, salinity = c("Fresh", "Saline"),
                             value = c(total_2020 - saline_2020, saline_2020))) |>
    arrange(year, salinity)
}

#' Sum one column of a raw csv
#'
#' @param in_csv chr; csv path
#' @param col chr; column to sum
#' @param lower48_only lgl; if `TRUE`, drop AK, HI and territories (`filter_lower48()`)
#'
#' @return num; column total (NA removed)
#'
sum_csv_col <- function(in_csv, col = "ANNUAL", lower48_only = FALSE) {
  d <- readr::read_csv(in_csv, show_col_types = FALSE)
  if (lower48_only) d <- filter_lower48(d)
  sum(d[[col]], na.rm = TRUE)
}

#' Write the data behind one time series chart
#'
#' @param data tibble; `p2_timeseries_tbl` or a subset
#' @param fill_col chr; column the chart stacks by ("source" or "category")
#' @param out_file chr; output csv path
#'
#' @return chr; `out_file` (year, one column per `fill_col` value, total; Mgal/d)
#'
write_timeseries_csv <- function(data, fill_col, out_file) {
  tibble::as_tibble(data) |>
    summarise(value = sum(value), .by = c(year, all_of(fill_col))) |>
    pivot_wider(names_from = all_of(fill_col), values_from = value) |>
    mutate(total = rowSums(across(-year), na.rm = TRUE),
           across(-year, \(x) round(x, 1))) |>
    arrange(year) |>
    readr::write_csv(out_file)

  return(out_file)
}

#' Build a plain-text summary for one time series chart
#'
#' 1985-2015 trend and 2020 are reported separately, since 2020 uses modeled
#' estimates.
#'
#' @param data tibble; `p2_timeseries_tbl` or a subset
#' @param label chr; what is summarized, e.g. "Irrigation" or "Total"
#' @param fill_col chr; column the chart stacks by ("source", "category" or "salinity")
#' @param years num; the chart's years
#' @param out_file chr; output txt path
#'
#' @return chr; `out_file`
#'
build_timeseries_summary_text <- function(data, label, fill_col, years, out_file) {
  mgd <- \(x) format(round(x), big.mark = ",")
  data <- tibble::as_tibble(data)

  by_year <- data |> summarise(value = sum(value), .by = year) |> arrange(year)
  hist <- filter(by_year, year < 2020)
  first <- hist[1, ]
  last <- hist[nrow(hist), ]
  peak <- hist[which.max(hist[["value"]]), ]
  change <- round(100 * (last[["value"]] - first[["value"]]) / first[["value"]])

  lines <- sprintf(
    "From %s to %s, %s withdrawals peaked in %s at about %s Mgal/d and were about %s Mgal/d in %s (%s%% from %s).",
    first[["year"]], last[["year"]], tolower(label), peak[["year"]], mgd(peak[["value"]]), mgd(last[["value"]]),
    last[["year"]], sprintf("%+d", change), first[["year"]])
  lines <- c(lines, sprintf(
    "• In 2020, withdrawals were about %s Mgal/d. 2020 values are modeled estimates, so the change from %s partly reflects different methods.",
    mgd(by_year[["value"]][by_year[["year"]] == 2020]), last[["year"]]))

  # share of groundwater (category), saline (groundwater) or top two categories (total)
  share_of <- \(y, keep, digits = 0) {
    d <- filter(data, year == y)
    round(100 * sum(d[["value"]][d[[fill_col]] %in% keep]) / sum(d[["value"]]), digits)
  }
  if (fill_col == "salinity") {
    # which 2020 categories have saline estimates
    saline_note <- if (label == "Groundwater") "2020 saline groundwater is mining only" else
      "2020 saline is thermoelectric and mining only"
    lines <- c(lines, sprintf(
      "• Saline water was about %s%% of %s withdrawals in %s, %s%% in %s, and %s%% in 2020 (%s).",
      share_of(first[["year"]], "Saline", 1), tolower(label), first[["year"]],
      share_of(last[["year"]], "Saline", 1), last[["year"]], share_of(2020, "Saline", 1), saline_note))
  } else if (fill_col == "source") {
    lines <- c(lines, sprintf(
      "• Groundwater supplied about %s%% of withdrawals in %s, %s%% in %s, and %s%% in 2020%s.",
      share_of(first[["year"]], "Groundwater"), first[["year"]], share_of(last[["year"]], "Groundwater"),
      last[["year"]], share_of(2020, "Groundwater"),
      if (label %in% c("Domestic", "Total")) " (2020 domestic assumed groundwater)" else ""))
  } else {
    top <- data |>
      filter(year == 2020) |>
      summarise(value = sum(value), .by = all_of(fill_col)) |>
      arrange(desc(value)) |>
      pull(1)
    top <- top[1:2]
    lines <- c(lines, sprintf(
      "• %s and %s made up about %s%% of withdrawals in %s and %s%% in 2020.",
      top[1], tolower(top[2]), share_of(first[["year"]], top), first[["year"]], share_of(2020, top)))
  }

  missing <- setdiff(years, by_year[["year"]])
  if (length(missing)) lines <- c(lines, sprintf(
    "• Not reported separately in %s.", paste(missing, collapse = ", ")))

  writeLines(lines, out_file)
  return(out_file)
}
