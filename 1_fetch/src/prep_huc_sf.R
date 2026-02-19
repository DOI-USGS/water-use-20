#' Get HUC data as shapefile
#'
#' Downloads zipped geodatabase and exports HUC data as shapefile
#'
#' @param sb_id character; ScienceBase (SB) item id
#' @param sb_zip_filename character; name of zipped file on SB to download
#' @param huc_level character; level of HUC for which to export spatial data
#' @param oconus lgl; should OCONUS HUCs be included?
#' @param exclude_non_plot_hucs lgl; If `TRUE`, HUCs identified as those that
#' shouldn't be plotted are excluded from output. If `FALSE` (default), no
#' additional HUCs are excluded from the output. Currently only an option if 
#' `huc_level` is 12
#' @param out_dir character; directory to which output should be saved
#' @param out_file filename for final shapefile to be saved in `out_dir`
#'
#' @return character; file path of shapefile with HUC12s
get_huc_shapefile <- function(sb_id, sb_zip_filename, huc_level, 
                               oconus = FALSE, exclude_non_plot_hucs = FALSE,
                               tmp_dir, out_dir, out_file) {
  
  out_shp <- file.path(out_dir, out_file)
  if (!file.exists(out_shp)) {
    mainstem_zip <- file.path(out_dir, sb_zip_filename)
    
    sb_initialize_and_download(
      sb_id = sb_id, 
      names = sb_zip_filename,
      destinations = mainstem_zip
    )
    
    # Fix geometry and save as geopackage
    huc_layer = stringr::str_glue("WBDHU{huc_level}")
    mainstem_HUC_gpkg <- fix_mainstems_geom(
      in_zip = mainstem_zip,
      tmp_dir = tmp_dir,
      layer = huc_layer,
      out_file = file.path(out_dir, stringr::str_glue("mainstems_huc{huc_level}.gpkg"))
    )
    
    # Prepare hucs
    huc_sf <- prepare_hucs(
      huc_path = mainstem_HUC_gpkg,
      layer = huc_layer,
      crs_out = NULL,
      oconus = oconus,
      huc_wt_csv = NULL,
      exclude_non_plot_hucs = exclude_non_plot_hucs
    )
    
    # Write shapefile
    huc_sf |>
      dplyr::select(HUC, STATES) |>
      sf::st_write(out_shp, append = FALSE)
    
    # delete geopackage, since large
    unlink(mainstem_HUC_gpkg)
  }
  
  return(out_shp)
}

#' Get HUC12 data as shapefile
#'
#' Downloads zipped geodatabase and calls fxn to munge HUC data
#'
#' @param sb_id character; ScienceBase (SB) item id
#' @param sb_zip_filename character; name of zipped file on SB to download
#' @param oconus lgl; should OCONUS HUCs be included?
#' @param tmp_dir character; directory to which to unzip the zipfile before
#' extracting specified content
#' @param out_dir character; directory to which output should be saved
#' @param out_file filename for final shapefile to be saved in `out_dir`
#'
#' @return character; file path of shapefile with HUC12s
get_huc12_shapefile <- function(sb_id, sb_zip_filename, oconus = FALSE,
                                tmp_dir, out_dir, out_file) {
  
  out_shp <- file.path(out_dir, out_file)
  if (!file.exists(out_shp)) {
    mainstem_zip <- file.path(out_dir, sb_zip_filename)
    
    sb_initialize_and_download(
      sb_id = sb_id, 
      names = sb_zip_filename,
      destinations = mainstem_zip
    )
    
    # Fix geometry and save as geopackage
    mainstem_HUC12_gpkg <- fix_mainstems_geom(
      in_zip = mainstem_zip,
      tmp_dir = tmp_dir,
      layer = "WBDHU12",
      out_file = file.path(out_dir, "mainstems_huc12.gpkg")
    )
    
    # delete geodatabase, since huge
    # unlink(mainstem_zip)
    
    # Prepare hucs
    huc_sf <- prepare_hucs(
      huc_path = mainstem_HUC12_gpkg,
      layer = "WBDHU12",
      crs_out = NULL,
      oconus = oconus,
      huc_wt_csv = NULL,
      exclude_non_plot_hucs = TRUE
    )
    
    # Write shapefile
    huc_sf |>
      dplyr::select(HUC, STATES) |>
      sf::st_write(out_shp, append = FALSE)
    
    # delete geopackage, since large
    unlink(mainstem_HUC12_gpkg)
  }
  
  return(out_shp)
}

