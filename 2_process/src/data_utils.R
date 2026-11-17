#' Filter wide-format data to subset of years
#'
#' @param data wide-format dataframe, with yyyy_mm columns
#' @param years years to which to filter the data
#'
#' @return filtered wide-format dataframe
#' 
filter_wide_data <- function(data, years) {
  # Data is wide w/ column per HUC
  data |>
    tidytable::filter(stringr::str_sub(year_month, 1, 4) %in% years)
}

#' Munge water use data
#'
#' @param filepath file path for raw wide-format water use data
#' @param years vector of years to which to subset the data
#'
#' @return filtered water use data, in long format
#' 
munge_wu_data <- function(filepath, years) {
  # Data is wide w/ column per HUC
  data <- tidytable::fread(filepath, header = TRUE) |>
    filter_wide_data(years = years) |>
    tidytable::pivot_longer(cols = -year_month, 
                            names_to = 'HUC', 
                            values_to = 'wu_mgd') |>
    tidytable::separate_wider_delim(year_month, 
                                    delim = "-", names = c("year", "month")) |>
    tidytable::mutate(year = as.integer(year), 
                      month = as.integer(month), 
                      wu_mgd = as.double(wu_mgd)) 
}

#' Years covered by a map or summary
#'
#' Sectors are configured with their own averaging window (`map_start_year` to
#' `map_end_year`). Setting `avg_2020` narrows any window to calendar year 2020
#' so sectors spanning several years can also be shown on the same single-year
#' basis as the sectors that only have 2020 data.
#'
#' @param years num; the configured year window
#' @param avg_2020 lgl; if `TRUE`, restrict to calendar year 2020
#'
#' @return num; years to aggregate over
#'
resolve_wu_years <- function(years, avg_2020) {
  if (isTRUE(avg_2020)) 2020L else years
}

#' Average water use data over selected years
#'
#' @param filepath file path for raw wide-format water use data
#' @param years vector of years to which to subset the data before aggregation
#' @param var abbreviated name of the water use variable - added as a column to
#' the data
#' @param avg_2020 lgl; if `TRUE`, average calendar year 2020 only rather than
#' the configured year window
#'
#' @return water use data averaged over `years` for each HUC12
#'
average_wu_data <- function(filepath, years, var, avg_2020) {

  years <- resolve_wu_years(years, avg_2020)
  data <- munge_wu_data(filepath, years)
  
  data |>
    # Aggregate temporally to get average water use in each year
    tidytable::mutate(
      date = lubridate::make_date(year, month, 1),
      days_per_month = lubridate::days_in_month(date),
      wu_mgm = wu_mgd * days_per_month) |>
    tidytable::summarise(wu_mgy = sum(wu_mgm),
                         wu_mgd = sum(wu_mgm)/sum(days_per_month),
                         .by = c(HUC, year))  |>
    # Get average water use across years
    tidytable::summarise(mean_value = mean(wu_mgd), .by = HUC) |>
    tidytable::mutate(var = var)
}

#' Get the month range averaged into a map
#'
#' Reads the `year_month` column of a wide-format water use csv, keeps the focal
#' years, and returns the first and last month actually present.
#'
#' @param filepath file path for wide-format water use data
#' @param years vector of focal years the average covers
#' @param avg_2020 lgl; if `TRUE`, report the range for calendar year 2020 only
#'
#' @return tibble with one row: `start_ym` and `end_ym` ("YYYY-MM")
#'
wu_date_range <- function(filepath, years, avg_2020) {
  years <- resolve_wu_years(years, avg_2020)
  ym <- tidytable::fread(filepath, header = TRUE, select = "year_month")[["year_month"]]
  ym <- ym[substr(ym, 1, 4) %in% years]
  tibble::tibble(start_ym = min(ym), end_ym = max(ym))
}

