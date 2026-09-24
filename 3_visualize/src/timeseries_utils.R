#' Stop if a font isn't installed, else register all its variants
#'
#' @param plot_font chr; font family
#'
check_and_hoist_font <- function(plot_font) {
  if (!plot_font %in% systemfonts::system_fonts()[["family"]]) {
    stop("You must install the Source Sans 3 font to your system. Download all variants from https://fonts.google.com/specimen/Source+Sans+3?query=source+sans")
  }
  font_hoist(plot_font, silent = TRUE)
}

#' Build a water use time series stacked bar chart
#'
#' Bars stack by `fill_col` in `fill_colors` order (first at the bottom), with
#' each year's total labeled above.
#'
#' @param data tibble; `p2_timeseries_tbl` or a subset
#' @param fill_col chr; column to stack by ("source", "category" or "salinity")
#' @param fill_colors named chr; hex color per `fill_col` value
#' @param config tibble; one row with years, bar_width, axis_font,
#' axis_font_size, label_font_size
#' @param y_unit chr; optional unit shown under the top y-axis label
#' @param top_expand num; headroom above the tallest bar (fraction of the y range)
#'
#' @return ggplot
#'
build_timeseries_chart <- function(data, fill_col, fill_colors, config, y_unit = NULL,
                                   top_expand = 0.08) {
  # one segment per year and fill (e.g. a category's gw + sw rows in the total)
  data <- data |>
    summarise(value = sum(value), .by = c(year, all_of(fill_col))) |>
    mutate(fill = factor(.data[[fill_col]], levels = names(fill_colors)))
  totals <- summarise(data, value = sum(value), .by = year)
  years <- config[["years"]][[1]]

  ggplot(data, aes(x = year, y = value)) +
    # 5-year spacing, so bar_width is a fraction of the gap between years
    geom_col(aes(fill = fill), width = 5 * config[["bar_width"]],
             position = position_stack(reverse = TRUE)) +
    geom_text(data = totals, aes(label = scales::comma(value, accuracy = 1)),
              vjust = -0.6, family = config[["axis_font"]],
              size = config[["label_font_size"]]) +
    scale_fill_manual(values = fill_colors,
                      breaks = intersect(names(fill_colors), data[["fill"]])) +
    scale_x_continuous(breaks = years, limits = range(years) + c(-2.5, 2.5)) +
    scale_y_continuous(
      labels = \(x) {
        lab <- scales::comma(x)
        if (!is.null(y_unit)) lab[which.max(x)] <- paste0(lab[which.max(x)], "\n", y_unit)
        lab
      },
      expand = expansion(mult = c(0, top_expand))
    ) +
    theme_minimal(base_family = config[["axis_font"]], base_size = config[["axis_font_size"]]) +
    theme(
      panel.grid.major.x = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major.y = element_line(color = "grey90", linewidth = 0.3),
      axis.title = element_blank(),
      axis.text = element_text(color = "grey30"),
      legend.position = "top",
      # anchor to the plot edge (not the panel) so it lines up with the title
      legend.location = "plot",
      legend.justification = "left",
      legend.margin = margin(0, 0, 0, 0),
      legend.title = element_blank(),
      legend.text = element_text(color = "grey20"),
      plot.margin = margin(5.5, 5.5, 5.5, 0)
    )
}

#' Build + save one water use time series page (16:9)
#'
#' @inheritParams build_timeseries_chart
#' @param title chr; chart title
#' @param config tibble; `p0_timeseries_config` (one row)
#' @param out_file chr; output png path
#' @param note chr; bottom note, defaults to the config's `map_note`
#'
#' @return chr; `out_file`
#'
build_timeseries_page <- function(data, fill_col, fill_colors, title, config,
                                  out_file, note = config[["map_note"]]) {
  check_and_hoist_font(config[["plot_font"]])
  chart <- build_timeseries_chart(data, fill_col, fill_colors, config)

  margin_cowplot <- config[["margin_cowplot"]]
  canvas <- grid::rectGrob(
    x = 0, y = 0, width = config[["plot_width"]], height = config[["plot_height"]],
    gp = grid::gpar(fill = config[["background_color"]], alpha = 1,
                    col = config[["background_color"]])
  )

  p <- ggdraw(xlim = c(0, 1), ylim = c(0, 1)) +
    draw_grob(canvas, x = 0, y = 1, height = config[["plot_height"]],
              width = config[["plot_width"]], hjust = 0, vjust = 1) +
    draw_text(title, x = margin_cowplot, y = 1 - margin_cowplot, hjust = 0, vjust = 1,
              family = config[["title_font"]], color = config[["title_font_color"]],
              size = config[["title_font_size"]]) +
    draw_label(config[["units"]], x = margin_cowplot, y = 1 - margin_cowplot * 2.6,
               hjust = 0, vjust = 1, fontfamily = config[["units_font"]],
               color = config[["title_font_color"]], size = config[["units_font_size"]]) +
    # starts at the title's left margin so the legend lines up with it
    draw_plot(chart, x = margin_cowplot, y = config[["body_y"]],
              width = 1 - 1.5 * margin_cowplot, height = config[["body_height"]]) +
    draw_label(note, x = margin_cowplot, y = margin_cowplot,
               hjust = 0, vjust = 0, fontfamily = config[["annotation_font"]],
               color = config[["annotation_font_color"]], size = config[["note_font_size"]])

  ggsave(out_file, p, width = config[["plot_width"]], height = config[["plot_height"]],
         dpi = config[["plot_dpi"]], bg = "white")

  return(out_file)
}
