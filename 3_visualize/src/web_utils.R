#' Padded bounding box of the OCONUS land, shared by every web map layer
#'
#' @param land_sf sf; OCONUS land outline (`p2_oconus_sf`)
#' @param pad_frac num; padding on each side, as a fraction of the extent width
#'
#' @return named num; xmin, ymin, xmax, ymax in the land CRS
#'
web_map_frame <- function(land_sf, pad_frac) {
  bb <- sf::st_bbox(land_sf)
  pad <- pad_frac * (bb[["xmax"]] - bb[["xmin"]])
  c(xmin = bb[["xmin"]] - pad, ymin = bb[["ymin"]] - pad,
    xmax = bb[["xmax"]] + pad, ymax = bb[["ymax"]] + pad)
}

#' Land + borders for the web layers, all in the OCONUS frame
#'
#' `conus` drops AK/HI so CONUS-only categories don't show empty insets.
#'
#' @param states_sf sf; shifted OCONUS states (`p2_oconus_states_sf`)
#'
#' @return named list; `conus` / `oconus`, each a list of land + borders sf
#'
web_land_layers <- function(states_sf) {
  conus_states <- dplyr::filter(states_sf, !STUSPS %in% c("AK", "HI"))
  borders <- rmapshaper::ms_innerlines(conus_states)
  list(
    conus = list(land = sf::st_union(conus_states), borders = borders),
    oconus = list(land = sf::st_union(states_sf), borders = borders)
  )
}

#' Save one map-only web layer (no legend, no borders, transparent background)
#'
#' Every layer shares the OCONUS frame so the site can stack them. CONUS-only
#' data are shifted into the OCONUS CRS (same Albers parameters, different
#' origin) and drawn without AK/HI.
#'
#' @inheritParams social_map
#' @param land_layers named list; from `web_land_layers()`
#' @param frame named num; from `web_map_frame()`
#' @param config tibble; `p0_web_map_config`
#'
#' Layers in `config$lines_below` are saved as two images: `_base` (land +
#' shadow) and the data only (HUC12s with values, transparent elsewhere).
#' Each is rendered to a temporary png, then written as webp.
#'
#' @return chr; output webp path(s)
#'
build_web_map_layer <- function(layout, data_layers, land_layers, viz_tbl, frame, config) {
  oconus_crs <- sf::st_crs(land_layers[["oconus"]][["land"]])
  data_layers <- purrr::map(data_layers, \(x) {
    if (inherits(x, "sf")) sf::st_transform(x, oconus_crs) else x
  })
  split <- layout[["id"]] %in% unlist(config[["lines_below"]])
  # data-only layer: drop empty HUC12s so they don't paint over the lines
  if (split) {
    key <- layout[["map_layer"]]
    data_layers[[key]] <- dplyr::filter(data_layers[[key]], !is.na(.data[[layout[["map_var"]]]]))
  }
  # borders are drawn as vectors on the site
  viz_tbl[["state_border_color"]] <- NA

  map <- social_map(layout, data_layers, land_layers, viz_tbl = viz_tbl, border_scale = 1) +
    coord_sf(xlim = frame[c("xmin", "xmax")], ylim = frame[c("ymin", "ymax")],
             expand = FALSE, datum = NA) +
    theme(legend.position = "none", plot.margin = margin(0, 0, 0, 0),
          plot.background = element_rect(fill = NA, color = NA),
          panel.background = element_rect(fill = NA, color = NA))

  aspect <- (frame[["ymax"]] - frame[["ymin"]]) / (frame[["xmax"]] - frame[["xmin"]])
  dir.create(config[["out_dir"]], showWarnings = FALSE, recursive = TRUE)
  save <- \(plot, suffix) {
    out_file <- file.path(config[["out_dir"]], sprintf("wu_map_%s%s.webp", layout[["id"]], suffix))
    # render to png, then convert to webp (much smaller for the site)
    tmp_png <- tempfile(fileext = ".png")
    on.exit(unlink(tmp_png), add = TRUE)
    ggsave(tmp_png, plot, width = config[["plot_width"]],
           height = config[["plot_width"]] * aspect, dpi = config[["plot_dpi"]],
           bg = "transparent")
    webp::write_webp(png::readPNG(tmp_png), out_file, quality = config[["webp_quality"]])
    out_file
  }

  if (!split) return(save(map, ""))
  # generate_map() layers: 1 = shadowed land, 2 = data fill, 3 = borders
  base <- map
  base[["layers"]] <- map[["layers"]][1]
  data <- map
  data[["layers"]] <- map[["layers"]][2]
  c(save(base, "_base"), save(data, ""))
}

