source("3_visualize/src/plot_utils.R")
source("3_visualize/src/locator_map.R")
source("3_visualize/src/sankey_utils.R")
source("3_visualize/src/timeseries_utils.R")
source("3_visualize/src/social_utils.R")
source("3_visualize/src/web_utils.R")
source("3_visualize/src/sync_to_s3.R")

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
      # dplyr:: keeps the sf class (tidytable::filter drops it)
      states_geo <- tigris::states(cb = TRUE, resolution = "20m") |>
        dplyr::filter(STUSPS %in% state.abb)
      conus_geo <- dplyr::filter(states_geo, !STUSPS %in% c("AK", "HI"))
      # same as the CONUS locator, but highlight + box CONUS, AK, and HI
      extent_locator_map(
        in_map = conus_geo,
        add_sf = list(
          conus_geo,
          dplyr::filter(states_geo, STUSPS == "AK"),
          dplyr::filter(states_geo, STUSPS == "HI")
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
      flows = p2_timeseries_flows_2020_tbl,
      config = p0_sankey_config,
      out_file = "3_visualize/out/sankey_source_use_2020.png"
    ),
    format = "file"
  ),
  # 4:5 social version, top-to-bottom, with space for category icons
  tar_target(
    p3_sankey_source_use_socials_png,
    build_sankey_page(
      flows = p2_timeseries_flows_2020_tbl,
      config = p0_sankey_social_config,
      out_file = "3_visualize/out/social_sankey_source_use_2020.png"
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
  # Total, stacked by salinity (fresh vs saline)
  tar_target(
    p3_timeseries_total_salinity_png,
    build_timeseries_page(
      data = p2_timeseries_total_salinity_tbl,
      fill_col = "salinity",
      fill_colors = p0_timeseries_config[["salinity_colors"]][[1]],
      title = "Total withdrawals by salinity, 1985–2020",
      config = p0_timeseries_config,
      out_file = "3_visualize/out/timeseries_total_salinity_1985_2020.png"
    ),
    format = "file"
  ),
  # Total, stacked by source (groundwater vs surface water)
  tar_target(
    p3_timeseries_total_source_png,
    build_timeseries_page(
      data = p2_timeseries_tbl,
      fill_col = "source",
      fill_colors = p0_timeseries_config[["source_colors"]][[1]],
      title = "Total withdrawals by source, 1985–2020",
      config = p0_timeseries_config,
      out_file = "3_visualize/out/timeseries_total_source_1985_2020.png"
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
        # lower 48 for lower-48 maps; all 50 states for maps with AK/HI
        ts_layers = list(
          lower48 = list(
            category = p2_timeseries_tbl,
            "Groundwater" = p2_timeseries_gw_salinity_tbl,
            "Surface water" = p2_timeseries_sw_salinity_tbl
          ),
          us = list(
            category = p2_timeseries_us_tbl,
            "Groundwater" = p2_timeseries_us_gw_salinity_tbl,
            "Surface water" = p2_timeseries_us_sw_salinity_tbl
          )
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
  ),
  ##### Website interactive map layers #####
  # Shared frame so the site can stack the category pngs + vector borders
  tar_target(
    p3_web_map_frame,
    web_map_frame(p2_oconus_sf, p0_web_map_config[["pad_frac"]])
  ),
  # CONUS-only + OCONUS land, both in the OCONUS frame
  tar_target(
    p3_web_land_layers,
    web_land_layers(p2_oconus_states_sf)
  ),
  # One map-only webp per category
  tar_target(
    p3_web_map_imgs,
    build_web_map_layer(
      layout = p0_web_layouts_tbl,
      data_layers = list(
        conus = p2_averaged_wu_sf,
        conus_2020 = p2_averaged_wu_sf_2020,
        oconus = p2_averaged_wu_oconus_sf,
        aquaculture = p2_aquaculture_state_sf
      ),
      land_layers = p3_web_land_layers,
      viz_tbl = p0_social_viz_tbl,
      frame = p3_web_map_frame,
      config = p0_web_map_config
    ),
    pattern = map(p0_web_layouts_tbl),
    format = "file"
  ),
  # Land outline + state borders, drawn over the pngs
  tar_target(
    p3_web_map_lines_geojson,
    write_web_map_lines(
      land_layers = p3_web_land_layers,
      states_sf = p2_oconus_states_sf,
      out_file = file.path(p0_web_map_config[["out_dir"]], "wu_map_lines.geojson")
    ),
    format = "file"
  ),
  # Hover shapes: hydrologic regions (most layers) and states (aquaculture)
  tar_target(
    p3_web_region_shapes_geojson,
    write_web_region_shapes(
      huc_sf = p2_averaged_wu_oconus_sf,
      crosswalk = p2_huc12_crosswalk,
      out_file = file.path(p0_web_map_config[["out_dir"]], "wu_map_regions.geojson")
    ),
    format = "file"
  ),
  tar_target(
    p3_web_state_shapes_geojson,
    write_web_state_shapes(
      states_sf = p2_oconus_states_sf,
      out_file = file.path(p0_web_map_config[["out_dir"]], "wu_map_states.geojson")
    ),
    format = "file"
  ),
  # Hover bar chart values, one list per layer
  tar_target(
    p3_web_layer_summaries,
    web_layer_summary(
      layout = p0_web_layouts_tbl,
      wide = p2_averaged_wu_wide,
      wide_2020 = p2_averaged_wu_wide_2020,
      aquaculture_sf = p2_aquaculture_state_sf,
      crosswalk = p2_huc12_crosswalk
    ),
    pattern = map(p0_web_layouts_tbl),
    iteration = "list"
  ),
  # Frame, layer files, legend styling and hover summaries for the site
  tar_target(
    p3_web_map_manifest_json,
    write_web_map_manifest(
      layouts = p0_web_layouts_tbl,
      imgs = p3_web_map_imgs,
      viz_tbl = p0_social_viz_tbl,
      frame = p3_web_map_frame,
      lines_file = p3_web_map_lines_geojson,
      summaries = p3_web_layer_summaries,
      shape_files = c(region = p3_web_region_shapes_geojson,
                      state = p3_web_state_shapes_geojson),
      config = p0_web_map_config,
      out_file = file.path(p0_web_map_config[["out_dir"]], "wu_map_manifest.json")
    ),
    format = "file"
  ),
  # National totals by category, 1985-2020, for the stacked/faceted bar chart
  tar_target(
    p3_web_timeseries_json,
    write_web_timeseries(
      ts_tbl = p2_timeseries_tbl,
      colors = p0_timeseries_config[["total_colors"]][[1]],
      out_file = file.path(p0_web_map_config[["out_dir"]], "wu_timeseries.json")
    ),
    format = "file"
  ),

  # Publish the web map assets to S3 (the site reads them from there, not the
  # bundle). Side-effecting prod write: skip = TRUE keeps it out of
  # a normal tar_make(); run it on purpose with
  #   skip = FALSE
  # after `aws sso login --profile <your-profile>` and setting AWS_PROFILE.
  # Depends on all 6 web-map targets so stale output can't be published.
  # Returns the public CloudFront URL base the site reads from.
  tarchetypes::tar_skip(
    p3_web_maps_s3,
    command = {
      list(
        p3_web_map_imgs, p3_web_map_lines_geojson, p3_web_region_shapes_geojson,
        p3_web_state_shapes_geojson, p3_web_map_manifest_json, p3_web_timeseries_json
      )
      sync_to_s3(
        "3_visualize/out/maps",
        "s3://water-visualizations-prod-website/visualizations/water-use-20/maps"
      )
      "https://dfi09q69oy2jm.cloudfront.net/visualizations/water-use-20/maps/"
    },
    skip = TRUE #switch to FALSE to run
  )
)