#' Munge a ScienceBase monthly water use csv to wide format
#'
#' Reshape  monthly csv into the wide `year_month` x HUC12 layout the processing targets
#' expect. Handles the industrial, livestock, and mining HUC12b files.
#'
#' @param in_csv chr; filepath to the monthly csv
#' @param year num; data year (used to build the `year_month` values)
#' @param out_dir chr; output directory path
#' @param out_file chr; output filename for csv
#'
#' @return chr; path to the munged wide csv
#'
munge_sb_monthly_wu_data <- function(in_csv, year, out_dir, out_file) {
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  out_filepath <- file.path(out_dir, out_file)

  wu_data <- readr::read_csv(in_csv, show_col_types = FALSE)

  huc_col <- grep("^huc12b?$", names(wu_data), ignore.case = TRUE, value = TRUE)
  if (length(huc_col) != 1) {
    cli::cli_abort(c(
      "Expected exactly one HUC12 column in {.file {in_csv}}, found {length(huc_col)}.",
      "i" = "Looked for {.field huc12} or {.field huc12b}, case-insensitively."
    ))
  }
  wu_data <- dplyr::rename(wu_data, huc12 = dplyr::all_of(huc_col))

  # monthly point-estimate columns, in calendar order. Named exactly rather than
  # pattern-matched so the percentile columns (P05_MONTH_1, ...) are excluded
  month_cols <- if (all(month.abb %in% names(wu_data))) {
    month.abb
  } else {
    paste0("MONTH_", 1:12)
  }
  if (!all(month_cols %in% names(wu_data))) {
    cli::cli_abort(c(
      "Could not find the 12 monthly columns in {.file {in_csv}}.",
      "i" = "Expected {.field Jan}..{.field Dec} or {.field MONTH_1}..{.field MONTH_12}."
    ))
  }

  wu_data |>
    dplyr::mutate(huc12 = stringr::str_pad(as.character(huc12), 12,
                                           side = "left", pad = "0")) |>
    dplyr::select(huc12, dplyr::all_of(month_cols)) |>
    # blank months are 0 in partly reported HUC12s (as in the source annual); all-blank stay NA
    dplyr::mutate(
      reported = rowSums(!is.na(dplyr::pick(dplyr::all_of(month_cols)))) > 0,
      dplyr::across(dplyr::all_of(month_cols),
                    \(x) dplyr::if_else(is.na(x) & reported, 0, as.numeric(x)))
    ) |>
    dplyr::select(-reported) |>
    # a few HUC12s are duplicated in the source; keep one row per HUC12
    dplyr::distinct(huc12, .keep_all = TRUE) |>
    tidyr::pivot_longer(cols = -huc12, names_to = "month", values_to = "wd") |>
    dplyr::mutate(year_month = stringr::str_glue(
      "{year}-{stringr::str_pad(match(month, month_cols), 2, 'left', '0')}")) |>
    tidyr::pivot_wider(id_cols = year_month, names_from = huc12,
                       values_from = wd) |>
    readr::write_csv(file = out_filepath)

  return(out_filepath)
}

#' Sum per-category withdrawals into a single Total Water Use column
#'
#' Vars with `map_start_year < 2020` (public supply, thermoelectric) are
#' multi-year averages in `averaged_wide`, so their 2020 value is pulled from
#' `averaged_wide_2020` instead; everything else is already single-year.
#' Missing values are treated as 0 so partial totals still show.
#'
#' @param averaged_wide df; per-HUC12 values, wide (HUC + one column per var)
#' @param averaged_wide_2020 df; same shape, calendar-year-2020-only
#' @param vars_tbl tibble; config rows for the variables to sum (var,
#' map_start_year)
#' @param total_var chr; name to give the summed column
#'
#' @return tibble; HUC + one summed column named `total_var`
#'
build_total_wu_wide <- function(averaged_wide, averaged_wide_2020, vars_tbl,
                                total_var) {
  vars_2020 <- vars_tbl[["var"]][vars_tbl[["map_start_year"]] < 2020]
  vars_regular <- vars_tbl[["var"]][vars_tbl[["map_start_year"]] >= 2020]

  wide_2020 <- dplyr::select(averaged_wide_2020, HUC, dplyr::all_of(vars_2020))
  wide_regular <- dplyr::select(averaged_wide, HUC, dplyr::all_of(vars_regular))

  dplyr::full_join(wide_2020, wide_regular, by = "HUC") |>
    dplyr::mutate(dplyr::across(-HUC, ~ tidyr::replace_na(.x, 0))) |>
    dplyr::mutate(!!total_var := rowSums(dplyr::across(-HUC))) |>
    dplyr::select(HUC, dplyr::all_of(total_var))
}

