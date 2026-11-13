#' Build the continuous-legend map for one social layout
#'
#' @param layout tibble; one `p0_social_layouts_tbl` row
#' @param data_layers named list; data sf per `map_layer` (`total_split` is a
#' list of sf named by var)
#' @param land_layers named list; `conus` / `oconus`, each a list of land +
#' borders sf
#' @param viz_tbl tibble; `p0_social_viz_tbl`
#' @param border_scale num; state border width relative to the 16:9 maps
#'
#' @return ggplot
#'
social_map <- function(layout, data_layers, land_layers, viz_tbl, border_scale) {
  data_sf <- data_layers[[layout[["map_layer"]]]]
  if (layout[["map_layer"]] == "total_split") data_sf <- data_sf[[layout[["map_var"]]]]
  # thermoelectric map is fresh + saline
  if (layout[["map_var"]] == "tewdtot") {
    data_sf <- dplyr::mutate(data_sf, tewdtot = dplyr::if_else(
      is.na(tewdftot) & is.na(tewdssw), NA_real_,
      dplyr::coalesce(tewdftot, 0) + dplyr::coalesce(tewdssw, 0)))
  }
  land <- land_layers[[if (grepl("^conus", layout[["map_layer"]])) "conus" else "oconus"]]

  # borrow styling from style_var; add the mid swatch as a third palette stop
  viz <- viz_tbl[viz_tbl[["var"]] == layout[["style_var"]], ]
  viz[["var"]] <- layout[["map_var"]]
  viz[["state_border_linewidth"]] <- viz[["state_border_linewidth"]] * border_scale
  if (!is.na(layout[["map_mid_color"]])) {
    pal <- unlist(viz[["pal_custom_colors"]])
    viz[["pal_custom_colors"]] <- list(c(pal[1], layout[["map_mid_color"]], pal[2]))
  }

  generate_map(data_sf, viz, land[["land"]], land[["borders"]], continuous = TRUE)
}

#' Build the time series chart for one social layout
#'
#' @param layout tibble; one `p0_social_layouts_tbl` row
#' @param ts_layers named list; `lower48` and `us`, each with `category`,
#' `Groundwater` and `Surface water` tables; picked to match the map's extent
#' @param ts_config tibble; `p0_timeseries_config` (colors)
#' @param config tibble; `p0_social_config` (incl. groundwater color overrides)
#'
#' @return ggplot
#'
social_chart <- function(layout, ts_layers, ts_config, config) {
  key <- layout[["ts_key"]]
  # same rule social_map() uses: lower-48 maps get lower-48 data, others all 50 states
  ts_layers <- ts_layers[[if (grepl("^conus", layout[["map_layer"]])) "lower48" else "us"]]
  gw_colors <- ts_config[["category_gw_colors"]][[1]]
  gw_overrides <- config[["category_gw_overrides"]][[1]]
  gw_colors[names(gw_overrides)] <- gw_overrides
  args <- switch(
    layout[["ts_type"]],
    category = list(
      data = filter(ts_layers[["category"]], category == key),
      fill_col = "source",
      fill_colors = c("Surface water" = ts_config[["category_colors"]][[1]][[key]],
                      "Groundwater" = gw_colors[[key]])),
    total = list(data = ts_layers[["category"]], fill_col = "source",
                 fill_colors = config[["total_source_colors"]][[1]]),
    salinity = list(data = ts_layers[[key]], fill_col = "salinity",
                    fill_colors = ts_config[["salinity_colors"]][[1]])
  )

  build_timeseries_chart(args[["data"]], args[["fill_col"]], args[["fill_colors"]], config, y_unit = "mgd",
                         top_expand = config[["chart_top_expand"]]) +
    guides(fill = guide_legend(nrow = if (length(args[["fill_colors"]]) > 4) 2 else 1)) +
    # centered legend below the chart, text sized to match the map's color bar
    theme(legend.position = "bottom",
          legend.justification = "center",
          legend.key.size = grid::unit(config[["legend_key_size"]], "in"),
          legend.text = element_text(size = config[["legend_font_size"]]))
}

#' Compose + save one 4:5 social media layout
#'
#' Centered title and year, map, continuous map legend, then the time series.
#'
#' @param map ggplot; from `social_map()`
#' @param chart ggplot; from `social_chart()`
#' @param layout tibble; one `p0_social_layouts_tbl` row
#' @param config tibble; `p0_social_config`
#' @param out_file chr; output png path
#'
#' @return chr; `out_file`
#'
build_social_page <- function(map, chart, layout, config, out_file) {
  check_and_hoist_font(config[["plot_font"]])

  # colour bar length is set on the guide (ggplot2 >= 3.5), not the plot theme
  bar <- guide_colourbar(title = NULL, direction = "horizontal", theme = theme(
    legend.key.width = grid::unit(config[["legend_bar_width"]], "in"),
    legend.key.height = grid::unit(0.1, "in"),
    legend.text = element_text(family = config[["axis_font"]], color = "grey20",
                               size = config[["legend_font_size"]])
  ))
  legend <- get_legend_non0(
    map + guides(fill = bar, colour = bar) + theme(legend.position = "bottom")
  )

  canvas <- grid::rectGrob(
    gp = grid::gpar(fill = config[["background_color"]], col = config[["background_color"]])
  )

  p <- ggdraw(xlim = c(0, 1), ylim = c(0, 1)) +
    draw_grob(canvas) +
    draw_text(layout[["title"]], x = 0.5, y = 0.975, hjust = 0.5, vjust = 1,
              family = config[["title_font"]], color = config[["title_font_color"]],
              size = config[["title_font_size"]]) +
    draw_text(as.character(layout[["map_year"]]), x = 0.5, y = 0.915, hjust = 0.5, vjust = 1,
              family = config[["year_font"]], color = config[["title_font_color"]],
              size = config[["year_font_size"]]) +
    draw_plot(map + theme(legend.position = "none"), x = 0.02, y = config[["map_y"]],
              width = 0.96, height = config[["map_height"]]) +
    draw_plot(legend, x = config[["legend_x"]], y = config[["legend_y"]], width = 0.6, height = 0.04) +
    # map legend label, one word per line, centered on the color bar
    draw_text(gsub(" ", "\n", layout[["map_label"]]), x = config[["label_x"]],
              y = config[["legend_y"]] + 0.02, hjust = 0, vjust = 0.5, lineheight = 0.9,
              family = config[["axis_font"]], color = config[["label_font_color"]],
              size = config[["section_font_size"]]) +
    # divider separating the map legend from the time series
    draw_line(x = c(0.06, 0.94), y = rep(config[["divider_y"]], 2),
              color = config[["divider_color"]], linewidth = 0.5) +
    draw_text("Annual total withdrawals", x = config[["label_x"]],
              y = config[["chart_label_y"]], hjust = 0, vjust = 1,
              family = config[["axis_font"]], color = config[["label_font_color"]],
              size = config[["section_font_size"]]) +
    draw_plot(chart, x = 0.05, y = config[["chart_y"]], width = 0.9,
              height = config[["chart_height"]])

  ggsave(out_file, p, width = config[["plot_width"]], height = config[["plot_height"]],
         dpi = config[["plot_dpi"]], bg = "white")

  return(out_file)
}
