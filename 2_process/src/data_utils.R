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

#' Average water use data over selected years
#'
#' @param filepath file path for raw wide-format water use data
#' @param years vector of years to which to subset the data before aggregation
#' @param var abbreviated name of the water use variable - added as a column to 
#' the data
#'
#' @return water use data averaged over `years` for each HUC12
#' 
average_wu_data <- function(filepath, years, var) {
  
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
#'
#' @return tibble with one row: `start_ym` and `end_ym` ("YYYY-MM")
#'
wu_date_range <- function(filepath, years) {
  ym <- tidytable::fread(filepath, header = TRUE, select = "year_month")[["year_month"]]
  ym <- ym[substr(ym, 1, 4) %in% years]
  tibble::tibble(start_ym = min(ym), end_ym = max(ym))
}

#' Munge a ScienceBase monthly water use csv to wide format
#'
#' Reshapes a ScienceBase monthly csv (a HUC12 id column plus Jan..Dec monthly
#' columns) into the wide `year_month` x HUC12 layout the processing targets
#' expect. Handles the industrial and livestock HUC12b files (the HUC id column
#' is matched case-insensitively).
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

  readr::read_csv(in_csv, show_col_types = FALSE) |>
    dplyr::rename_with(\(nm) "huc12", .cols = dplyr::matches("^huc12$")) |>
    dplyr::mutate(huc12 = stringr::str_pad(as.character(huc12), 12,
                                           side = "left", pad = "0")) |>
    dplyr::select(huc12, dplyr::all_of(month.abb)) |>
    # a few HUC12s are duplicated in the source; keep one row per HUC12
    dplyr::distinct(huc12, .keep_all = TRUE) |>
    tidyr::pivot_longer(cols = -huc12, names_to = "month", values_to = "wd") |>
    dplyr::mutate(year_month = stringr::str_glue(
      "{year}-{stringr::str_pad(match(month, month.abb), 2, 'left', '0')}")) |>
    tidyr::pivot_wider(id_cols = year_month, names_from = huc12,
                       values_from = wd) |>
    readr::write_csv(file = out_filepath)

  return(out_filepath)
}