#' Sum per-category components into one source/salinity Total column
#'
#' "wide"/"wide_2020" components come from the averaged tables; others from a
#' raw HUC12b csv's annual column. Missing values count as 0.
#'
#' @param components tibble; `p0_total_wu_components_config` rows for one map
#' @param averaged_wide df; per-HUC12 values, wide
#' @param averaged_wide_2020 df; same, calendar year 2020 only
#' @param raw_csvs named list; csv paths, named to match `components$table`
#'
#' @return tibble; HUC + one summed column named after `components$var`
#'
build_total_wu_split_wide <- function(components, averaged_wide,
                                      averaged_wide_2020, raw_csvs) {
  total_var <- unique(components[["var"]])

  read_component <- function(table, column) {
    switch(table,
      wide = tibble::as_tibble(averaged_wide) |>
        dplyr::select(HUC, value = dplyr::all_of(column)),
      wide_2020 = tibble::as_tibble(averaged_wide_2020) |>
        dplyr::select(HUC, value = dplyr::all_of(column)),
      # read as character so HUC12 leading zeros survive
      readr::read_csv(raw_csvs[[table]], col_types = readr::cols(.default = "c")) |>
        dplyr::rename(HUC = dplyr::matches("^huc12b?$", ignore.case = TRUE)) |>
        dplyr::transmute(HUC = stringr::str_pad(HUC, 12, side = "left", pad = "0"),
                         value = as.numeric(.data[[column]])) |>
        # a few HUC12s are duplicated in the source; keep one row per HUC12
        dplyr::distinct(HUC, .keep_all = TRUE)
    )
  }

  purrr::map2(components[["table"]], components[["column"]], read_component) |>
    dplyr::bind_rows() |>
    dplyr::summarise(!!total_var := sum(value, na.rm = TRUE), .by = HUC)
}

#' Build a plain-text summary for a Total Water Use map
#'
#' @param total_wide tibble; HUC + the summed total column
#' @param crosswalk tibble; HUC12 -> region crosswalk
#' @param config tibble; the total map's config row
#' @param out_dir chr; output directory
#'
#' @return chr; path to `{wu_cat}_summary.txt`
#'
build_total_wu_summary_text <- function(total_wide, crosswalk, config, out_dir) {
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  wu_var <- config[["var"]]
  mgd <- \(x) format(round(x), big.mark = ",")
  pct <- \(x) paste0("about ", ifelse(x >= 0.1, round(x, 1), signif(x, 1)), "%")

  # lower 48 only (drops AK/HI mining + livestock), matching the Sankey
  total_wide <- filter_lower48(total_wide)
  national <- sum(total_wide[[wu_var]], na.rm = TRUE)

  reg <- total_wide |>
    dplyr::left_join(crosswalk, by = c("HUC" = "HUC12")) |>
    dplyr::filter(!is.na(Region_nam) & Region_nam != "NULL") |>
    dplyr::summarise(mgd = sum(.data[[wu_var]], na.rm = TRUE), .by = Region_nam) |>
    # only regions with withdrawals
    dplyr::filter(mgd > 0) |>
    dplyr::mutate(pct = 100 * mgd / national) |>
    dplyr::arrange(dplyr::desc(mgd))
  lo <- reg[nrow(reg), ]

  lines <- sprintf(
    "In calendar year 2020, about %s mgd of %s was withdrawn across the lower 48 United States, summed across %s.",
    mgd(national), config[["summary_water"]], config[["summary_categories"]])
  lines <- c(lines, sprintf(
    "• The %s hydrologic region withdrew the most at %s (%s mgd), followed by %s at %s (%s mgd). The %s region used the least, with about %s mgd (%s).",
    reg[["Region_nam"]][1], pct(reg[["pct"]][1]), mgd(reg[["mgd"]][1]),
    reg[["Region_nam"]][2], pct(reg[["pct"]][2]), mgd(reg[["mgd"]][2]),
    lo[["Region_nam"]], mgd(lo[["mgd"]]), pct(lo[["pct"]])))
  lines <- c(lines, paste("•", config[["map_note"]]))

  out_path <- file.path(out_dir, paste0(gsub(" ", "_", config[["wu_cat"]]), "_summary.txt"))
  writeLines(lines, out_path)
  return(out_path)
}

