#' Build ">x to y" labels for categorical bins
#'
#' @param breaks numeric; interior break points
#'
#' @return chr; class labels from lowest to highest
#'
bin_labels <- function(breaks) {
  b <- vapply(breaks, \(z) format(z, scientific = FALSE, trim = TRUE), character(1))
  n <- length(breaks)
  c(paste0("≤", b[1]),
    paste0(">", b[-n], " to ", b[-1]),
    paste0(">", b[n]))
}

#' Generate a CONUS map of a given data variable
#'
#' Uses a shared categorical log scale (fixed breaks) across all maps, or a
#' continuous log scale over the same break range when `continuous = TRUE`.
#'
#' @param data_sf the data layer, as a sf object
#' @param viz_config_tbl configuration table with key parameters for visualizing the
#' data variable
#' @param conus_sf conus polygon sf object
#' @param inner_borders_sf inner state borders sf object
#' @param continuous lgl; continuous color bar instead of binned classes
#'
#' @return ggplot map of data variable
#'
generate_map <- function(data_sf, viz_config_tbl, conus_sf, inner_borders_sf,
                         continuous = FALSE) {

  var <- viz_config_tbl[["var"]]
  pal <- unlist(viz_config_tbl[["pal_custom_colors"]])
  shadow_sigma <- 16
  # land + missing-HUC12 color; white unless the config sets one (mining)
  land_fill <- viz_config_tbl[["land_fill"]]
  if (is.null(land_fill) || is.na(land_fill)) land_fill <- "white"

  # Categorical log breaks. Shared default across maps, but a sector can
  # override via a viz-config `breaks` list-column (aquaculture)
  breaks <- unlist(viz_config_tbl[["breaks"]])
  if (is.null(breaks)) breaks <- c(0.001, 0.01, 0.1, 10)

  if (isTRUE(continuous)) {
    # values beyond the break range (incl. 0) squish to the end colors, so the
    # low end is labeled 0
    lims <- range(breaks)
    fmt <- \(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)
    fill_layers <- list(
      geom_sf(data = data_sf, aes(fill = .data[[var]], color = .data[[var]], geometry = geometry)),
      scale_fill_gradientn(
        colours = pal, transform = "log10", limits = lims, breaks = lims,
        labels = c("0", paste0("≥", fmt(lims[2]), " mgd")),
        oob = scales::oob_squish_any, na.value = land_fill,
        aesthetics = c("fill", "color"), guide = guide_colourbar(title = NULL)
      )
    )
  } else {
    labels <- bin_labels(breaks)
    colors <- grDevices::colorRampPalette(pal)(length(labels))
    # Cut input stays numeric even when the data layer is a plain data.frame-backed sf
    data_sf[["bin"]] <- cut(data_sf[[var]], c(-Inf, breaks, Inf), labels = labels)

    # geom_sf omits legend keys for classes with no features; add an empty-geometry
    # row per missing class so every class shows (with its color) in the legend
    missing <- setdiff(labels, as.character(data_sf[["bin"]]))
    if (length(missing) > 0) {
      dummy <- data_sf[rep(1, length(missing)), ]
      dummy[["bin"]] <- factor(missing, levels = labels)
      sf::st_geometry(dummy) <- sf::st_sfc(
        rep(list(sf::st_multipolygon()), length(missing)),
        crs = sf::st_crs(data_sf))
      data_sf <- rbind(data_sf, dummy)
    }

    fill_layers <- list(
      geom_sf(data = data_sf, aes(fill = bin, color = bin, geometry = geometry)),
      scale_fill_manual(
        values = setNames(colors, labels),
        aesthetics = c("fill", "color"),
        drop = FALSE, na.value = land_fill, na.translate = FALSE,
        guide = guide_legend(
          reverse = TRUE,
          override.aes = list(color = "grey60", linewidth = 0.2)
        )
      )
    )
  }

  ggplot() +
    ggfx::with_shadow(
      geom_sf(data = conus_sf, fill = land_fill, color = NA, linewidth = 0),
      colour = viz_config_tbl[["shadow_color"]],
      x_offset = 0, y_offset = 0, sigma = shadow_sigma
    ) +
    fill_layers +
    geom_sf(data = inner_borders_sf, fill = NA,
            color = viz_config_tbl[["state_border_color"]],
            linewidth = viz_config_tbl[["state_border_linewidth"]],
            lineend = "round") +
    theme_void() +
    theme(legend.position = "left", legend.title = element_blank(),
          legend.key.spacing.y = grid::unit(8, "pt"))
}

