#' Munge domestic water use data
#'
#' @param in_csv chr; filepath to input csv of raw domestic water use data
#' @param var chr; short string representing the abbreviated water use category
#' @param data_config_tbl tibble; configuration table with key data parameters for
#' `var`
#' @param out_dir  chr; output directory path
#' @param out_file chr; output filename for csv
#'
#' @return chr; path to munged csv file
#' 
munge_dom_wu_data <- function(in_csv, var, data_config_tbl, out_dir, out_file) {
  
  # pull data year
  dom_year <- unique(c(data_config_tbl[["map_start_year"]],
                       data_config_tbl[["map_end_year"]]))
  if (length(dom_year) > 1) stop(message("Only one year of {var} data expected"))
  
  # create output directory, if doesn't exist
  if (!dir.exists(out_dir)) dir.create(out_dir)
  
  out_filepath <- file.path(out_dir, out_file)
  
  dom_wide <- readr::read_csv(
    file = in_csv,
    col_types = cols(huc12 = "c")
  ) |>
    dplyr::mutate(huc12 = stringr::str_pad(huc12, 12, side = "left", pad = "0")) |>
    dplyr::select(-mgpd_year) |>
    tidyr::pivot_longer(cols = -huc12,
                        names_to = c(NA, "month"),
                        names_sep = "_",
                        values_to = "withdrawals") |>
    dplyr::mutate(
      year_month = stringr::str_glue(
        "{dom_year}-{stringr::str_pad(month, 2, 'left', '0')}"
      ),
      .keep = "unused"
    ) |>
    tidyr::pivot_wider(names_from = "huc12",
                       values_from = "withdrawals") |>
    readr::write_csv(file = out_filepath)
  
  return(out_filepath)
}

#' Aggregate domestic water use data
#' 
#' Combine indoor and outdoor domestic water use data to get total domestic
#' water use
#'
#' @param in_csvs vector; vector of input csvs of indoor and outdoor domestic 
#' water use data
#' @param out_dir  chr; output directory path
#' @param out_file chr; output filename for csv
#'
#' @return chr; path to final csv file
#' 
aggregate_dom_wu_data <- function(in_csvs, out_dir, out_file) {
  
  out_filepath <- file.path(out_dir, out_file)
  
  purrr::map(in_csvs, readr::read_csv) |>
    list_rbind() |>
    group_by(year_month) |>
    summarise(across(where(is.numeric), ~ sum(.x, na.rm = TRUE))) |>
    readr::write_csv(file = out_filepath)
  
  return(out_filepath)
}