#' Summarize a variable's HUC12 water use by IWAAS hydrologic region
#'
#' Joins one variable's per-HUC12 averages to the HUC12 -> region crosswalk and
#' rolls up to region, with regional totals, share of the national total, HUC12
#' counts, and the within-region distribution.
#'
#' @param averaged tibble; one variable's per-HUC12 averages (HUC, mean_value)
#' @param data_config_tbl tibble; config row for the variable
#' @param crosswalk tibble; HUC12 -> region crosswalk (HUC12, Region, Region_nam,
#' AggRegion, AggRegion_nam)
#' @param out_dir chr; output directory path
#' @param avg_2020 lgl; if `TRUE`, `averaged` covers calendar year 2020 only -
#' written to `{var}_by_region_2020.csv` so it sits alongside the full-window
#' summary rather than overwriting it
#'
#' @return chr; path to `{var}_by_region.csv` (or `{var}_by_region_2020.csv`)
#'
summarize_by_region <- function(averaged, data_config_tbl, crosswalk, out_dir,
                                avg_2020) {
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  wu_var <- data_config_tbl[["var"]]
  suffix <- if (isTRUE(avg_2020)) "_by_region_2020.csv" else "_by_region.csv"
  out_path <- file.path(out_dir, paste0(wu_var, suffix))

  averaged <- as_tibble(averaged)
  national <- sum(averaged[["mean_value"]], na.rm = TRUE)

  averaged |>
    left_join(crosswalk, by = c("HUC" = "HUC12")) |>
    summarise(
      total_mgd = sum(mean_value, na.rm = TRUE),
      mean_huc_mgd = mean(mean_value, na.rm = TRUE),
      median_huc_mgd = median(mean_value, na.rm = TRUE),
      max_huc_mgd = max(mean_value, na.rm = TRUE),
      n_huc12 = n(),
      n_huc12_with_use = sum(mean_value > 0, na.rm = TRUE),
      .by = c(Region, Region_nam, AggRegion, AggRegion_nam)
    ) |>
    mutate(
      pct_of_national = round(100 * total_mgd / national, 1),
      across(ends_with("_mgd"), \(x) round(x, 3)),
      var = wu_var,
      wu_cat = data_config_tbl[["wu_cat"]],
      year = if (isTRUE(avg_2020)) 2020L else data_config_tbl[["map_start_year"]],
      units = data_config_tbl[["units"]]
    ) |>
    relocate(var, wu_cat, year, units, Region, Region_nam,
             AggRegion, AggRegion_nam, total_mgd, pct_of_national) |>
    arrange(desc(total_mgd)) |>
    readr::write_csv(out_path)

  return(out_path)
}

#' National monthly water-use totals from a wide csv
#'
#' @param filepath chr; wide-format csv (year_month x HUC12)
#' @param years num; optional years to keep before averaging across years
#'
#' @return data.frame; `month` (1-12) and `national_mgd`
#'
national_monthly_totals <- function(filepath, years = NULL) {
  d <- as.data.frame(tidytable::fread(filepath, header = TRUE))
  if (!is.null(years)) {
    keep <- substr(d[["year_month"]], 1, 4) %in% as.character(years)
    d <- d[keep, , drop = FALSE]
  }
  hucs <- setdiff(names(d), "year_month")
  data.frame(month = as.integer(substr(d[["year_month"]], 6, 7)),
             national_mgd = rowSums(d[hucs], na.rm = TRUE)) |>
    summarise(national_mgd = mean(national_mgd), .by = month) |>
    arrange(month)
}