#' Get legend (and avoid returning zeroGrob objects)
#'
#' @param plot a ggplot
#'
#' @return a grob with "guide-box" component name (i.e., a legend)
#' 
get_legend_non0 <- function(plot) {
  legends <- cowplot::get_plot_component(plot, "guide-box", return_all = T)
  legends <- legends[["grobs"]]
  non0_idx <- which(! purrr::map_lgl(legends, ~ inherits(., what = "zeroGrob")))
  
  if(length(non0_idx) == 0) {
    cli::cli_warn(c("!" = "No non-zeroGrob legends. Returning `NULL`."))
    return(null)
  }
  
  if(length(non0_idx) > 1) {
    cli::cli_warn(c("!" = "Multiple legends exist. Returning the first one."))
  }
  
  legends[non0_idx][[1]]
}

# https://yjunechoe.github.io/posts/2021-06-24-setting-up-and-debugging-custom-fonts/
#' Get all variants of a font
#'
#' @param family font family for which to get all variants
#' @param silent logical - display message with extracted variants or no
#'
#' @return Nothing - simply registers font variants with system
#' 
font_hoist <- function(family, silent = FALSE) {
  font_specs <- systemfonts::system_fonts() %>%
    dplyr::filter(family == .env[["family"]]) %>%
    dplyr::mutate(family = paste(.data[["family"]], .data[["style"]])) %>%
    dplyr::select(plain = "path", name = "family")
  
  purrr::pwalk(as.list(font_specs), systemfonts::register_font)
  
  if (!silent)  message(paste0("Hoisted ", nrow(font_specs), " variants:\n",
                               paste(font_specs[["name"]], collapse = "\n")))
}

#' Create appropriate subtitle
#' 
#' @param subtitle_salinity string containing display_subtitle_salinity
#' @param subtitle_loction string containing display_subtitle_loction
#' @param subtitle_source string containing display_subtitle_source
#' 
#' @return subtitle string for use in build_plot function
#' 
create_subtitle <- function(subtitle_salinity, subtitle_loction, subtitle_source) {
  subtitles <- c(subtitle_salinity, subtitle_loction, subtitle_source)
  filled_subtitles <- subtitles[subtitles != ""]
  
  if (length(filled_subtitles) > 0) {
    return(paste0(" | ", paste(filled_subtitles, collapse = " ")))
  } else {
    return("")
  }
}

#' Format the averaged month range for the map annotation
#'
#' Uses abbreviated months and shows the year once when the start and end share
#' the same year.
#'
#' @param start_ym,end_ym chr; "YYYY-MM" bounds of the averaged record
#'
#' @return chr; e.g. "Jan to Dec 2020" or "Jan 2010 to Dec 2020"
#'
format_date_range <- function(start_ym, end_ym) {
  s <- as.Date(paste0(start_ym, "-01"))
  e <- as.Date(paste0(end_ym, "-01"))
  if (format(s, "%Y") == format(e, "%Y")) {
    sprintf("%s to %s %s", format(s, "%b"), format(e, "%b"), format(e, "%Y"))
  } else {
    sprintf("%s to %s", format(s, "%b %Y"), format(e, "%b %Y"))
  }
}

