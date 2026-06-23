#' Download a wide-format water-use file from the NWAA Data Companion
#'
#' Retrieves a CONUS HUC12 wide-format CSV (one month per row, one column per
#' HUC12) from the National Water Availability Assessment Data Companion file
#' directory (https://water.usgs.gov/nwaa-data/). Files are served directly from
#' the `data-file-directory?path=...` endpoint and are already in the
#' `year_month` x HUC12 layout expected by the downstream processing targets.
#'
#' @param model chr; data companion model id (e.g. "wu-irrigation-wd")
#' @param var chr; variable id, which is also the file-directory subfolder
#' @param file_name chr; name of the CSV to download
#' @param out_dir chr; directory in which to save the downloaded file
#' @param timeout num; request timeout in seconds (CONUS files are large)
#'
#' @return chr; path to the downloaded CSV
#'
download_data_companion_file <- function(model, var, file_name, out_dir,
                                         timeout = 1800) {
  if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
  out_path <- file.path(out_dir, file_name)

  if (!file.exists(out_path)) {
    file_url <- paste0(
      "https://water.usgs.gov/nwaa-data/data-file-directory?path=",
      sprintf("data/water-use/%s/%s/%s", model, var, file_name)
    )
    cli::cli_inform("Downloading {.file {file_name}} from {.url {file_url}}")
    httr2::request(file_url) |>
      httr2::req_timeout(seconds = timeout) |>
      httr2::req_perform(path = out_path)
  }

  return(out_path)
}