#' https://code.usgs.gov/wma/national-iwaas/NWAA/nwaa-1a-releases/iwaas-water-supply/-/blob/main/03_process/src/prep_huc_sf.R?ref_type=heads
#' Unzip and fix geometry type issue in Mainstems data
#'
#' @param in_zip character; path to zipped GDB of Mainstems HUC data
#' @param tmp_dir character; path to temporary directory to use for unzipping
#' @param layer character; name of GDB layer to extract. Examples include
#'   "WBDHU12" for HUC12s and "WBDHU8" for HUC8s
#' @param out_file 
#'
#' @return
#' @export
#'
#' @examples
fix_mainstems_geom <- function(in_zip, tmp_dir, layer, out_file) {
  # Unzip geodatabase
  gdb_file <- unzip_files(
    zip_files = in_zip,
    path_out = tmp_dir,
    file_out_pattern = ".."
  )
  
  # Change all geometry type to MULTIPOLYGON
  # https://gis.stackexchange.com/questions/389814/r-st-centroid-geos-error-unknown-wkb-type-12
  # https://github.com/r-spatial/sf/issues/748
  # https://gdal.org/programs/ogr2ogr.html
  sf::gdal_utils(
    util = "vectortranslate",
    source = gdb_file,
    destination = out_file,
    options = c(layer, "-nlt", "MULTIPOLYGON", "-overwrite")
  )
  
  return(out_file)
}

