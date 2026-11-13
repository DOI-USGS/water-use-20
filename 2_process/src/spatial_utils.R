#' Clip shapefile to bounding polygon shapefile
#'
#' @param shp_to_clip shapefile to clip
#' @param bounding_poly_sf bounding polygon sf object
#' @param proj projection to use for both datsets
#'
#' @return filepath; clipped shapefile
#' 
clip_to_bounding_poly <- function(shp_to_clip, bounding_poly_sf, proj, out_file) {

  read_sf(shp_to_clip) |>
    st_transform(proj) |>
    st_intersection(sf::st_transform(bounding_poly_sf, proj)) |>
    st_write(out_file, append = FALSE)

  return(out_file)
}

#' Lift shifted OCONUS (AK + HI) insets closer to CONUS
#'
#' shift_geometry() drops the AK/HI insets a fixed distance below CONUS. This
#' raises the flagged features by `frac` of the CONUS height to tighten that
#' gap. Apply with the same `frac` to every OCONUS layer (data, backdrop,
#' borders) so they stay aligned.
#'
#' @param sf_obj sf in the shifted CRS
#' @param oconus logical; TRUE for the AK/HI rows to raise
#' @param frac numeric; lift as a fraction of the CONUS vertical extent
#'
#' @return sf with the AK/HI features raised toward CONUS
#'
lift_oconus_insets <- function(sf_obj, oconus, frac = 0.04) {
  crs <- st_crs(sf_obj)
  # CONUS height sets the lift distance
  conus_bb <- st_bbox(sf_obj[!oconus, ])
  dy <- frac * (conus_bb[["ymax"]] - conus_bb[["ymin"]])
  g <- st_set_crs(st_geometry(sf_obj), NA)
  g[oconus] <- g[oconus] + c(0, dy)
  st_geometry(sf_obj) <- st_set_crs(g, crs)
  sf_obj
}

#' Build the OCONUS (CONUS + AK + HI) averaged water-use map layer
#'
#' Joins averaged values to simplified HUC12 polygons, shifts AK/HI below CONUS,
#' lifts the insets toward CONUS, and clips to the land
#'
#' @param huc12_shp chr; path to the simplified HUC12 shapefile (incl. OCONUS)
#' @param averaged_wide df; per-HUC12 averages, wide (HUC + one column per var)
#' @param land_sf sf/sfc; shifted land outline to clip the HUC12s to
#' @param oconus_lift_frac num; lift AK + HI toward CONUS (fraction of CONUS height)
#' @param alaska_lift_frac num; extra upward lift for Alaska only
#'
#' @return sf OCONUS map layer (MULTIPOLYGON)
#'
build_oconus_wu_sf <- function(huc12_shp, averaged_wide, land_sf,
                               oconus_lift_frac, alaska_lift_frac) {
  # HUC2 prefixes: 19 = Alaska, 20 = Hawaii, 21/22 = PR + Pacific (dropped).
  oconus_sf <- sf::read_sf(huc12_shp) |>
    dplyr::filter(!substr(HUC, 1, 2) %in% c("21", "22")) |>
    dplyr::left_join(averaged_wide) |>
    tigris::shift_geometry(preserve_area = FALSE) |>
    sf::st_cast("MULTIPOLYGON")

  # lift AK + HI toward CONUS, then nudge just Alaska up a bit more
  is_inset <- substr(oconus_sf[["HUC"]], 1, 2) %in% c("19", "20")
  is_alaska <- substr(oconus_sf[["HUC"]], 1, 2) == "19"
  oconus_sf <- lift_oconus_insets(oconus_sf, is_inset, frac = oconus_lift_frac)
  oconus_sf <- lift_oconus_insets(oconus_sf, is_alaska, frac = alaska_lift_frac)

  # clip to the land outline so coastal HUC12s don't hang off the coast
  oconus_sf <- sf::st_intersection(oconus_sf, land_sf)
  sf::st_collection_extract(oconus_sf, "POLYGON") |>
    sf::st_cast("MULTIPOLYGON")
}

#' Build the aquaculture (state-level) averaged water-use map layer
#'
#' @param in_csv chr; path to the state-level aquaculture csv
#' @param states_sf sf; shifted 50-state layer (p2_oconus_states_sf)
#' @param value_col chr; source column to map (e.g. "AQ-WFrTo")
#' @param var chr; name to give the mapped column (matches the viz config var)
#'
#' @return sf state map layer
#'
build_aquaculture_state_sf <- function(in_csv, states_sf, value_col, var) {
  # "D" = withheld/suppressed in the source
  vals <- readr::read_csv(in_csv, show_col_types = FALSE) |>
    dplyr::transmute(STUSPS = STATE, !!var := as.numeric(.data[[value_col]]))
  # dplyr:: join keeps the sf class under tidytable masking
  states_sf |>
    dplyr::left_join(vals, by = "STUSPS") |>
    sf::st_cast("MULTIPOLYGON")
}
