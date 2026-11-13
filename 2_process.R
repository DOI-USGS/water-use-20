source("2_process/src/spatial_utils.R")
source("2_process/src/dom_data_utils.R")
source("2_process/src/data_utils.R")
source("2_process/src/sankey_data_utils.R")
source("2_process/src/timeseries_data_utils.R")

p2_targets <- list(
  ##### Spatial data processing #####
  
  ###### CONUS states and borders ######
  tar_target(
    p2_conus_states_sf,
    tigris::states(cb = T, resolution = "20m") |>
      dplyr::filter(STUSPS %in% state.abb[! state.abb %in% c("AK", "HI")]) |>
      sf::st_transform(crs = p0_conus_proj)
  ),
  tar_target(
    p2_conus_sf,
    sf::st_union(p2_conus_states_sf)
  ),
  tar_target(
    p2_conus_borders_sf,
    rmapshaper::ms_innerlines(p2_conus_states_sf)
  ),
  
  ###### HUC12s ######
  # https://code.usgs.gov/wma/NWC/nmwa-static-maps/-/blob/64ed0c2abb726f6618cd4de96c6dc11fd202b802/src/spatial_utils.R
  # HUCs
  # Requires system installation of mapshaper
  # https://github.com/mbloch/mapshaper
  tar_target(
    p2_huc12_conus_simp_shp,
    {
      huc12_conus_simp_shp <- "2_process/out/huc12_simp.shp"
      system(sprintf("mapshaper %s -simplify 3%% -o  %s", 
                     p1_huc12_conus_shp,
                     huc12_conus_simp_shp))
      return(huc12_conus_simp_shp)
    },
    format = "file"
  ),
  tar_target(
    p2_huc12_conus_clip_shp,
    clip_to_bounding_poly(
      shp_to_clip = p2_huc12_conus_simp_shp, 
      bounding_poly_sf = p2_conus_sf, 
      proj = p0_conus_proj, 
      out_file = "2_process/out/huc12_simp_clip.shp"
    ),
    format = "file"
  ),
  
  ##### Water use data processing #####
  ###### Domestic water use ######
  tar_target(
    p2_dom_io_csvs,
    {
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == p1_raw_dom_vars)
      munge_dom_wu_data(
        in_csv = p1_dom_csvs,
        var = p1_raw_dom_vars,
        data_config_tbl = data_config_tbl,
        out_dir = data_config_tbl[["data_file_out_dir"]],
        out_file = data_config_tbl[["data_file_out_name"]]
      )
    },
    pattern = map(p1_raw_dom_vars, p1_dom_csvs),
    format = "file"
  ),
  tar_target(
    p2_dom_tot_csv,
    {
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(grepl("dom", var) & is.na(data_file_in_name))
      aggregate_dom_wu_data(
        in_csvs = p2_dom_io_csvs,
        out_dir = data_config_tbl[["data_file_out_dir"]],
        out_file = data_config_tbl[["data_file_out_name"]]
      )
    },
    format = "file"
  ),

  ###### Industrial, livestock & mining water use ######
  tar_target(
    p2_industrial_csv,
    {
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == "indwdtot")
      munge_sb_monthly_wu_data(
        in_csv = p1_industrial_csv,
        year = data_config_tbl[["map_start_year"]],
        out_dir = data_config_tbl[["data_file_out_dir"]],
        out_file = data_config_tbl[["data_file_out_name"]]
      )
    },
    format = "file"
  ),
  tar_target(
    p2_livestock_csv,
    {
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == "lswdtot")
      munge_sb_monthly_wu_data(
        in_csv = p1_livestock_csv,
        year = data_config_tbl[["map_start_year"]],
        out_dir = data_config_tbl[["data_file_out_dir"]],
        out_file = data_config_tbl[["data_file_out_name"]]
      )
    },
    format = "file"
  ),

  tar_target(
    p2_mining_csv,
    {
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == "miwdtot")
      munge_sb_monthly_wu_data(
        in_csv = p1_mining_csv,
        year = data_config_tbl[["map_start_year"]],
        out_dir = data_config_tbl[["data_file_out_dir"]],
        out_file = data_config_tbl[["data_file_out_name"]]
      )
    },
    format = "file"
  ),

  ###### Aggregate water use data ######
  # All wu data csvs
  tar_target(
    p2_wu_data_csvs,
    {
      # Make sure processing/fetch targets have completed
      p2_dom_io_csvs
      p2_dom_tot_csv
      p1_irrigation_csvs
      p1_public_supply_csvs
      p1_thermoelectric_csvs
      p2_industrial_csv
      p2_livestock_csv
      p2_mining_csv

      # Track all cleaned files
      file.path(p0_data_config_tbl[["data_file_out_dir"]], 
                p0_data_config_tbl[["data_file_out_name"]])
    },
    pattern = map(p0_data_config_tbl),
    format = "file"
  ),
  tar_target(
    p2_averaged_wu,
    average_wu_data(
      filepath = p2_wu_data_csvs,
      years = p0_data_config_tbl[["map_start_year"]]:p0_data_config_tbl[["map_end_year"]],
      var = p0_data_config_tbl[["var"]],
      avg_2020 = FALSE),
    pattern = map(p2_wu_data_csvs, p0_data_config_tbl),
    packages = "tidytable"
    ),
  tar_target(
    p2_averaged_wu_wide,
    # pivot wider for easier join to spatial data
    p2_averaged_wu |>
      pivot_wider(id_cols = HUC, 
                  names_from = var, 
                  values_from = mean_value),
    packages = "tidytable"
    ),
  tar_target(
    p2_averaged_wu_sf,
    sf::read_sf(p2_huc12_conus_clip_shp) |>
      dplyr::left_join(p2_averaged_wu_wide)
  ),

  ###### OCONUS (AK + HI) map layers ######
  # Shifted CONUS+AK+HI layers for sectors with include_oconus = TRUE (livestock)
  tar_target(
    p2_oconus_states_sf,
    {
      states_sf <- tigris::states(cb = T, resolution = "20m") |>
        dplyr::filter(STUSPS %in% state.abb) |>
        tigris::shift_geometry(preserve_area = FALSE)
      # lift AK + HI toward CONUS, then nudge just Alaska up a bit more
      states_sf <- lift_oconus_insets(states_sf, states_sf[["STUSPS"]] %in% c("AK", "HI"),
                                      frac = p0_oconus_lift_frac)
      lift_oconus_insets(states_sf, states_sf[["STUSPS"]] == "AK",
                         frac = p0_alaska_lift_frac)
    }
  ),
  tar_target(
    p2_oconus_sf,
    sf::st_union(p2_oconus_states_sf)
  ),
  tar_target(
    p2_oconus_borders_sf,
    rmapshaper::ms_innerlines(p2_oconus_states_sf)
  ),
  # Simplified HUC12s including OCONUS
  tar_target(
    p2_huc12_oconus_simp_shp,
    {
      oconus_simp_shp <- "2_process/out/huc12_oconus_simp.shp"
      system(sprintf("mapshaper %s -simplify 3%% -o %s",
                     p1_huc12_shp, oconus_simp_shp))
      return(oconus_simp_shp)
    },
    format = "file"
  ),
  # HUC12 data joined, then AK/HI shifted below CONUS. 
  # PR/Pacific (regions 21/22) are dropped - no data available
  # HUC12 data joined, then AK/HI shifted below CONUS and clipped to the coast
  tar_target(
    p2_averaged_wu_oconus_sf,
    build_oconus_wu_sf(
      huc12_shp = p2_huc12_oconus_simp_shp,
      averaged_wide = p2_averaged_wu_wide,
      land_sf = p2_oconus_sf,
      oconus_lift_frac = p0_oconus_lift_frac,
      alaska_lift_frac = p0_alaska_lift_frac
    )
  ),
  # Aquaculture (state-level)
  tar_target(
    p2_aquaculture_state_sf,
    build_aquaculture_state_sf(
      in_csv = p1_aquaculture_csv,
      states_sf = p2_oconus_states_sf,
      value_col = p0_aquaculture_config[["value_col"]],
      var = p0_aquaculture_config[["var"]]
    )
  ),
  # Aquaculture: per-state summary table
  tar_target(
    p2_aquaculture_summary_csv,
    summarize_aquaculture_by_state(
      in_csv = p1_aquaculture_csv,
      config = p0_aquaculture_config,
      out_dir = p0_processed_wu_data_dir
    ),
    format = "file"
  ),
  # Aquaculture: text summary
  tar_target(
    p2_aquaculture_summary_txt,
    build_aquaculture_summary_text(
      in_csv = p1_aquaculture_csv,
      config = p0_aquaculture_config,
      out_dir = p0_processed_wu_data_dir
    ),
    format = "file"
  ),
  # Actual month range averaged into each map
  tar_target(
    p2_wu_date_ranges,
    wu_date_range(p2_wu_data_csvs,
                  p0_data_config_tbl[["map_start_year"]]:p0_data_config_tbl[["map_end_year"]],
                  avg_2020 = FALSE),
    pattern = map(p2_wu_data_csvs, p0_data_config_tbl)
  ),

  ###### Summary csvs ######
  # HUC12 -> IWAAS region crosswalk, read once for the summaries
  tar_target(
    p2_huc12_crosswalk,
    readr::read_csv(p1_crosswalk_csv, col_types = readr::cols(HUC12 = "c")) |>
      select(HUC12, Region, Region_nam, AggRegion, AggRegion_nam)
  ),
  # One {var}_by_region.csv per variable
  tar_target(
    p2_wu_region_summary_csv,
    summarize_by_region(
      averaged = p2_averaged_wu,
      data_config_tbl = p0_data_config_tbl,
      crosswalk = p2_huc12_crosswalk,
      out_dir = p0_processed_wu_data_dir,
      avg_2020 = FALSE
    ),
    pattern = map(p2_averaged_wu, p0_data_config_tbl),
    format = "file"
  ),
  # Plain-text stats summary, one branch per category
  tar_target(
    p2_wu_categories,
    unique(na.omit(p0_data_config_tbl[["wu_cat"]]))
  ),
  tar_target(
    p2_wu_summary_txt,
    {
      p2_wu_data_csvs
      build_wu_summary_text(cat = p2_wu_categories,
                            averaged = p2_averaged_wu,
                            crosswalk= p2_huc12_crosswalk,
                            data_config_tbl = p0_data_config_tbl,
                            out_dir= p0_processed_wu_data_dir,
                            avg_2020 = FALSE)
    },
    pattern = map(p2_wu_categories),
    format = "file"
  ),

  ##### Calendar-year-2020 variants (avg_2020 = TRUE) #####
  # Second set of maps and summaries for the sectors configured with a
  # multi-year average
  tar_target(
    p2_wu_data_csvs_2020,
    {
      # Make sure the fetch targets have completed
      p1_irrigation_csvs
      p1_public_supply_csvs
      p1_thermoelectric_csvs

      file.path(p0_avg_2020_config_tbl[["data_file_out_dir"]],
                p0_avg_2020_config_tbl[["data_file_out_name"]])
    },
    pattern = map(p0_avg_2020_config_tbl),
    format = "file"
  ),
  tar_target(
    p2_averaged_wu_2020,
    average_wu_data(
      filepath = p2_wu_data_csvs_2020,
      years = p0_avg_2020_config_tbl[["map_start_year"]]:
        p0_avg_2020_config_tbl[["map_end_year"]],
      var = p0_avg_2020_config_tbl[["var"]],
      avg_2020 = TRUE),
    pattern = map(p2_wu_data_csvs_2020, p0_avg_2020_config_tbl),
    packages = "tidytable"
  ),
  tar_target(
    p2_averaged_wu_wide_2020,
    p2_averaged_wu_2020 |>
      pivot_wider(id_cols = HUC,
                  names_from = var,
                  values_from = mean_value),
    packages = "tidytable"
  ),
  tar_target(
    p2_averaged_wu_sf_2020,
    sf::read_sf(p2_huc12_conus_clip_shp) |>
      dplyr::left_join(p2_averaged_wu_wide_2020)
  ),
  tar_target(
    p2_wu_date_ranges_2020,
    wu_date_range(p2_wu_data_csvs_2020,
                  p0_avg_2020_config_tbl[["map_start_year"]]:
                    p0_avg_2020_config_tbl[["map_end_year"]],
                  avg_2020 = TRUE),
    pattern = map(p2_wu_data_csvs_2020, p0_avg_2020_config_tbl)
  ),
  # One {var}_by_region_2020.csv per variable
  tar_target(
    p2_wu_region_summary_csv_2020,
    summarize_by_region(
      averaged = p2_averaged_wu_2020,
      data_config_tbl = p0_avg_2020_config_tbl,
      crosswalk = p2_huc12_crosswalk,
      out_dir = p0_processed_wu_data_dir,
      avg_2020 = TRUE
    ),
    pattern = map(p2_averaged_wu_2020, p0_avg_2020_config_tbl),
    format = "file"
  ),
  tar_target(
    p2_wu_categories_2020,
    unique(na.omit(p0_avg_2020_config_tbl[["wu_cat"]]))
  ),
  tar_target(
    p2_wu_summary_txt_2020,
    {
      p2_wu_data_csvs_2020
      build_wu_summary_text(cat = p2_wu_categories_2020,
                            averaged = p2_averaged_wu_2020,
                            crosswalk = p2_huc12_crosswalk,
                            data_config_tbl = p0_avg_2020_config_tbl,
                            out_dir = p0_processed_wu_data_dir,
                            avg_2020 = TRUE)
    },
    pattern = map(p2_wu_categories_2020),
    format = "file"
  ),

  ##### 2020 Total Water Use (summed across categories, excl. aquaculture) #####
  tar_target(
    p2_total_wu_wide,
    build_total_wu_wide(
      averaged_wide = p2_averaged_wu_wide,
      averaged_wide_2020 = p2_averaged_wu_wide_2020,
      vars_tbl = p0_total_wu_vars_tbl,
      total_var = p0_total_wu_config[["var"]]
    )
  ),
  tar_target(
    p2_total_wu_oconus_sf,
    build_oconus_wu_sf(
      huc12_shp = p2_huc12_oconus_simp_shp,
      averaged_wide = p2_total_wu_wide,
      land_sf = p2_oconus_sf,
      oconus_lift_frac = p0_oconus_lift_frac,
      alaska_lift_frac = p0_alaska_lift_frac
    )
  ),
  tar_target(
    p2_total_wu_region_summary_csv,
    summarize_by_region(
      averaged = p2_total_wu_wide |>
        dplyr::rename(mean_value = dplyr::all_of(p0_total_wu_config[["var"]])),
      data_config_tbl = p0_total_wu_config,
      crosswalk = p2_huc12_crosswalk,
      out_dir = p0_processed_wu_data_dir,
      avg_2020 = FALSE
    ),
    format = "file"
  ),
  tar_target(
    p2_total_wu_summary_txt,
    build_total_wu_summary_text(
      total_wide = p2_total_wu_wide,
      crosswalk = p2_huc12_crosswalk,
      config = p0_total_wu_config,
      out_dir = p0_processed_wu_data_dir
    ),
    format = "file"
  ),

  ##### 2020 Total Water Use by source/salinity (one branch per map) #####
  # list iteration: each branch has a differently named value column
  tar_target(
    p2_total_wu_split_wide,
    build_total_wu_split_wide(
      components = p0_total_wu_components_config |>
        filter(var == p0_total_wu_split_config[["var"]]),
      averaged_wide = p2_averaged_wu_wide,
      averaged_wide_2020 = p2_averaged_wu_wide_2020,
      raw_csvs = list(
        industrial_sw_csv = p1_industrial_sw_csv,
        industrial_gw_csv = p1_industrial_gw_csv,
        mining_sw_tot_csv = p1_mining_sw_tot_csv,
        mining_gw_tot_csv = p1_mining_gw_tot_csv,
        mining_fr_tot_csv = p1_mining_fr_tot_csv,
        mining_sal_tot_csv = p1_mining_sal_tot_csv,
        livestock_sw_csv = p1_livestock_sw_csv,
        livestock_gw_csv = p1_livestock_gw_csv
      )
    ),
    pattern = map(p0_total_wu_split_config),
    iteration = "list"
  ),
  tar_target(
    p2_total_wu_split_oconus_sf,
    build_oconus_wu_sf(
      huc12_shp = p2_huc12_oconus_simp_shp,
      averaged_wide = p2_total_wu_split_wide,
      land_sf = p2_oconus_sf,
      oconus_lift_frac = p0_oconus_lift_frac,
      alaska_lift_frac = p0_alaska_lift_frac
    ),
    pattern = map(p2_total_wu_split_wide),
    iteration = "list"
  ),
  tar_target(
    p2_total_wu_split_region_summary_csv,
    summarize_by_region(
      averaged = p2_total_wu_split_wide |>
        dplyr::rename(mean_value = dplyr::all_of(p0_total_wu_split_config[["var"]])),
      data_config_tbl = p0_total_wu_split_config,
      crosswalk = p2_huc12_crosswalk,
      out_dir = p0_processed_wu_data_dir,
      avg_2020 = FALSE
    ),
    pattern = map(p2_total_wu_split_wide, p0_total_wu_split_config),
    format = "file"
  ),
  tar_target(
    p2_total_wu_split_summary_txt,
    build_total_wu_summary_text(
      total_wide = p2_total_wu_split_wide,
      crosswalk = p2_huc12_crosswalk,
      config = p0_total_wu_split_config,
      out_dir = p0_processed_wu_data_dir
    ),
    pattern = map(p2_total_wu_split_wide, p0_total_wu_split_config),
    format = "file"
  ),

  ##### Source/use Sankey 2020 #####
  tar_target(
    p2_sankey_flows_tbl,
    build_sankey_flows(
      flows_config = p0_sankey_flows_config,
      averaged_wide = p2_averaged_wu_wide,
      averaged_wide_2020 = p2_averaged_wu_wide_2020,
      raw_csvs = list(
        industrial_gw_csv = p1_industrial_gw_csv,
        industrial_sw_csv = p1_industrial_sw_csv,
        mining_gw_tot_csv = p1_mining_gw_tot_csv,
        mining_sw_tot_csv = p1_mining_sw_tot_csv,
        livestock_gw_csv = p1_livestock_gw_csv,
        livestock_sw_csv = p1_livestock_sw_csv,
        aquaculture_csv = p1_aquaculture_csv
      )
    )
  ),

  ##### Water use time series, 1985-2020 #####
  # 2020 flows for the time series: lower 48 only, matching its 1985-2015 states
  tar_target(
    p2_timeseries_flows_2020_tbl,
    build_sankey_flows(
      flows_config = p0_sankey_flows_config,
      averaged_wide = p2_averaged_wu_wide,
      averaged_wide_2020 = p2_averaged_wu_wide_2020,
      raw_csvs = list(
        industrial_gw_csv = p1_industrial_gw_csv,
        industrial_sw_csv = p1_industrial_sw_csv,
        mining_gw_tot_csv = p1_mining_gw_tot_csv,
        mining_sw_tot_csv = p1_mining_sw_tot_csv,
        livestock_gw_csv = p1_livestock_gw_csv,
        livestock_sw_csv = p1_livestock_sw_csv,
        aquaculture_csv = p1_aquaculture_csv
      ),
      lower48_only = TRUE
    )
  ),
  # 1985-2015 USGS county files + 2020 Sankey flows, by category and source
  tar_target(
    p2_timeseries_tbl,
    build_wu_timeseries(
      historic = p1_historic_county_raw_df,
      codes_config = p0_timeseries_codes_config,
      flows_2020 = p2_timeseries_flows_2020_tbl,
      states = p0_timeseries_config[["states"]][[1]]
    )
  ),
  tar_target(
    p2_timeseries_csv,
    {
      out_file <- file.path(p0_processed_wu_data_dir, "wu_timeseries_1985_2020.csv")
      readr::write_csv(p2_timeseries_tbl, out_file)
      out_file
    },
    format = "file"
  ),
  tar_target(
    p2_timeseries_categories,
    unique(p2_timeseries_tbl[["category"]])
  ),
  # Per-chart data csv, one branch per category
  tar_target(
    p2_timeseries_category_csvs,
    write_timeseries_csv(
      data = filter(p2_timeseries_tbl, category == p2_timeseries_categories),
      fill_col = "source",
      out_file = file.path(p0_processed_wu_data_dir, stringr::str_glue(
        "timeseries_{gsub(' ', '_', tolower(p2_timeseries_categories))}_1985_2020.csv"))
    ),
    pattern = map(p2_timeseries_categories),
    format = "file"
  ),
  # Per-chart text summary, one branch per category
  tar_target(
    p2_timeseries_category_summary_txts,
    build_timeseries_summary_text(
      data = filter(p2_timeseries_tbl, category == p2_timeseries_categories),
      label = p2_timeseries_categories,
      fill_col = "source",
      years = p0_timeseries_config[["years"]][[1]],
      out_file = file.path(p0_processed_wu_data_dir, stringr::str_glue(
        "timeseries_{gsub(' ', '_', tolower(p2_timeseries_categories))}_summary.txt"))
    ),
    pattern = map(p2_timeseries_categories),
    format = "file"
  ),
  tar_target(
    p2_timeseries_total_csv,
    write_timeseries_csv(
      data = p2_timeseries_tbl,
      fill_col = "category",
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_total_1985_2020.csv")
    ),
    format = "file"
  ),
  tar_target(
    p2_timeseries_total_summary_txt,
    build_timeseries_summary_text(
      data = p2_timeseries_tbl,
      label = "Total",
      fill_col = "category",
      years = p0_timeseries_config[["years"]][[1]],
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_total_summary.txt")
    ),
    format = "file"
  ),
  # Groundwater by salinity, 1985-2020 (2020 saline = mining), lower 48
  tar_target(
    p2_timeseries_gw_salinity_tbl,
    build_salinity_timeseries(
      historic = p1_historic_county_raw_df,
      codes_config = p0_timeseries_codes_config,
      flows_2020 = p2_timeseries_flows_2020_tbl,
      water_source = "Groundwater",
      saline_2020 = sum_csv_col(p1_mining_gw_sal_csv, lower48_only = TRUE),
      states = p0_timeseries_config[["states"]][[1]]
    )
  ),
  # Surface water by salinity, 1985-2020 (2020 saline = thermoelectric + mining), lower 48
  tar_target(
    p2_timeseries_sw_salinity_tbl,
    build_salinity_timeseries(
      historic = p1_historic_county_raw_df,
      codes_config = p0_timeseries_codes_config,
      flows_2020 = p2_timeseries_flows_2020_tbl,
      water_source = "Surface water",
      saline_2020 = sum(p2_averaged_wu_wide_2020[["tewdssw"]], na.rm = TRUE) +
        sum_csv_col(p1_mining_sw_sal_csv, lower48_only = TRUE),
      states = p0_timeseries_config[["states"]][[1]]
    )
  ),
  # All 50 states + DC versions, for social charts whose maps include AK/HI
  tar_target(
    p2_timeseries_us_tbl,
    build_wu_timeseries(
      historic = p1_historic_county_raw_df,
      codes_config = p0_timeseries_codes_config,
      flows_2020 = p2_sankey_flows_tbl,
      states = p0_timeseries_config[["states_us"]][[1]]
    )
  ),
  tar_target(
    p2_timeseries_us_gw_salinity_tbl,
    build_salinity_timeseries(
      historic = p1_historic_county_raw_df,
      codes_config = p0_timeseries_codes_config,
      flows_2020 = p2_sankey_flows_tbl,
      water_source = "Groundwater",
      saline_2020 = sum_csv_col(p1_mining_gw_sal_csv),
      states = p0_timeseries_config[["states_us"]][[1]]
    )
  ),
  tar_target(
    p2_timeseries_us_sw_salinity_tbl,
    build_salinity_timeseries(
      historic = p1_historic_county_raw_df,
      codes_config = p0_timeseries_codes_config,
      flows_2020 = p2_sankey_flows_tbl,
      water_source = "Surface water",
      saline_2020 = sum(p2_averaged_wu_wide_2020[["tewdssw"]], na.rm = TRUE) +
        sum_csv_col(p1_mining_sw_sal_csv),
      states = p0_timeseries_config[["states_us"]][[1]]
    )
  ),
  tar_target(
    p2_timeseries_gw_salinity_csv,
    write_timeseries_csv(
      data = p2_timeseries_gw_salinity_tbl,
      fill_col = "salinity",
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_groundwater_salinity_1985_2020.csv")
    ),
    format = "file"
  ),
  tar_target(
    p2_timeseries_gw_salinity_summary_txt,
    build_timeseries_summary_text(
      data = p2_timeseries_gw_salinity_tbl,
      label = "Groundwater",
      fill_col = "salinity",
      years = p0_timeseries_config[["years"]][[1]],
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_groundwater_salinity_summary.txt")
    ),
    format = "file"
  ),
  # Total by salinity, 1985-2020: groundwater + surface water salinity tables
  # (2020 saline = thermoelectric + mining)
  tar_target(
    p2_timeseries_total_salinity_tbl,
    dplyr::bind_rows(p2_timeseries_gw_salinity_tbl, p2_timeseries_sw_salinity_tbl) |>
      dplyr::summarise(value = sum(value), .by = c(year, salinity)) |>
      dplyr::arrange(year, salinity)
  ),
  tar_target(
    p2_timeseries_total_salinity_csv,
    write_timeseries_csv(
      data = p2_timeseries_total_salinity_tbl,
      fill_col = "salinity",
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_total_salinity_1985_2020.csv")
    ),
    format = "file"
  ),
  tar_target(
    p2_timeseries_total_salinity_summary_txt,
    build_timeseries_summary_text(
      data = p2_timeseries_total_salinity_tbl,
      label = "Total",
      fill_col = "salinity",
      years = p0_timeseries_config[["years"]][[1]],
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_total_salinity_summary.txt")
    ),
    format = "file"
  ),
  # Total by source (groundwater vs surface water), 1985-2020
  tar_target(
    p2_timeseries_total_source_csv,
    write_timeseries_csv(
      data = p2_timeseries_tbl,
      fill_col = "source",
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_total_source_1985_2020.csv")
    ),
    format = "file"
  ),
  tar_target(
    p2_timeseries_total_source_summary_txt,
    build_timeseries_summary_text(
      data = p2_timeseries_tbl,
      label = "Total",
      fill_col = "source",
      years = p0_timeseries_config[["years"]][[1]],
      out_file = file.path(p0_processed_wu_data_dir, "timeseries_total_source_summary.txt")
    ),
    format = "file"
  )
)