#' https://code.usgs.gov/wma/national-iwaas/NWAA/nwaa-1a-releases/iwaas-water-supply/-/blob/main/03_process/src/prep_huc_sf.R?ref_type=heads
################################################################################
#                           Prepare Mainstems HUC data                         #
################################################################################
#' Prepare Mainstems HUC data
#'
#' Does initial munge for HUC data: subset to CONUS, remove unnecessary columns,
#'   merge polygons with duplicate HUC IDs.
#'
#' @param huc_path character; path to GPKG of Mainstems HUC data
#' @param layer character; name of layer in `huc_path` to read in. Passed to
#'   `sf::st_read()`.`
#' @param crs_out 'crs' object or input string for sf::st_crs; crs of output.
#'   If `NULL` (default), the output sf object retains the same CRS as the
#'     input.
#' @param oconus lgl; should OCONUS HUCs be included?
#' @param huc_wt_csv chr; (opt) csv containing proportions of HUC12-HRU overlap;
#'   columns should include `HUC12` and `wght`. Only valid if `huc_path` is
#'   "WBDHU12"
#' @param huc_wt_trshld num [0,1]; the threshold of HUC12-HRU overlap fraction;
#'   HUCs with a value less than the threshold will be excluded from analysis. 
#'   Only valid if `huc_path` is "WBDHU12"
#' @param exclude_non_plot_hucs lgl; If `TRUE`, HUCs identified as those that
#'   shouldn't be plotted are excluded from output. If `FALSE` (default), no
#'   additional HUCs are excluded from the output. Currently only an option if 
#'   `huc_path` is "WBDHU12"
#'
#' @return sf; HUC polygons
#'
prepare_hucs <- function(huc_path, layer, crs_out = NULL, oconus = FALSE,
                         huc_wt_csv = NULL, huc_wt_trshld = 0.8,
                         exclude_non_plot_hucs = FALSE) {

  # Initial munge
  huc_sf <- sf::st_read(huc_path, layer = layer) |>
    dplyr::select(
      -TNMID, -METASOURCEID, -SOURCEDATADESC, -SOURCEORIGINATOR,
      -SOURCEFEATUREID, -LOADDATE, -GLOBALID
    ) |>
    dplyr::rename_with(.cols = starts_with("huc"), function(.) {
      "HUC"
    })
  
  # Remove OCONUS HUCs
  if (!oconus) {
    huc_sf <- dplyr::filter(
      huc_sf,
      !startsWith(HUC, "19"), # drop alaska
      !startsWith(HUC, "20"), # drop hawaii
      !startsWith(HUC, "21"), # drop puerto rico
      !startsWith(HUC, "22") # drop pacific islands
    )
  }
  
  # Remove great lakes and shorelines
  if (exclude_non_plot_hucs && layer == "WBDHU12") {
    huc_exclusions <- c(
      # Great lakes
      "041800000200", "041900000200", "042400000200", "042600000200",
      "041502000200", "04180000", "04190000", "04240000", "04260000",
      "04150200",
      
      # Great Salt Lake
      "160203100200", "16020310",
      
      # Great Lakes shorelines
      "041505000000", "042701010000", "041502000100", "041506000000",
      "042600000101", "041800000101", "041800000102", "090300091423",
      "041503090407", "042400000102", "042400000101", "042600000102"
    )
    
    huc_sf <- dplyr::filter(
      huc_sf,
      !STATES %in% c("MX", "CN"),
      !HUC %in% huc_exclusions
    )
  } else if (exclude_non_plot_hucs) {
    stop(message("Removing non-plot hucs is only currently supported for the huc12 level"))
  }
  
  ###############################
  # Remove HUCs below threshold #
  ###############################
  if (!is.null(huc_wt_csv) && layer == "WBDHU12") {
    hucs_blw_thrsh <- purrr::map(
      huc_wt_csv,
      \(x) {
        readr::read_csv(
          x,
          col_select = tidyselect::all_of(c("huc_id", "weight")),
          col_types = "cn"
        )
      }
    ) |>
      purrr::list_rbind()
    
    message(sprintf(
      "Removing %s HUCs, which fall below the frational coverage threshold of %s",
      length(hucs_blw_thrsh),
      huc_wt_trshld
    ))
    
    huc_sf <- dplyr::filter(huc_sf, !HUC %in% hucs_blw_thrsh)
  } else if (!is.null(huc_wt_csv)) {
    stop(message("Removing hucs below a threshold is only currently supported for the huc12 level"))
  }
  
  ######################################
  # Merge polygons with duplicate HUCS #
  ######################################
  # Identify duplicate HUCs
  dup_hucs <- huc_sf |>
    dplyr::filter(duplicated(HUC)) |>
    dplyr::pull(HUC)
  
  if (length(dup_hucs) == 0) {
    huc_out <- huc_sf
  } else {
    dup_data <- huc_sf |>
      dplyr::filter(HUC %in% dup_hucs) |>
      dplyr::group_by(HUC)
    
    # Error if data from duplicate HUCS differs
    duplicate_huc_count <- dup_data |>
      sf::st_drop_geometry() |>
      dplyr::summarise(dplyr::across(
        dplyr::where(~ !is.numeric(.x)),
        ~ dplyr::n_distinct(.x)
      )) |>
      dplyr::select(dplyr::where(is.numeric)) |>
      as.matrix() |>
      min()
    
    if (duplicate_huc_count > 1) {
      stop("Rows with duplicate HUCs contain data that differs")
    }
    
    # Merge duplicate HUC geometries
    merged_geom <- dup_data |>
      dplyr::summarize() |>
      sf::st_geometry()
    
    # Aggregate WBD data and set the geometry
    # Numeric data is summed; the first observation is used for non-numeric data
    merged_data <- dup_data |>
      sf::st_drop_geometry() |>
      dplyr::summarise(
        dplyr::across(dplyr::where(is.numeric), ~ sum(.x, na.rm = TRUE)),
        dplyr::across(dplyr::where(~ !is.numeric(.x)), ~ dplyr::first(.x))
      ) |>
      dplyr::select(tidyselect::all_of(
        colnames(sf::st_drop_geometry(huc_sf))
      )) |>
      sf::st_set_geometry(merged_geom) |>
      dplyr::rename(SHAPE = geometry)
    
    # Add merged duplicates back into full dataset
    huc_out <- huc_sf |>
      dplyr::filter(!HUC %in% dup_hucs) |>
      dplyr::bind_rows(merged_data) |>
      dplyr::arrange(HUC)
  }
  
  # Ensure consistent geometry
  huc_out <- sf::st_cast(huc_out, "MULTIPOLYGON")
  
  # Transform data
  if (is.null(crs_out)) {
    crs_out <- sf::st_crs(huc_out)
  }
  
  if (sf::st_crs(huc_out) != sf::st_crs(crs_out)) {
    message("Reprojecting `huc_path` to `crs_out`")
    
    huc_out <- terra::vect(huc_out) |>
      terra::project(y = crs_out) |>
      sf::st_as_sf()
  }
  
  return(huc_out)
}