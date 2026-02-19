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

