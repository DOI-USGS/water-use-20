#' Stack labeled totals top-down starting at y_top, with `gap` between blocks
#'
#' @param labels chr; node labels, top-down stacking order
#' @param totals num; total height per label, same order as `labels`
#' @param y_top num; y-coordinate of the top of the stack
#' @param gap num; vertical gap between consecutive blocks
#'
#' @return named list; one `c(ymin, ymax)` per label
#'
stack_nodes <- function(labels, totals, y_top, gap) {
  ymax <- unname(y_top)
  out <- list()
  for (i in seq_along(labels)) {
    ymin <- ymax - unname(totals[[i]])
    out[[labels[i]]] <- c(ymin = ymin, ymax = ymax)
    ymax <- ymin - gap
  }
  out
}

#' Place sub-segments inside a node's `[ymin, ymax]`, with `gap` between them
#'
#' @param node_ymax num; top of the node to fill
#' @param ordered_labels chr/factor; sub-segment labels, stacking order
#' @param ordered_values num; sub-segment heights, same order
#' @param gap num; vertical gap between consecutive sub-segments
#'
#' @return tibble; label, ymin, ymax
#'
place_segments <- function(node_ymax, ordered_labels, ordered_values, gap) {
  ymax <- unname(node_ymax)
  rows <- list()
  for (i in seq_along(ordered_labels)) {
    ymin <- ymax - unname(ordered_values[[i]])
    rows[[i]] <- tibble(label = as.character(ordered_labels[i]),
                        ymin = ymin, ymax = ymax)
    ymax <- ymin - gap
  }
  bind_rows(rows)
}

#' Sigmoid-interpolated curve between two (x, y) endpoints
#'
#' @param x0,x1 num; start/end x
#' @param y0,y1 num; start/end y
#' @param n int; number of interpolated points
#'
#' @return tibble; x, y path
#'
sankey_sigmoid_curve <- function(x0, x1, y0, y1, n = 60) {
  t <- seq(0, 1, length.out = n)
  s <- 1 / (1 + exp(-12 * (t - 0.5)))
  s <- (s - min(s)) / (max(s) - min(s))
  tibble(x = x0 + t * (x1 - x0), y = y0 + s * (y1 - y0))
}

#' Closed ribbon polygon between a left span and a right span
#'
#' @param y0_min,y0_max num; left-edge y-range
#' @param y1_min,y1_max num; right-edge y-range
#' @param x0,x1 num; left/right x position
#'
#' @return tibble; x, y polygon path
#'
sankey_ribbon_polygon <- function(y0_min, y0_max, y1_min, y1_max, x0, x1) {
  top <- sankey_sigmoid_curve(x0, x1, y0_max, y1_max)
  bot <- sankey_sigmoid_curve(x0, x1, y0_min, y1_min) |> arrange(desc(x))
  bind_rows(top, bot)
}

