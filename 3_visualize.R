source("3_visualize/src/plot_utils.R")
source("3_visualize/src/locator_map.R")
source("3_visualize/src/sankey_utils.R")
source("3_visualize/src/timeseries_utils.R")
source("3_visualize/src/social_utils.R")

p3_targets <- list(
  ##### Conus locator map #####
  tar_target(
    p3_conus_locator_png,
    extent_locator_map(
      # Full map scene
      in_map = p2_conus_states_sf,
      # Countries of interest to map
      add_sf = p2_conus_states_sf,
      # Fix drawing across the date line
      shift_longitude = TRUE,
      # 30 degree graticules
      graticules = 30,
      # Bounding boxes
      add_sf_ext = TRUE,
      buffer_m_add_sf = 130000,
      # ggsave params
      plot_width = 4,
      plot_height = 4,
      plot_bkgd = "white",
      plot_dpi = 300,
      out_file = "3_visualize/out/locator_map.png",
      # aes for states of interest
      fill = "gray20",
      color = "gray20",
      linewidth = 0.2
    ),
    format = "file"
  ),
  ##### OCONUS locator map (CONUS + AK + HI highlighted) #####
  # Used for sectors flagged include_oconus; true-position states (not shifted)
  # so the globe shows AK/HI where they really are, each with its own extent box
  tar_target(
    p3_oconus_locator_png,
    {
      states_geo <- tigris::states(cb = TRUE, resolution = "20m") |>
        filter(STUSPS %in% state.abb)
      conus_geo <- filter(states_geo, !STUSPS %in% c("AK", "HI")) 
      # same as the CONUS locator, but highlight + box CONUS, AK, and HI
      extent_locator_map(
        in_map = conus_geo,
        add_sf = list(
          conus_geo,
          filter(states_geo, STUSPS == "AK"),
          filter(states_geo, STUSPS == "HI")
        ),
        shift_longitude = TRUE,
        graticules = 30,
        add_sf_ext = TRUE,
        buffer_m_add_sf = 130000,
        plot_width = 4,
        plot_height = 4,
        plot_bkgd = "white",
        plot_dpi = 300,
        out_file = "3_visualize/out/locator_map_oconus.png",
        fill = "gray20",
        color = "gray20",
        linewidth = 0.2
      )
    },
    format = "file"
  ),
  ##### Average annual maps #####
  tar_target(
    p3_averaged_wu_map_pngs,
    {
      # sectors flagged include_oconus use the AK/HI-shifted layers
      use_oconus <- isTRUE(p0_data_config_tbl[["include_oconus"]])
      build_plot(
        data_sf = if (use_oconus) p2_averaged_wu_oconus_sf else p2_averaged_wu_sf,
        data_config_tbl = p0_data_config_tbl,
        viz_config_tbl = p0_viz_config_tbl,
        date_range = p2_wu_date_ranges,
        plotting_config_tbl = p0_averaged_wu_map_config_tbl,
        conus_sf = if (use_oconus) p2_oconus_sf else p2_conus_sf,
        inner_borders_sf = if (use_oconus) p2_oconus_borders_sf else p2_conus_borders_sf,
        usgs_logo_png = p0_usgs_logo_png,
        locator_map_png = if (use_oconus) p3_oconus_locator_png else p3_conus_locator_png,
        outfile_template = "3_visualize/out/%s_average_%s.png",
        oconus_map_y_bump = p0_oconus_map_y_bump,
        avg_2020 = FALSE
      )
    },
    pattern = map(p0_data_config_tbl, p0_viz_config_tbl, p2_wu_date_ranges),
    format = "file"
  ),
  ##### Calendar-year-2020 maps (avg_2020 = TRUE) #####
  # Second map per variable for the sectors configured with a multi-year
  # average, narrowed to calendar year 2020.
  tar_target(
    p3_averaged_wu_map_2020_pngs,
    build_plot(
      data_sf = p2_averaged_wu_sf_2020,
      data_config_tbl = p0_avg_2020_config_tbl,
      viz_config_tbl = p0_avg_2020_viz_config_tbl,
      date_range = p2_wu_date_ranges_2020,
      plotting_config_tbl = p0_averaged_wu_map_config_tbl,
      conus_sf = p2_conus_sf,
      inner_borders_sf = p2_conus_borders_sf,
      usgs_logo_png = p0_usgs_logo_png,
      locator_map_png = p3_conus_locator_png,
      outfile_template = "3_visualize/out/%s_average_%s.png",
      oconus_map_y_bump = p0_oconus_map_y_bump,
      avg_2020 = TRUE
    ),
    pattern = map(p0_avg_2020_config_tbl, p0_avg_2020_viz_config_tbl,
                  p2_wu_date_ranges_2020),
    format = "file"
  ),
  ##### Aquaculture map (annual, state-level; AK + HI insets) #####
  tar_target(
    p3_aquaculture_map_png,
    build_plot(
      data_sf = p2_aquaculture_state_sf,
      data_config_tbl = p0_aquaculture_config,
      viz_config_tbl = p0_aquaculture_config,
      date_range = tibble::tibble(
        start_ym = stringr::str_glue("{p0_aquaculture_config[['map_start_year']]}-01"),
        end_ym = stringr::str_glue("{p0_aquaculture_config[['map_start_year']]}-12")),
      plotting_config_tbl = p0_averaged_wu_map_config_tbl,
      conus_sf = p2_oconus_sf,
      inner_borders_sf = p2_oconus_borders_sf,
      usgs_logo_png = p0_usgs_logo_png,
      locator_map_png = p3_oconus_locator_png,
      outfile_template = "3_visualize/out/%s_%s.png",
      oconus_map_y_bump = p0_oconus_map_y_bump,
      avg_2020 = FALSE
    ),
    format = "file"
  ),
  ##### 2020 Total Water Use map (summed across categories; AK + HI insets) #####
  tar_target(
    p3_total_wu_map_png,
    build_plot(
      data_sf = p2_total_wu_oconus_sf,
      data_config_tbl = p0_total_wu_config,
      viz_config_tbl = p0_total_wu_config,
      date_range = tibble::tibble(start_ym = "2020-01", end_ym = "2020-12"),
      plotting_config_tbl = p0_total_wu_map_config_tbl,
      conus_sf = p2_oconus_sf,
      inner_borders_sf = p2_oconus_borders_sf,
      usgs_logo_png = p0_usgs_logo_png,
      locator_map_png = p3_oconus_locator_png,
      outfile_template = "3_visualize/out/%s_%s.png",
      oconus_map_y_bump = p0_oconus_map_y_bump,
      avg_2020 = FALSE,
      title_x_offset = -0.01
    ),
    format = "file"
  ),
  ##### 2020 Total Water Use maps by source/salinity (AK + HI insets) #####
  tar_target(
    p3_total_wu_split_map_pngs,
    build_plot(
      data_sf = p2_total_wu_split_oconus_sf,
      data_config_tbl = p0_total_wu_split_config,
      viz_config_tbl = p0_total_wu_split_config,
      date_range = tibble::tibble(start_ym = "2020-01", end_ym = "2020-12"),
      plotting_config_tbl = p0_total_wu_map_config_tbl,
      conus_sf = p2_oconus_sf,
      inner_borders_sf = p2_oconus_borders_sf,
      usgs_logo_png = p0_usgs_logo_png,
      locator_map_png = p3_oconus_locator_png,
      outfile_template = "3_visualize/out/%s_%s.png",
      oconus_map_y_bump = p0_oconus_map_y_bump,
      avg_2020 = FALSE,
      title_x_offset = -0.01
    ),
    pattern = map(p0_total_wu_split_config, p2_total_wu_split_oconus_sf),
    format = "file"
  ),
  ##### Source/use Sankey (2020, blended across categories) #####
  tar_target(
    p3_sankey_source_use_png,
    build_sankey_page(
      flows = p2_sankey_flows_tbl,
      config = p0_sankey_config,
      out_file = "3_visualize/out/sankey_source_use_2020.png"
    ),
    format = "file"
  ),
  ##### Water use time series, 1985-2020 #####
  # One chart per category, stacked by source in that category's colors
  tar_target(
    p3_timeseries_category_pngs,
    build_timeseries_page(
      data = dplyr::filter(p2_timeseries_tbl, category == p2_timeseries_categories),
      fill_col = "source",
      fill_colors = c(
        "Surface water" = p0_timeseries_config[["category_colors"]][[1]][[p2_timeseries_categories]],
        "Groundwater" = p0_timeseries_config[["category_gw_colors"]][[1]][[p2_timeseries_categories]]
      ),
      title = stringr::str_glue("{p2_timeseries_categories} withdrawals, 1985–2020"),
      config = p0_timeseries_config,
      out_file = stringr::str_glue(
        "3_visualize/out/timeseries_{gsub(' ', '_', tolower(p2_timeseries_categories))}_1985_2020.png"
      ),
      # category-specific note if set, else the default
      note = dplyr::coalesce(
        p0_timeseries_config[["category_notes"]][[1]][p2_timeseries_categories],
        p0_timeseries_config[["map_note"]]
      )
    ),
    pattern = map(p2_timeseries_categories),
    format = "file"
  ),
  # Total, stacked by category
  tar_target(
    p3_timeseries_total_png,
    build_timeseries_page(
      data = p2_timeseries_tbl,
      fill_col = "category",
      fill_colors = p0_timeseries_config[["total_colors"]][[1]],
      title = "Total water use withdrawals, 1985–2020",
      config = p0_timeseries_config,
      out_file = "3_visualize/out/timeseries_total_1985_2020.png"
    ),
    format = "file"
  ),
  # Groundwater, stacked by salinity
  tar_target(
    p3_timeseries_gw_salinity_png,
    build_timeseries_page(
      data = p2_timeseries_gw_salinity_tbl,
      fill_col = "salinity",
      fill_colors = p0_timeseries_config[["salinity_colors"]][[1]],
      title = "Groundwater withdrawals, 1985–2020",
      config = p0_timeseries_config,
      out_file = "3_visualize/out/timeseries_groundwater_salinity_1985_2020.png"
    ),
    format = "file"
  ),
  ##### Social media layouts (4:5, map + time series) #####
  tar_target(
    p3_social_pngs,
    build_social_page(
      map = social_map(
        layout = p0_social_layouts_tbl,
        data_layers = list(
          conus = p2_averaged_wu_sf,
          conus_2020 = p2_averaged_wu_sf_2020,
          oconus = p2_averaged_wu_oconus_sf,
          aquaculture = p2_aquaculture_state_sf,
          total = p2_total_wu_oconus_sf,
          total_split = setNames(p2_total_wu_split_oconus_sf, p0_total_wu_split_config[["var"]])
        ),
        land_layers = list(
          conus = list(land = p2_conus_sf, borders = p2_conus_borders_sf),
          oconus = list(land = p2_oconus_sf, borders = p2_oconus_borders_sf)
        ),
        viz_tbl = p0_social_viz_tbl,
        border_scale = p0_social_config[["border_scale"]]
      ),
      chart = social_chart(
        layout = p0_social_layouts_tbl,
        ts_layers = list(
          category = p2_timeseries_tbl,
          "Groundwater" = p2_timeseries_gw_salinity_tbl,
          "Surface water" = p2_timeseries_sw_salinity_tbl
        ),
        ts_config = p0_timeseries_config,
        config = p0_social_config
      ),
      layout = p0_social_layouts_tbl,
      config = p0_social_config,
      out_file = stringr::str_glue("3_visualize/out/social_{p0_social_layouts_tbl[['id']]}.png")
    ),
    pattern = map(p0_social_layouts_tbl),
    format = "file"
  )
)