#' Build static map
#'
#' @param data_sf the data layer, as a sf object
#' @param data_config_tbl configuration table with key parameters for data 
#' variable
#' @param viz_config_tbl configuration table with key parameters for visualizing 
#' the data variable
#' @param plotting_config_tbl configuration table with key parameters for 
#' plotting 
#' @param conus_sf conus polygon sf object
#' @param inner_borders_sf inner state borders sf object
#' @param usgs_logo_png file path to USGS logo
#' @param locator_map_png file path to CONUS locator map
#' @param outfile_template template to use for naming out file
#' @param avg_2020 lgl; if `TRUE`, `data_sf` covers calendar year 2020 only
#' rather than the configured year window. Only affects the year label in the
#' output filename - `data_sf` and `date_range` must already be the 2020 ones
#'
#' @return file path of final static map image
#'
build_plot <- function(data_sf, data_config_tbl, viz_config_tbl, date_range,
                       plotting_config_tbl, conus_sf, inner_borders_sf,
                       usgs_logo_png, locator_map_png, outfile_template,
                       oconus_map_y_bump, avg_2020, title_x_offset = 0) {

  # Generate ggplot map
  map <- generate_map(data_sf = data_sf, 
                      viz_config_tbl = viz_config_tbl,
                      conus_sf = conus_sf, 
                      inner_borders_sf = inner_borders_sf)
  
  # Define cowplotting params
  plot_width_cowplot_scalar <- 
    plotting_config_tbl[["plot_height"]] / plotting_config_tbl[["plot_width"]]
  margin_cowplot <- 0.04
  usgs_logo_width <- 0.1
  buffer_cowplot_vertical <- 0.004
  buffer_cowplot_horizontal <- buffer_cowplot_vertical * plot_width_cowplot_scalar
  # OCONUS maps carry AK/HI insets low in the panel; lift the whole map so they
  # clear the bottom-left annotation
  map_y <- margin_cowplot / 2.5
  if (isTRUE(data_config_tbl[["include_oconus"]])) map_y <- map_y + oconus_map_y_bump

  # Bottom data-source note
  map_note <- data_config_tbl[["map_note"]]
  if (is.null(map_note) || is.na(map_note)) map_note <- viz_config_tbl[["map_note"]]
  if (is.null(map_note) || is.na(map_note)) {
    map_note <- sprintf("Modeled monthly values averaged from\n%s by HUC12",
                        format_date_range(date_range[["start_ym"]],
                                          date_range[["end_ym"]]))
  }

  # For font use approach outlined here: # https://yjunechoe.github.io/posts/2021-06-24-setting-up-and-debugging-custom-fonts/
  # CHECK IF HAVE FONT IN SYSTEM
  
  system_fonts <- systemfonts::system_fonts() |> pull(family)
  if (!plotting_config_tbl[["plot_font"]] %in% system_fonts) {
    stop("You must install the Source Sans 3 font to your system. Download all variants of the font from https://fonts.google.com/specimen/Source+Sans+3?query=source+sans")
  }
  
  # get all font styles
  font_hoist(plotting_config_tbl[["plot_font"]], silent = TRUE)
  
  # # If want to check style names
  # # Grab the newly registered font families
  # source_sans_3_styles <- systemfonts::registry_fonts() %>%
  #   filter(str_detect(family, plotting_config_tbl[["plot_font"]]), style == "Regular") %>%
  #   pull(family)
  
  # Build title params
  shape_title <- systemfonts::shape_string(data_config_tbl[["display_name"]],
                                           family = plotting_config_tbl[["title_font"]],
                                           size = plotting_config_tbl[["title_font_size"]], 
                                           res = plotting_config_tbl[["plot_dpi"]])
  width_title <- shape_title[["metrics"]][["width"]] -
    shape_title[["metrics"]][["left_bearing"]]
  # Measure title height from a descender-free reference so the units line sits
  # consistently regardless of glyphs like 'g' in "Irrigation"
  shape_height_ref <- systemfonts::shape_string(
    "Withdrawals",
    family = plotting_config_tbl[["title_font"]],
    size = plotting_config_tbl[["title_font_size"]],
    res = plotting_config_tbl[["plot_dpi"]]
  )
  height_title <- shape_height_ref[["metrics"]][["height"]] -
    shape_height_ref[["metrics"]][["top_bearing"]] -
    shape_height_ref[["metrics"]][["bottom_bearing"]] -
    shape_height_ref[["metrics"]][["top_border"]]
  
  # pull legend
  legend <- get_legend_non0(map + theme(
    legend.text = element_text(color = plotting_config_tbl[["legend_font_color"]], 
                               size = plotting_config_tbl[["legend_font_size"]],
                               family = plotting_config_tbl[["legend_font"]])))
  
  
  # Compose final plot
  
  # The background canvas for your viz
  canvas <- grid::rectGrob(
    x = 0, y = 0, 
    width = plotting_config_tbl[["plot_width"]], 
    height = plotting_config_tbl[["plot_height"]],
    gp = grid::gpar(fill = plotting_config_tbl[["background_color"]], 
                    alpha = 1, col = plotting_config_tbl[["background_color"]])
  )
  
  # Load in USGS logo (also a black logo available)
  usgs_logo <- magick::image_read(usgs_logo_png)

  # Load in locator map
  locator_map <- magick::image_read(locator_map_png)
  
  ggdraw(ylim = c(0,1),
         xlim = c(0,1)) +
    # a background
    draw_grob(
      canvas,
      x = 0, y = 1,
      height = plotting_config_tbl[["plot_height"]], 
      width = plotting_config_tbl[["plot_width"]],
      hjust = 0, vjust = 1
    ) +
    # Title + subtitle
    draw_text(
      c(data_config_tbl[["display_name"]], 
        create_subtitle(
          data_config_tbl[["display_subtitle_salinity"]],
          data_config_tbl[["display_subtitle_location"]],
          data_config_tbl[["display_subtitle_source"]])
      ),
      x = width_title/(plotting_config_tbl[["plot_dpi"]]*plotting_config_tbl[["plot_width"]]) + margin_cowplot + title_x_offset,
      y = 1 - margin_cowplot,
      hjust = c(1, 0),
      vjust = 1,
      family = c(plotting_config_tbl[["title_font"]], plotting_config_tbl[["subtitle_font"]]),
      color = plotting_config_tbl[["title_font_color"]],
      size = plotting_config_tbl[["title_font_size"]]
    ) +
    # Units
    draw_label(
      tolower(data_config_tbl[["units"]]),
      x = margin_cowplot + buffer_cowplot_horizontal,
      y = 1 - (margin_cowplot * 1.5) - height_title/(plotting_config_tbl[["plot_dpi"]]*plotting_config_tbl[["plot_height"]]),
      hjust = 0,
      vjust = 1,
      fontfamily = plotting_config_tbl[["units_font"]],
      color = plotting_config_tbl[["units_font_color"]],
      size = plotting_config_tbl[["units_font_size"]]
    ) +
    # the map
    draw_plot(
      map + theme(legend.position = "none"),
      x = margin_cowplot / 1.5,
      y = map_y,
      height = 0.85
    ) +
    # the legend
    draw_plot(
      legend,
      x = margin_cowplot + buffer_cowplot_horizontal,
      y = 0.5,
      width = 0.145,
      height = 0.1,
      hjust = 0, vjust = 0.5,
      halign = 0, valign = 0
    ) +
    # Add locator map
    draw_image(
      locator_map, 
      x = 1 - margin_cowplot - usgs_logo_width/2,
      y = margin_cowplot + usgs_logo_width * 0.76,
      width = usgs_logo_width * 1.1, 
      hjust = 0.5, vjust = 0, 
      halign = 1, valign = 0
    ) +
    # Add logo
    draw_image(
      usgs_logo, 
      x = 1 - margin_cowplot,
      y = margin_cowplot,
      width = usgs_logo_width, 
      hjust = 1, vjust = 0, 
      halign = 0, valign = 0
    ) +
    # data-source statement
    draw_label(
      map_note,
      x = margin_cowplot + buffer_cowplot_horizontal,
      y = margin_cowplot + buffer_cowplot_vertical, # + data_access_text_height + qr_code_height 
      hjust = 0,
      vjust = 0,
      fontfamily = plotting_config_tbl[["annotation_font"]],
      color = plotting_config_tbl[["annotation_font_color"]],
      size = plotting_config_tbl[["annotation_font_size"]])
  
  # Year label for the filename: a single year when the window is one year, or
  # when avg_2020 narrows it; otherwise "{start}_{end}"
  start_year <- data_config_tbl[["map_start_year"]]
  end_year <- data_config_tbl[["map_end_year"]]
  year_label <- if (isTRUE(avg_2020) || start_year == end_year) {
    as.character(if (isTRUE(avg_2020)) 2020L else start_year)
  } else {
    stringr::str_glue("{start_year}_{end_year}")
  }

  # Save the final image
  ggsave(
    filename = sprintf(outfile_template, data_config_tbl[["var"]], year_label),
    dev = "png",
    width = plotting_config_tbl[["plot_width"]], 
    height = plotting_config_tbl[["plot_height"]], 
    dpi = plotting_config_tbl[["plot_dpi"]]
  )
}