#' Build the Sankey's node/ribbon/label geometry from a flows table
#'
#' Small categories get a minimum node height (Irrigation dwarfs Livestock by
#' ~60x; a strictly linear height would squeeze the smallest labels into an
#' unreadable cluster), then that category's flows are scaled up
#' proportionally so relative source shares and ribbon widths stay
#' consistent. Only the drawn geometry is floored - `source_rects`/
#' `category_rects` totals stay the true, unfloored sums.
#'
#' @param flows tibble; category, source, value (`build_sankey_flows()`)
#' @param config tibble; `p0_sankey_config` (one row)
#'
#' @return list; ribbons, source_rects, category_rects, category_detail,
#' plus the resolved x-positions
#'
build_sankey_layout <- function(flows, config) {
  source_colors <- config[["source_colors"]][[1]]
  source_order <- names(source_colors)
  category_order <- flows |>
    summarise(total = sum(value), .by = category) |>
    arrange(desc(total)) |>
    pull(category)

  grand_total <- sum(flows[["value"]])
  node_gap <- grand_total * config[["node_gap_frac"]]
  sub_gap <- grand_total * config[["sub_gap_frac"]]

  category_totals_raw <- flows |>
    summarise(total = sum(value), .by = category) |>
    tibble::deframe()
  category_floor <- grand_total * config[["category_floor_frac"]]
  category_scale <- pmax(category_totals_raw, category_floor) / category_totals_raw
  flows <- flows |> mutate(layout_value = value * category_scale[category])

  source_totals <- vapply(source_order, \(s) sum(flows[["value"]][flows[["source"]] == s]), numeric(1))
  category_totals <- vapply(category_order, \(c) sum(flows[["value"]][flows[["category"]] == c]), numeric(1))

  # node sizing uses the floored layout_value (so small nodes stay visible)
  source_layout_totals <- vapply(source_order,
    \(s) sum(flows[["layout_value"]][flows[["source"]] == s]), numeric(1))
  category_layout_totals <- vapply(category_order,
    \(c) sum(flows[["layout_value"]][flows[["category"]] == c]), numeric(1))

  # place_segments() inserts sub_gap *between* the ribbons stacked inside a
  # node, so a node with n flows needs (n-1) extra sub_gaps of height 
  source_n <- vapply(source_order, \(s) sum(flows[["source"]] == s), integer(1))
  category_n <- vapply(category_order, \(c) sum(flows[["category"]] == c), integer(1))
  source_layout <- source_layout_totals + sub_gap * (source_n - 1)
  category_layout <- category_layout_totals + sub_gap * (category_n - 1)

  y_top <- max(sum(source_layout) + node_gap * (length(source_order) - 1),
              sum(category_layout) + node_gap * (length(category_order) - 1))
  source_nodes <- stack_nodes(source_order, source_layout, y_top, node_gap)
  category_nodes <- stack_nodes(category_order, category_layout, y_top, node_gap)

  # source (left) segments: stacked in category_order
  source_segments <- lapply(source_order, function(s) {
    d <- flows |> filter(source == s) |>
      mutate(category = factor(category, levels = category_order)) |>
      arrange(category)
    place_segments(source_nodes[[s]][["ymax"]], d[["category"]], d[["layout_value"]], sub_gap) |>
      mutate(source = s)
  }) |> bind_rows()

  # category (right) segments: stacked in source_order
  category_segments <- lapply(category_order, function(cat) {
    d <- flows |> filter(category == cat) |>
      mutate(source = factor(source, levels = source_order)) |>
      arrange(source)
    place_segments(category_nodes[[cat]][["ymax"]], d[["source"]], d[["layout_value"]], sub_gap) |>
      mutate(category = cat)
  }) |> bind_rows()

  x_source <- config[["x_source"]]
  x_source_edge <- config[["x_source_edge"]]
  source_label_x <- x_source - config[["source_label_gap"]]
  x_category_edge <- config[["x_category_edge"]]

  # ribbons: join the matching left/right segment for each flow
  ribbons <- purrr::pmap_dfr(flows, function(source, category, value, ...) {
    L <- source_segments |> filter(source == !!source, label == category)
    R <- category_segments |> filter(category == !!category, label == source)
    poly <- sankey_ribbon_polygon(L[["ymin"]], L[["ymax"]], R[["ymin"]], R[["ymax"]], x_source_edge, x_category_edge)
    poly[["source"]] <- source
    poly[["category"]] <- category
    poly[["group"]] <- paste(source, category)
    poly
  })

  source_rects <- tibble(
    label = names(source_nodes),
    ymin = vapply(source_nodes, `[[`, numeric(1), "ymin"),
    ymax = vapply(source_nodes, `[[`, numeric(1), "ymax"),
    total = unname(source_totals[names(source_nodes)]),
    fill = unname(source_colors[names(source_nodes)])
  )

  category_rects <- tibble(
    label = names(category_nodes),
    ymin = vapply(category_nodes, `[[`, numeric(1), "ymin"),
    ymax = vapply(category_nodes, `[[`, numeric(1), "ymax"),
    total = unname(category_totals[names(category_nodes)])
  )

  # per-category gw/sw breakdown: a thin stacked mini-bar, value text just
  # to its left
  detail_bar_x0 <- x_category_edge + config[["detail_bar_gap"]]
  detail_bar_x1 <- detail_bar_x0 + config[["detail_bar_width"]]
  detail_value_x <- detail_bar_x0 - config[["detail_value_gap"]]
  category_label_x <- detail_bar_x1 + config[["category_label_gap"]]

  category_detail <- category_segments |>
    rename(source = label) |>
    left_join(flows |> select(source, category, value), by = c("source", "category"))

  list(
    grand_total = grand_total,
    source_colors = source_colors,
    ribbons = ribbons,
    source_rects = source_rects,
    category_rects = category_rects,
    category_detail = category_detail,
    x_source = x_source,
    x_source_edge = x_source_edge,
    source_label_x = source_label_x,
    x_category_edge = x_category_edge,
    detail_bar_x0 = detail_bar_x0,
    detail_bar_x1 = detail_bar_x1,
    detail_value_x = detail_value_x,
    category_label_x = category_label_x
  )
}