#' Build a plain-text water-use summary for one category
#'
#' @param cat chr; wu_cat to summarize
#' @param averaged tibble; per-HUC12 averages for all vars
#' @param crosswalk tibble; HUC12 -> region crosswalk
#' @param data_config_tbl tibble; full data config table
#' @param out_dir chr; output directory
#' @param avg_2020 lgl; if `TRUE`, `averaged` covers calendar year 2020 only -
#' written to `{cat}_summary_2020.txt` so it sits alongside the full-window
#' summary rather than overwriting it
#'
#' @return chr; path to the written txt
#'
build_wu_summary_text <- function(cat, averaged, crosswalk,
                                  data_config_tbl, out_dir,
                                  avg_2020) {

  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  averaged <- as_tibble(averaged)
  cfg <- filter(data_config_tbl, wu_cat == cat)

  # livestock reports OCONUS areas separately; keep the main stats lower-48 only
  is_oconus <- substr(averaged[["HUC"]], 1, 2) %in% c("19", "20", "21", "22")
  oconus <- averaged[is_oconus, ]
  if (cat == "livestock") averaged <- averaged[!is_oconus, ]

  # formatters. Shares below 0.1% keep one significant digit rather than
  # rounding to a bare "0%" 
  mgd <- \(x) format(round(x), big.mark = ",")
  pct <- \(x) paste0("about ", ifelse(x >= 0.1, round(x, 1), signif(x, 1)), "%")

  # national total per variable + a lookup by role var
  natl <- summarise(averaged, mgd = sum(mean_value, na.rm = TRUE), .by = var)
  natl_of <- \(v) if (length(v)) natl[["mgd"]][match(v, natl[["var"]])] else NA_real_

  # role variables, from the config subtitle attributes
  is_wd <- cfg[["wu_type"]] == "withdrawals"
  v_wd <- cfg[["var"]][is_wd & cfg[["display_subtitle_source"]] == "total" &
                  cfg[["display_subtitle_salinity"]] != "saline" &
                  cfg[["display_subtitle_location"]] == ""]
  v_cu <- cfg[["var"]][cfg[["wu_type"]] == "consumptive use" &
                  cfg[["display_subtitle_source"]] == "total"]
  v_sw <- cfg[["var"]][is_wd & cfg[["display_subtitle_source"]] == "surface water" &
                  cfg[["display_subtitle_salinity"]] != "saline"]
  v_gw <- cfg[["var"]][is_wd & cfg[["display_subtitle_source"]] == "groundwater"]
  v_in <- cfg[["var"]][cfg[["display_subtitle_location"]] == "indoor"]
  v_out <- cfg[["var"]][cfg[["display_subtitle_location"]] == "outdoor"]
  v_sal <- cfg[["var"]][cfg[["display_subtitle_salinity"]] == "saline"]

  total <- natl_of(v_wd)
  fresh <- if (cat == "thermoelectric") "freshwater " else ""

  # time frame + monthly series come from the withdrawal-total wide csv
  wd_cfg <- filter(cfg, var == v_wd)
  
  wd_path <- file.path(wd_cfg[["data_file_out_dir"]], wd_cfg[["data_file_out_name"]])
  
  yrs <- sort(unique(as.integer(substr(
    tidytable::fread(wd_path, select = "year_month",
                     header = TRUE)[["year_month"]], 1, 4))))
  yrs <- resolve_wu_years(yrs, avg_2020)

  # Calendar years throughout - PP 1894-D reports water years (Oct-Sep), so its
  # totals are not directly comparable to these
  period <- if (length(yrs) == 1) paste0("In calendar year ", yrs) else
    paste0("Averaged over calendar years ", min(yrs), "–", max(yrs))

  lines <- sprintf(
    "%s, about %s mgd of %swater was withdrawn for %s across the lower 48 United States.",
    period, mgd(total), fresh, cat)

  # consumptive use
  if (length(v_cu)) {
    cu <- natl_of(v_cu)
    lines <- c(lines, sprintf(
      "• About %s%% of the water withdrawn was consumptive use (%s mgd), meaning it did not return to local waterbodies or groundwater.",
      round(100 * cu / total, 1), mgd(cu)))
  }
  # surface / groundwater split
  if (length(v_sw) && length(v_gw)) {
    sw <- natl_of(v_sw); gw <- natl_of(v_gw)
    lines <- c(lines, sprintf(
      "• Withdrawals from surface water totaled %s mgd (%s) and from groundwater %s mgd (%s).",
      mgd(sw), pct(100 * sw / total), mgd(gw), pct(100 * gw / total)))
  }
  # top-two and bottom regions
  reg <- averaged |>
    filter(var == v_wd) |>
    left_join(crosswalk, by = c("HUC" = "HUC12")) |>
    filter(!is.na(Region_nam) & Region_nam != "NULL") |>
    summarise(mgd = sum(mean_value, na.rm = TRUE), .by = Region_nam) |>
    mutate(pct = 100 * mgd / total) |>
    arrange(desc(mgd))
  
  lo <- reg[nrow(reg), ]
  
  lines <- c(lines, sprintf(
    "• The %s hydrologic region withdrew the most at %s (%s mgd), followed by %s at %s (%s mgd). The %s region used the least, with about %s mgd (%s).",
    reg[["Region_nam"]][1], pct(reg[["pct"]][1]), mgd(reg[["mgd"]][1]),
    reg[["Region_nam"]][2], pct(reg[["pct"]][2]), mgd(reg[["mgd"]][2]),
    lo[["Region_nam"]], mgd(lo[["mgd"]]), pct(lo[["pct"]])))
  
  # top-two and bottom month (aquaculture is annual; summarized separately)
  m <- arrange(national_monthly_totals(wd_path, years = yrs),
               desc(national_mgd))
  lines <- c(lines, sprintf(
    "• %s withdrawals are highest in %s at %s mgd, followed by %s at %s mgd. %s has the lowest at %s mgd.",
    stringr::str_to_sentence(cat),
    month.name[m[["month"]][1]], mgd(m[["national_mgd"]][1]),
    month.name[m[["month"]][2]], mgd(m[["national_mgd"]][2]),
    month.name[m[["month"]][nrow(m)]], mgd(m[["national_mgd"]][nrow(m)])))
  
  # domestic indoor / outdoor
  if (length(v_in) && length(v_out)) {
    lines <- c(lines, sprintf(
      "• Indoor withdrawals totaled %s mgd and outdoor withdrawals totaled %s mgd.",
      mgd(natl_of(v_in)), mgd(natl_of(v_out))))
  }
  
  # thermoelectric saline
  if (length(v_sal)) {
    lines <- c(lines, sprintf(
      "• Thermoelectric power also withdrew about %s mgd of saline water.",
      mgd(natl_of(v_sal))))
  }

  # livestock + mining: OCONUS areas, listing only those with reported data
  # (one decimal)
  if (cat %in% c("livestock", "mining")) {
    area_of <- \(h) case_when(
      substr(h, 1, 2) == "19" ~ "Alaska",
      substr(h, 1, 2) == "20" ~ "Hawaii",
      substr(h, 1, 4) == "2101" ~ "Puerto Rico",
      substr(h, 1, 4) == "2102" ~ "the U.S. Virgin Islands",
      substr(h, 1, 4) == "2201" ~ "Guam",
      substr(h, 1, 4) == "2202" ~ "the Northern Mariana Islands",
      substr(h, 1, 4) == "2203" ~ "American Samoa",
      TRUE ~ NA_character_)
    oc <- oconus |>
      filter(var == v_wd) |>
      mutate(area = area_of(HUC)) |>
      filter(!is.na(area)) |>
      summarise(mgd = sum(mean_value, na.rm = TRUE),
                n_rep = sum(!is.na(mean_value)), .by = area) |>
      filter(n_rep > 0) |> # keep only areas with reported data
      arrange(desc(mgd))
    if (nrow(oc)) {
      lines <- c(lines,
        sprintf("%s withdrawals for OCONUS areas (%s), where reported:",
                stringr::str_to_sentence(cat),
                if (length(yrs) == 1) yrs else paste0(min(yrs), "–", max(yrs))),
        sprintf("• %s: about %s mgd", oc[["area"]],
                format(round(oc[["mgd"]], 1), big.mark = ",")))
    }
  }

  suffix <- if (isTRUE(avg_2020)) "_summary_2020.txt" else "_summary.txt"
  out_path <- file.path(out_dir, paste0(gsub(" ", "_", cat), suffix))
  writeLines(lines, out_path)
  return(out_path)
}