#' Write land outlines + inner state borders as projected GeoJSON
#'
#' Coordinates stay in the map CRS (meters) so the site can place them with
#' the frame bbox, matching the png layers exactly. Each feature is tagged
#' `region` = conus / akhi so the site can hide AK/HI for CONUS-only layers.
#'
#' @param land_layers named list; from `web_land_layers()`
#' @param states_sf sf; shifted OCONUS states
#' @param out_file chr; output GeoJSON path
#'
#' @return chr; `out_file`
#'
write_web_map_lines <- function(land_layers, states_sf, out_file) {
  as_lines <- \(x) sf::st_geometry(sf::st_cast(sf::st_sf(geometry = x), "MULTILINESTRING"))
  akhi_land <- sf::st_union(dplyr::filter(states_sf, STUSPS %in% c("AK", "HI")))
  lines <- sf::st_sf(
    type = c("outline", "border", "outline"),
    region = c("conus", "conus", "akhi"),
    geometry = c(as_lines(land_layers[["conus"]][["land"]]),
                 sf::st_union(sf::st_geometry(land_layers[["conus"]][["borders"]])),
                 as_lines(akhi_land))
  )
  dir.create(dirname(out_file), showWarnings = FALSE, recursive = TRUE)
  if (file.exists(out_file)) file.remove(out_file)
  sf::st_write(lines, out_file, driver = "GeoJSON", quiet = TRUE,
               layer_options = c("RFC7946=NO", "COORDINATE_PRECISION=0"))
  return(out_file)
}