#' Build the Sankey ggplot from `build_sankey_layout()`'s output
#'
#' @param layout list; from `build_sankey_layout()`
#' @param config tibble; `p0_sankey_config` (one row)
#'
#' @return ggplot
#'
build_sankey_plot <- function(layout, config) {

  mgd <- function(x) format(round(x), big.mark = ",", trim = TRUE)
  annotation_font <- config[["annotation_font"]]
  name_size <- config[["name_font_size"]]
  detail_size <- config[["detail_font_size"]]
  text_line_gap <- layout[["grand_total"]] * config[["text_line_gap_frac"]]

  sr <- layout[["source_rects"]]
  cr <- layout[["category_rects"]]
  cd <- layout[["category_detail"]]

  ggplot() +
    geom_polygon(
      data = layout[["ribbons"]],
      aes(x = x, y = y, group = group, fill = source),
      color = "white", linewidth = 0.15, alpha = 0.85
    ) +
    scale_fill_manual(values = layout[["source_colors"]],
                      breaks = names(layout[["source_colors"]]), name = NULL) +
    geom_rect(
      data = sr,
      aes(xmin = layout[["x_source"]], xmax = layout[["x_source_edge"]],
          ymin = ymin, ymax = ymax),
      fill = sr[["fill"]], color = "white", linewidth = 0.4
    ) +
    geom_text(
      data = sr,
      aes(x = layout[["source_label_x"]], y = (ymin + ymax) / 2 + text_line_gap / 2,
          label = label),
      hjust = 1, size = name_size, family = annotation_font, color = sr[["fill"]]
    ) +
    geom_text(
      data = sr,
      aes(x = layout[["source_label_x"]], y = (ymin + ymax) / 2 - text_line_gap / 2,
          label = paste0(mgd(total), " mgd")),
      hjust = 1, size = name_size, family = annotation_font, color = sr[["fill"]]
    ) +
    geom_rect(
      data = cd,
      aes(xmin = layout[["detail_bar_x0"]], xmax = layout[["detail_bar_x1"]],
          ymin = ymin, ymax = ymax, fill = source),
      color = "white", linewidth = 0.3, show.legend = FALSE
    ) +
    geom_text(
      data = cd,
      aes(x = layout[["detail_value_x"]], y = (ymin + ymax) / 2,
          label = paste0(mgd(value), " mgd")),
      hjust = 1, size = detail_size, family = annotation_font,
      color = unname(layout[["source_colors"]][cd[["source"]]])
    ) +
    geom_text(
      data = cr,
      aes(x = layout[["category_label_x"]], y = (ymin + ymax) / 2 + text_line_gap / 2,
          label = label),
      hjust = 0, size = name_size, family = annotation_font
    ) +
    geom_text(
      data = cr,
      aes(x = layout[["category_label_x"]], y = (ymin + ymax) / 2 - text_line_gap / 2,
          label = paste0(mgd(total), " mgd")),
      hjust = 0, size = name_size, family = annotation_font
    ) +
    coord_cartesian(clip = "off") +
    scale_x_continuous(expand = expansion(
      mult = c(config[["x_expand_left"]], config[["x_expand_right"]])
    )) +
    theme_void() +
    theme(legend.position = "none")
}

#' Build a top-to-bottom Sankey ggplot from `build_sankey_layout()`'s output
#'
#' Sources across the top, categories along the bottom (largest left). Each
#' category gets its sw/gw split (% of category) above its mini bar and its
#' share of the total below; names are left off for icons added later.
#'
#' @inheritParams build_sankey_plot
#'
#' @return ggplot
#'
build_sankey_vertical_plot <- function(layout, config) {

  mgd <- function(x) format(round(x), big.mark = ",", trim = TRUE)
  # whole percents, one decimal under 1%
  pct <- function(x) ifelse(x >= 0.01, paste0(round(100 * x), "%"), 
                            paste0(round(100 * x, 1), "%"))
  annotation_font <- config[["annotation_font"]]

  sr <- layout[["source_rects"]]
  cr <- layout[["category_rects"]]
  cd <- layout[["category_detail"]]

  # within-category sw/gw shares
  gap <- layout[["detail_bar_x0"]] - layout[["x_category_edge"]]
  split <- cd |>
    mutate(share = value / sum(value), .by = category) |>
    left_join(transmute(cr, category = label, x_mid = (ymin + ymax) / 2), by = "category") |>
    mutate(
      label = case_when(
        share < 0.01 ~ "<1%",
        # avoid "100%" next to a "<1%" sliver
        share > 0.99 & share < 1 ~ ">99%",
        TRUE ~ paste0(round(100 * share), "%")
      ),
      y = -(layout[["x_category_edge"]] + gap * if_else(source == "Surface water", 0.32, 0.68))
    )

  ggplot() +
    geom_polygon(
      data = layout[["ribbons"]],
      aes(x = -y, y = -x, group = group, fill = source),
      color = "white", linewidth = 0.15, alpha = 0.85
    ) +
    scale_fill_manual(values = layout[["source_colors"]], guide = "none") +
    scale_color_manual(values = layout[["source_colors"]], guide = "none") +
    geom_rect(
      data = sr,
      aes(xmin = -ymax, xmax = -ymin, ymin = -layout[["x_source_edge"]], ymax = -layout[["x_source"]]),
      fill = sr[["fill"]], color = "white", linewidth = 0.4
    ) +
    geom_text(
      data = sr,
      aes(x = -(ymin + ymax) / 2, y = -layout[["x_source"]] + 0.25,
          label = paste0(label, "\n", mgd(total), " mgd")),
      vjust = 0, lineheight = 0.95, size = config[["name_font_size"]],
      family = annotation_font, color = sr[["fill"]]
    ) +
    geom_text(
      data = split,
      aes(x = -x_mid, y = y, label = label, color = source),
      size = config[["detail_font_size"]], family = annotation_font
    ) +
    geom_rect(
      data = cd,
      aes(xmin = -ymax, xmax = -ymin, ymin = -layout[["detail_bar_x1"]],
          ymax = -layout[["detail_bar_x0"]], fill = source),
      color = "white", linewidth = 0.3
    ) +
    geom_text(
      data = cr,
      aes(x = -(ymin + ymax) / 2, y = -layout[["detail_bar_x1"]] - 0.12,
          label = pct(total / layout[["grand_total"]])),
      vjust = 1, size = config[["share_font_size"]], family = annotation_font
    ) +
    coord_cartesian(clip = "off") +
    scale_y_continuous(expand = expansion(
      mult = c(config[["x_expand_right"]], config[["x_expand_left"]])
    )) +
    scale_x_continuous(expand = expansion(mult = config[["stack_expand"]])) +
    theme_void()
}

