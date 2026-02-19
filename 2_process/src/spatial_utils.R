#' Clip shapefile to bounding polygon shapefile
#'
#' @param shp_to_clip shapefile to clip
#' @param bounding_poly_sf bounding polygon sf object
#' @param proj projection to use for both datsets
#'
#' @return filepath; clipped shapefile
#' 
clip_to_bounding_poly <- function(shp_to_clip, bounding_poly_sf, proj, out_file) {

  sf::read_sf(shp_to_clip) |>
    sf::st_transform(proj) |>
    sf::st_intersection(sf::st_transform(bounding_poly_sf, proj)) |>
    sf::st_write(out_file, append = FALSE)
  
  return(out_file)
}
