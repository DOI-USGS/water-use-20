source("3_visualize/src/plot_utils.R")
source("3_visualize/src/locator_map.R")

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
  ##### Average annual maps #####
  tar_target(
    p3_averaged_wu_map_pngs,
    build_plot(
      data_sf = p2_averaged_wu_sf,
      data_config_tbl = p0_data_config_tbl,
      viz_config_tbl = p0_viz_config_tbl,
      date_range = p2_wu_date_ranges,
      plotting_config_tbl = p0_averaged_wu_map_config_tbl,
      conus_sf = p2_conus_sf,
      inner_borders_sf = p2_conus_borders_sf,
      usgs_logo_png = p0_usgs_logo_png,
      locator_map_png = p3_conus_locator_png,
      outfile_template = "3_visualize/out/%s_average_%s.png"
    ),
    pattern = map(p0_data_config_tbl, p0_viz_config_tbl, p2_wu_date_ranges),
    format = "file"
  )
)