#' Compose + save the full Sankey page
#'
#' Same cowplot/font conventions as `build_plot()` (plot_utils.R): canvas,
#' bold title with optional subtitle, bottom-left note. Size, text, alignment
#' and orientation (`config$vertical`) all come from `config`.
#'
#' @param flows tibble; category, source, value (`p2_sankey_flows_tbl`)
#' @param config tibble; `p0_sankey_config` (16:9) or `p0_sankey_social_config` (4:5, vertical)
#' @param out_file chr; output png path
#'
#' @return chr; `out_file`
#'
build_sankey_page <- function(flows, config, out_file) {
  plot_font <- config[["plot_font"]]
  title_font <- config[["title_font"]]
  annotation_font <- config[["annotation_font"]]

  system_fonts_installed <- systemfonts::system_fonts() |> pull(family)
  if (!plot_font %in% system_fonts_installed) {
    stop("You must install the Source Sans 3 font to your system. Download all variants from https://fonts.google.com/specimen/Source+Sans+3?query=source+sans")
  }
  font_hoist(plot_font, silent = TRUE)

  layout <- build_sankey_layout(flows, config)
  sankey_plot <- if (isTRUE(config[["vertical"]])) {
    build_sankey_vertical_plot(layout, config)
  } else {
    build_sankey_plot(layout, config)
  }

  plot_width <- config[["plot_width"]]
  plot_height <- config[["plot_height"]]
  plot_dpi <- config[["plot_dpi"]]
  margin_cowplot <- config[["margin_cowplot"]]

  canvas <- grid::rectGrob(
    x = 0, y = 0, width = plot_width, height = plot_height,
    gp = grid::gpar(fill = config[["background_color"]], alpha = 1,
                    col = config[["background_color"]])
  )

  # left-aligned titles start at the margin; centered ones at the middle
  title_hjust <- config[["title_hjust"]]
  title_x <- if (title_hjust == 0) margin_cowplot else 0.5

  # title with the subtitle on the line below
  title_layers <- list(
    draw_text(
      config[["title_text"]], x = title_x, y = config[["title_y"]],
      hjust = title_hjust, vjust = 1, family = title_font, color = config[["title_font_color"]],
      size = config[["title_font_size"]], lineheight = config[["title_lineheight"]]
    ),
    draw_text(
      config[["subtitle_text"]], x = title_x, y = config[["subtitle_y"]],
      hjust = title_hjust, vjust = 1, family = config[["subtitle_font"]],
      color = config[["title_font_color"]], size = config[["subtitle_font_size"]]
    )
  )

  p <- ggdraw(xlim = c(0, 1), ylim = c(0, 1)) +
    draw_grob(canvas, x = 0, y = 1, height = plot_height, width = plot_width,
              hjust = 0, vjust = 1) +
    title_layers +
    draw_plot(sankey_plot, x = config[["body_x"]], y = config[["body_y"]],
              width = config[["body_width"]], height = config[["body_height"]]) +
    draw_label(
      config[["map_note"]], x = margin_cowplot, y = margin_cowplot,
      hjust = 0, vjust = 0, fontfamily = annotation_font,
      color = config[["annotation_font_color"]], size = config[["note_font_size"]]
    )

  ggsave(out_file, p, width = plot_width, height = plot_height,
         dpi = plot_dpi, bg = "white")
  
  return(out_file)
}