#' Summarize aquaculture withdrawals by state
#'
#' @param in_csv chr; path to the state-level aquaculture csv
#' @param config tibble; the aquaculture config row (var, value_col, etc.)
#' @param out_dir chr; output directory path
#'
#' @return chr; path to `{var}_by_state.csv`
#'
summarize_aquaculture_by_state <- function(in_csv, config, out_dir) {
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  var <- config[["var"]]
  out_path <- file.path(out_dir, paste0(var, "_by_state.csv"))

  # base [[ extract keeps this robust to tidytable masking; "D" -> NA
  raw <- readr::read_csv(in_csv, show_col_types = FALSE)
  d <- data.frame(state = raw[["STATE"]],
                  mgd = suppressWarnings(as.numeric(raw[[config[["value_col"]]]])))
  national <- sum(d[["mgd"]], na.rm = TRUE)

  d |>
    dplyr::arrange(dplyr::desc(mgd)) |>
    dplyr::mutate(
      rank = ifelse(is.na(mgd), NA_integer_, dplyr::row_number()),
      pct_of_national = round(100 * mgd / national, 1),
      var = var,
      wu_cat = config[["wu_cat"]],
      year = config[["map_start_year"]],
      units = config[["units"]]
    ) |>
    dplyr::relocate(var, wu_cat, year, units, rank, state, mgd, pct_of_national) |>
    readr::write_csv(out_path)

  return(out_path)
}