#' Write the web map manifest: frame, layer files and legend styling
#'
#' @param layouts tibble; `p0_web_layouts_tbl`
#' @param imgs chr; layer image paths (tracked so the manifest rebuilds with them)
#' @param viz_tbl tibble; `p0_social_viz_tbl`
#' @param frame named num; from `web_map_frame()`
#' @param lines_file chr; GeoJSON from `write_web_map_lines()`
#' @param summaries list; per-layer hover summaries from `web_layer_summary()`,
#' in `layouts` order
#' @param shape_files named chr; `region` / `state` hover GeoJSON paths
#' @param config tibble; `p0_web_map_config`
#' @param out_file chr; output json path
#'
#' @return chr; `out_file`
#'
write_web_map_manifest <- function(layouts, imgs, viz_tbl, frame, lines_file,
                                   summaries, shape_files, config, out_file) {
  # same palette + limits as social_map()'s continuous scale
  layers <- purrr::map(seq_len(nrow(layouts)), \(i) {
    layout <- layouts[i, ]
    viz <- viz_tbl[viz_tbl[["var"]] == layout[["style_var"]], ]
    pal <- unlist(viz[["pal_custom_colors"]])
    if (!is.na(layout[["map_mid_color"]])) pal <- c(pal[1], layout[["map_mid_color"]], pal[2])
    breaks <- unlist(viz[["breaks"]])
    if (is.null(breaks)) breaks <- c(0.001, 0.01, 0.1, 10)
    # compact() drops `base` for layers that aren't split
    purrr::compact(list(
      id = layout[["id"]],
      label = layout[["ts_key"]],
      title = layout[["title"]],
      year = layout[["map_year"]],
      spatial_unit = if (layout[["map_layer"]] == "aquaculture") "state" else "watershed (HUC12)",
      # same rule social_map() uses to pick the land layer
      akhi = !grepl("^conus", layout[["map_layer"]]),
      file = sprintf("wu_map_%s.webp", layout[["id"]]),
      # land-only image drawn under the state lines, when the layer is split
      base = if (layout[["id"]] %in% unlist(config[["lines_below"]])) {
        sprintf("wu_map_%s_base.webp", layout[["id"]])
      } else NULL,
      colors = unname(pal),
      limits = range(breaks),
      # legend tick values
      breaks = breaks,
      summary = summaries[[i]]
    ))
  })

  manifest <- list(
    bbox = unname(frame),
    lines = basename(lines_file),
    # keep region/state names so the site can look shapes up by hover type
    shapes = as.list(setNames(basename(shape_files), names(shape_files))),
    units = config[["units"]],
    layers = layers
  )
  jsonlite::write_json(manifest, out_file, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  return(out_file)
}

#' Dissolve HUC12s into hydrologic region polygons for the hover layer
#'
#' Uses the shifted, coast-clipped HUC12s so regions match the map frame.
#' Requires system mapshaper.
#'
#' @param huc_sf sf; HUC12s in the OCONUS frame (`p2_averaged_wu_oconus_sf`)
#' @param crosswalk tibble; HUC12 -> Region (`p2_huc12_crosswalk`)
#' @param out_file chr; output GeoJSON path
#'
#' @return chr; `out_file`
#'
write_web_region_shapes <- function(huc_sf, crosswalk, out_file) {
  tmp_shp <- file.path(tempdir(), "huc12_regions.shp")
  if (file.exists(tmp_shp)) sf::st_delete(tmp_shp, quiet = TRUE)
  huc_sf |>
    dplyr::select(HUC) |>
    dplyr::inner_join(dplyr::filter(crosswalk, Region != "NULL"), by = c("HUC" = "HUC12")) |>
    dplyr::transmute(id = Region, name = web_region_name(Region_nam),
                     akhi = Region %in% c("19", "20")) |>
    sf::st_write(tmp_shp, quiet = TRUE)

  dir.create(dirname(out_file), showWarnings = FALSE, recursive = TRUE)
  # dissolve (with repair) closes the slivers left between simplified HUC12s
  status <- system(sprintf(
    "mapshaper %s -dissolve id copy-fields=name,akhi -simplify 8%% keep-shapes -filter-slivers -o format=geojson precision=1 force %s",
    tmp_shp, out_file))
  if (status != 0) stop("mapshaper failed dissolving regions")
  return(out_file)
}

#' Write state polygons for the aquaculture hover layer
#'
#' @param states_sf sf; shifted OCONUS states (`p2_oconus_states_sf`)
#' @param out_file chr; output GeoJSON path
#'
#' @return chr; `out_file`
#'
write_web_state_shapes <- function(states_sf, out_file) {
  dir.create(dirname(out_file), showWarnings = FALSE, recursive = TRUE)
  if (file.exists(out_file)) file.remove(out_file)
  states_sf |>
    dplyr::transmute(id = STUSPS, name = NAME, akhi = STUSPS %in% c("AK", "HI")) |>
    rmapshaper::ms_simplify(keep = 0.3, keep_shapes = TRUE) |>
    sf::st_write(out_file, driver = "GeoJSON", quiet = TRUE,
                 layer_options = c("RFC7946=NO", "COORDINATE_PRECISION=0"))
  return(out_file)
}

#' Hydrologic region display names (region 20 is Hawaii only on the map)
#'
#' @param x chr; crosswalk `Region_nam`
#'
#' @return chr
#'
web_region_name <- function(x) {
  dplyr::if_else(x == "Islands (HI, PR, PacIsl)", "Hawaii", x)
}

#' Hover summary for one web layer: total + share per region (or state)
#'
#' Values come from the same tables the map layer is drawn from.
#'
#' @param layout tibble; one `p0_web_layouts_tbl` row
#' @param wide tibble; HUC12 averages, all vars (`p2_averaged_wu_wide`)
#' @param wide_2020 tibble; calendar-2020 HUC12 averages (`p2_averaged_wu_wide_2020`)
#' @param aquaculture_sf sf; state aquaculture layer (`p2_aquaculture_state_sf`)
#' @param crosswalk tibble; HUC12 -> Region
#'
#' @return list; hover type, total mgd and rows (id, name, mgd, pct, withheld) by mgd
#' desc, withheld (no value) last
#'
web_layer_summary <- function(layout, wide, wide_2020, aquaculture_sf, crosswalk) {
  var <- layout[["map_var"]]
  if (layout[["map_layer"]] == "aquaculture") {
    hover <- "state"
    vals <- aquaculture_sf |>
      sf::st_drop_geometry() |>
      dplyr::transmute(id = STUSPS, name = NAME, mgd = .data[[var]])
  } else {
    hover <- "region"
    tbl <- tibble::as_tibble(if (layout[["map_layer"]] == "conus_2020") wide_2020 else wide)
    # thermoelectric map is fresh + saline (as in social_map())
    if (var == "tewdtot") tbl[["tewdtot"]] <- rowSums(tbl[c("tewdftot", "tewdssw")], na.rm = TRUE)
    keep <- if (grepl("^conus", layout[["map_layer"]])) as.character(1:18) else as.character(1:20)
    vals <- tbl |>
      # PR / Pacific HUC12s aren't on the map
      dplyr::filter(!substr(HUC, 1, 2) %in% c("21", "22")) |>
      dplyr::inner_join(crosswalk, by = c("HUC" = "HUC12")) |>
      dplyr::filter(Region %in% keep) |>
      dplyr::summarise(mgd = sum(.data[[var]], na.rm = TRUE), .by = c(Region, Region_nam)) |>
      dplyr::transmute(id = Region, name = web_region_name(Region_nam), mgd)
  }
  # aquaculture "D" states (withheld by USDA NASS) stay in as rows with no value; others drop NA
  vals <- vals |>
    dplyr::mutate(withheld = hover == "state" & is.na(mgd)) |>
    dplyr::filter(!is.na(mgd) | withheld) |>
    dplyr::mutate(pct = 100 * mgd / sum(mgd, na.rm = TRUE), dplyr::across(c(mgd, pct), \(x) round(x, 2))) |>
    dplyr::arrange(withheld, dplyr::desc(mgd))

  list(hover = hover, total = round(sum(vals[["mgd"]], na.rm = TRUE), 1), rows = vals)
}

#' Write the 1985-2020 national totals by category for the site's bar chart
#'
#' @param ts_tbl tibble; `p2_timeseries_tbl` (year, category, source, value)
#' @param colors named chr; category colors in stack order (bottom first)
#' @param out_file chr; output json path
#'
#' @return chr; `out_file`
#'
write_web_timeseries <- function(ts_tbl, colors, out_file) {
  values <- ts_tbl |>
    dplyr::summarise(mgd = round(sum(value), 1), .by = c(year, category)) |>
    dplyr::arrange(year, match(category, names(colors)))
  out <- list(
    years = sort(unique(values[["year"]])),
    categories = purrr::map2(names(colors), unname(colors), \(n, c) list(name = n, color = c)),
    values = values
  )
  dir.create(dirname(out_file), showWarnings = FALSE, recursive = TRUE)
  jsonlite::write_json(out, out_file, auto_unbox = TRUE, pretty = TRUE, digits = NA)
  return(out_file)
}
