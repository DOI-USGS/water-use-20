#' Fetch tidy long water-use data for one model from the NWDC web services
#'
#' Wraps `dataRetrieval::read_wateruse()` to pull monthly water-use data for all
#' variables of a single model from the National Water Availability Assessment
#' Data Companion (NWDC, https://water.usgs.gov/nwaa-data/). The service accepts
#' one location per call, so CONUS coverage is assembled by querying each CONUS
#' HUC2 region and binding the results; each region call is retried to ride out
#' transient API timeouts.
#'
#' @param model chr; NWDC model id (e.g. "wu-irrigation-wd")
#' @param vars chr; variable id(s) for `model`; value columns are `{var}_mgd`
#' @param startdate chr; "YYYY-MM" start of the monthly record to fetch
#' @param enddate chr; "YYYY-MM" end of the monthly record to fetch
#' @param time_col chr; name of the monthly time column returned by the service
#' @param conus_huc2 chr; HUC2 regions to query (e.g. CONUS regions 01-18)
#'
#' @return tibble; long data with columns huc12_id, year_month, variable, value
#'
fetch_wateruse_long <- function(model, vars, startdate, enddate,
                                time_col, conus_huc2) {

  fetch_region <- insistently(
    \(huc2) dataRetrieval::read_wateruse(
      model = model,
      variable = vars,
      location = paste0("huc2:", huc2),
      timeres = "monthly",
      startdate = startdate,
      enddate = enddate,
      attach_request = FALSE
    ),
    rate = rate_backoff(max_times = 3),
    quiet = FALSE
  )

  map(conus_huc2, fetch_region) |>
    list_rbind() |>
    pivot_longer(cols = all_of(paste0(vars, "_mgd")),
                 names_to = "variable", values_to = "value",
                 names_pattern = "(.*)_mgd") |>
    transmute(huc12_id, year_month = .data[[time_col]], variable, value)
}

#' Write one variable's water-use data to a wide csv
#'
#' Reshapes the long data for a single variable into the wide
#' (`year_month` x HUC12) layout the processing targets expect. HUC12s that
#' straddle a region edge can be returned by two HUC2 queries, so duplicates are
#' dropped before reshaping.
#'
#' @param long tibble; long data for one variable (huc12_id, year_month, value)
#' @param out_dir chr; directory in which to save the output file
#' @param out_file chr; output csv filename
#'
#' @return chr; path to the wide-format csv
#'
write_wateruse_wide <- function(long, out_dir, out_file) {
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  out_path <- file.path(out_dir, out_file)

  long |>
    distinct(huc12_id, year_month, .keep_all = TRUE) |>
    pivot_wider(id_cols = year_month,
                names_from = huc12_id, values_from = value) |>
    readr::write_csv(out_path)

  return(out_path)
}