#' Build a plain-text aquaculture water-use summary
#'
#' @param in_csv chr; path to the state-level aquaculture csv
#' @param config tibble; the aquaculture config row
#' @param out_dir chr; output directory
#'
#' @return chr; path to `aquaculture_summary.txt`
#'
build_aquaculture_summary_text <- function(in_csv, config, out_dir) {
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  num <- \(x) suppressWarnings(as.numeric(x))  # "D" -> NA
  raw <- readr::read_csv(in_csv, show_col_types = FALSE)
  # source columns: fresh groundwater, fresh surface water, fresh total
  d <- data.frame(state = raw[["STATE"]], gw = num(raw[["AQ-WGWFr"]]),
                  sw = num(raw[["AQ-WSWFr"]]), total = num(raw[["AQ-WFrTo"]]))

  year <- config[["map_start_year"]]
  natl <- sum(d[["total"]], na.rm = TRUE)
  mgd <- \(x) format(round(x), big.mark = ",")
  pct <- \(x) paste0("about ", ifelse(x >= 0.1, round(x, 1), signif(x, 1)), "%")
  nm <- \(a) state.name[match(a, state.abb)]  
  ranked <- d[order(-d[["total"]]), ]
  reported <- ranked[!is.na(ranked[["total"]]), ]
  least <- reported[nrow(reported), ]

  lines <- sprintf(
    "In %s, about %s mgd of fresh water was withdrawn for aquaculture across the United States.",
    year, mgd(natl))
  lines <- c(lines, sprintf(
    "• Withdrawals from surface water totaled %s mgd (%s) and from groundwater %s mgd (%s).",
    mgd(sum(d[["sw"]], na.rm = TRUE)), pct(100 * sum(d[["sw"]], na.rm = TRUE) / natl),
    mgd(sum(d[["gw"]], na.rm = TRUE)), pct(100 * sum(d[["gw"]], na.rm = TRUE) / natl)))
  lines <- c(lines, sprintf(
    "• %s withdrew the most at %s mgd (%s), followed by %s at %s mgd (%s); %s withdrew the least at %s mgd (%s).",
    nm(reported[["state"]][1]), mgd(reported[["total"]][1]), pct(100 * reported[["total"]][1] / natl),
    nm(reported[["state"]][2]), mgd(reported[["total"]][2]), pct(100 * reported[["total"]][2] / natl),
    nm(least[["state"]]), mgd(least[["total"]]), pct(100 * least[["total"]] / natl)))

  wh <- d[["state"]][is.na(d[["total"]])]
  if (length(wh)) lines <- c(lines, sprintf(
    "• Values for %s %s (%s) were not available.",
    length(wh), ifelse(length(wh) == 1, "state", "states"),
    paste(nm(wh), collapse = ", ")))

  out_path <- file.path(out_dir, "aquaculture_summary.txt")
  writeLines(lines, out_path)
  return(out_path)
}

