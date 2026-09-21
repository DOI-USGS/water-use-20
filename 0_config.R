# source("0_config/src/authentication_helpers.R")

########## Historical data
p0_sbitems_historic_tbl <- 
  tibble::tribble(
    ~year, ~sbitem,
    1985, "683e0ac1d4be0234870fcaf1",
    1990, "683e0ac1d4be0234870fcaf4",
    1995, "683e0ac1d4be0234870fcaf6",
    2000, "683e0ac2d4be0234870fcaf8",
    2005, "683e0ac2d4be0234870fcafa",
    2010, "683e0ac3d4be0234870fcafc",
    2015, "683e0ac3d4be0234870fcafe"
  )

p0_targets <- list(
  
  # Set ScienceBase item IDs
  tar_target(p0_sbitem_wu_domestic, "67128380d34eb6a152fc5ba3"),
  tar_target(p0_sbitem_wu_industrial, "6891fd66d4be0267deb7449f"),
  tar_target(p0_sbitem_wu_livestock, "66e47b09d34e1cc1f894ed22"),
  tar_target(p0_sbitem_wu_mining, "68a8ca58d4be0263357942d7"),
  tar_target(p0_sbitem_wu_aquaculture, "66e47bcdd34e1cc1f894ed3f"),
  tar_target(p0_sbitem_huc12_crosswalk, "66833671d34e57e93663d8a5"),
  tar_target(p0_sbitem_huc12_iwaas, "63cb38b2d34e06fef14f40ad"),
  
  # Data parameters
  tar_target(
    p0_vars,
    c(
      # Domestic
      "domwditot", "domwdotot", "domwdtot",
      # Irrigation
      "irrwdgw", "irrwdsw", "irrwdtot", "irrcutot",
      # Industrial
      "indwdtot", 
      # Livestock
      "lswdtot",
      # Mining
      "miwdtot",
      # Thermoelectric
      "tecufgw", "tecufsw", "tecuftot",
      "tewdfgw", "tewdfsw", "tewdftot", "tewdssw", 
      # Public supply
      "pswdgw", "pswdsw", "pswdtot", "pscutot")
  ),
  tar_target(
    p0_focal_years,
    2020
  ),
  # CONUS HUC2 regions to query from the NWDC web services (one location/call)
  tar_target(
    p0_conus_huc2,
    sprintf("%02d", 1:18)
  ),
  # Monthly time column returned by the NWDC water-use service
  tar_target(
    p0_wu_time_col,
    "year_month"
  ),
  tar_target(
    p0_fetched_data_dir,
    "1_fetch/out"
  ),
  # wu data from new SB items requires processing to match data companion format
  tar_target(
    p0_processed_wu_data_dir,
    "2_process/out"
  ),
  tar_target(
    p0_data_config_tbl,
    tibble(
      var = p0_vars
    ) |>
      mutate(
        wu_cat = case_when(
          grepl("ps", var) ~ "public supply",
          grepl("te", var) ~ "thermoelectric",
          grepl("irr", var) ~ "crop irrigation",
          grepl("dom", var) ~ "domestic",
          grepl("ind", var) ~ "industrial",
          grepl("ls", var) ~ "livestock",
          grepl("mi", var) ~ "mining",
          TRUE ~ NA
        ),
        wu_type = case_when(
          grepl("wd", var) ~ "withdrawals",
          grepl("cu", var) ~ "consumptive use",
          TRUE ~ NA
        ),
        # NWAA Data Companion model id 
        data_companion_model = case_when(
          grepl("irr", var) & grepl("cu", var) ~ "wu-irrigation-cu",
          grepl("irr", var) & grepl("wd", var) ~ "wu-irrigation-wd",
          grepl("ps", var) & grepl("cu", var) ~ "wu-public-supply-cu",
          grepl("ps", var) & grepl("wd", var) ~ "wu-public-supply-wd",
          grepl("te", var) ~ "wu-thermoelectric",
          TRUE ~ NA
        ),
        data_file_in_dir = case_when(
          grepl("ps|te|irr", var) ~ p0_fetched_data_dir, 
          grepl("dom|mi|ls|aq|ind", var) ~ file.path(p0_fetched_data_dir, wu_cat),
          grepl("domwdtot", var) ~ p0_processed_wu_data_dir,
          TRUE ~ NA
        ),
        data_file_in_name = case_when(
          var == "domwditot" ~ "IWASS_wbd_huc12_indoor.csv",
          var == "domwdotot" ~ "IWASS_wbd_huc12_outdoor.csv",
          var == "indwdtot" ~ "in_huc12b_tot_2020_mgd.csv",
          var == "lswdtot" ~ "li_huc12b_tot_2022_mgd.csv",
          var == "miwdtot" ~ "mi_huc12b_tot_2020_mgd.csv",
          # Fetched from NWDC web services and reshaped to wide year_month x HUC12
          grepl("irr", var) ~ stringr::str_glue(
            "{var}_{data_companion_model}_wide.csv"
          ),
          grepl("ps", var) ~ stringr::str_glue(
            "{var}_{data_companion_model}_wide.csv"
          ),
          grepl("te", var) ~ stringr::str_glue(
            "{var}_{data_companion_model}_wide.csv"
          ),
          TRUE ~ NA
        ),
        data_file_out_dir = case_when(
          grepl("ps|te|irr", var) ~ p0_fetched_data_dir, 
          grepl("dom|mi|ls|aq|ind", var) ~ p0_processed_wu_data_dir,
          TRUE ~ NA
        ),
        data_file_out_name = case_when(
          grepl("dom|mi|ls|aq|ind", var) ~ stringr::str_glue("{var}_wide.csv"),
          # Companion files need no munging - reuse the downloaded wide file
          grepl("irr", var) ~ data_file_in_name,
          grepl("te", var) ~ data_file_in_name,
          grepl("ps", var) ~ data_file_in_name,
          TRUE ~ NA
        ),
        map_start_year = case_when(
          grepl("irr", var) ~ 2020,
          grepl("ps|te", var) ~ 2010,
          grepl("ls", var) ~ 2022,
          grepl("aq", var) ~ 2023,
          TRUE ~ 2020
        ),
        map_end_year = case_when(
          grepl("ls", var) ~ 2022,
          grepl("aq", var) ~ 2023,
          TRUE ~ 2020
        ),
        units = "millions of gallons per day",
        display_name = stringr::str_glue(
          "{stringr::str_to_sentence(wu_cat)} {wu_type}"
        ),
        display_subtitle_salinity = case_when(
          grepl("ssw", var) ~ "saline",
          grepl("fsw|fgw|ftot", var) ~ "fresh",
          TRUE ~ ""
        ),
        display_subtitle_location = case_when(
          grepl("itot", var) ~ "indoor",
          grepl("otot", var) ~ "outdoor",
          TRUE ~ ""
        ),
        display_subtitle_source = case_when(
          grepl("sw$", var) ~ "surface water",
          grepl("gw$", var) ~ "groundwater",
          grepl("tot$", var) ~ "total",
          TRUE ~ ""
        ),
        # show AK + HI insets on the map
        # For the sectors with OCONUS data: livestock and mining
        include_oconus = case_when(
          grepl("ls|mi", var) ~ TRUE,
          TRUE ~ FALSE
        ),
        # vars summed into the 2020 Total Water Use map (aquaculture excluded)
        include_in_total = var %in% c("pswdtot", "tewdftot", "irrwdtot",
                                      "domwdtot", "indwdtot", "miwdtot",
                                      "lswdtot"),
      )
  ),
  # Sectors that get a second, calendar-year-2020 map and summary alongside
  # their configured multi-year average
  tar_target(
    p0_avg_2020_config_tbl,
    p0_data_config_tbl |>
      filter(map_start_year < 2020, map_end_year >= 2020)
  ),
  # The 7 vars summed into the Total map; map_start_year tells
  # build_total_wu_wide() which averaged table to pull each from
  tar_target(
    p0_total_wu_vars_tbl,
    p0_data_config_tbl |>
      filter(include_in_total)
  ),

  ########## Visual parameters
  tar_target(p0_conus_proj, "EPSG:5070"),
  
  # OCONUS map layout knobs (when include_oconus = TRUE)
  # AK + HI insets lifted toward CONUS, as a fraction of CONUS height
  tar_target(p0_oconus_lift_frac, 
             0.04),
  # Extra upward lift for Alaska only, on top of p0_oconus_lift_frac
  tar_target(p0_alaska_lift_frac, 
             0.06),
  # Whole composed map (CONUS + insets) nudged up in the final layout
  tar_target(p0_oconus_map_y_bump,
             0.06),
  
  # category palettes
  tar_target(
    p0_viz_custom_palettes,
    list("irr" = list("#E6DED1", "#382D00"),
         "ps" = list("#EADEDE", "#452222"),
         "te" = list("#D0E7F0", "#121e31"),
         "dom" = list("#e8e3f2", "#2c1e42"),
         "ind" = list("#d2d5d4", "#212423"),
         "ls" = list("#e5eadf", "#3f4b30"),
         "aq" = list("#c6dedd", "#244242"),
         "mi" = list("#f5e7d3", "#342109"),
         "tot" = list("#D0E6F2", "#052030"))
  ),
  # Standalone config for aquaculture: annual, state-level data
  tar_target(
    p0_aquaculture_config,
    tibble(
      var = "aqwdftot",
      wu_cat = "aquaculture",
      # source file and the column within it to map
      data_file_in_name = "Aq_State_2023_MGD.csv",
      # Aquaculture, total withdrawals, fresh, in Mgal/d
      value_col = "AQ-WFrTo",
      map_start_year = 2023,
      map_end_year = 2023,
      units = "millions of gallons per day",
      display_name = "Aquaculture withdrawals",
      display_subtitle_salinity = "fresh",
      display_subtitle_location = "",
      display_subtitle_source = "total",
      # show AK + HI as insets, same layout as livestock
      include_oconus = TRUE,
      pal_custom_colors = p0_viz_custom_palettes["aq"],
      shadow_color = "grey50",
      state_border_color = "white",
      state_border_linewidth = 0.7,
      # legend breaks tuned to state-scale values
      breaks = list(c(30, 100, 300, 1000))
    ) |>
      # annual state data - replaces "monthly...by HUC12"
      mutate(map_note = stringr::str_glue(
        "Estimated annual state-level estimates for {map_start_year}"))
  ),
  # Standalone config for the 2020 Total Water Use map: a derived sum, not a raw fetched variable
  tar_target(
    p0_total_wu_config,
    tibble(
      var = "totwdtot",
      wu_cat = "total",
      display_name = "Total water use withdrawals",
      display_subtitle_salinity = "",
      display_subtitle_location = "",
      display_subtitle_source = "",
      map_start_year = 2020,
      map_end_year = 2020,
      units = "millions of gallons per day",
      # show AK + HI insets (reflect livestock + mining only - see map_note)
      include_oconus = TRUE,
      pal_custom_colors = p0_viz_custom_palettes["tot"],
      shadow_color = "grey50",
      state_border_color = "white",
      state_border_linewidth = 0.7,
      # provisional - summed across up to 7 categories, so an order of
      # magnitude above the single-category default (0.001, 0.01, 0.1, 10);
      # re-check against the real totwdtot distribution once p2_total_wu_wide
      # is built and adjust if the map is too dark/too light
      breaks = list(c(0.1, 1, 10, 100)),
      map_note = paste0(
        "2020 data, except livestock (2022, used as a proxy). Excludes ",
        "aquaculture.\nAK/HI insets reflect livestock and mining only."
      )
    )
  ),
  ## visual configuration table
  tar_target(
    p0_viz_config_tbl,
    tibble(
      var = p0_vars
    ) |>
      mutate(
        pal_scico = FALSE,
        pal_scico_name = NA,
        pal_scico_dir = NA,
        pal_scico_begin = NA,
        pal_scico_end = NA,
        pal_custom = case_when(
          grepl("ps|te|irr|dom|ind|ls|mi", var) ~ TRUE,
          TRUE ~ NA
        ),
        pal_custom_colors = case_when(
          grepl("ps", var) ~ p0_viz_custom_palettes["ps"],
          grepl("te", var) ~ p0_viz_custom_palettes["te"],
          grepl("irr", var) ~ p0_viz_custom_palettes["irr"],
          grepl("dom", var) ~ p0_viz_custom_palettes["dom"],
          grepl("ind", var) ~ p0_viz_custom_palettes["ind"],
          grepl("ls", var) ~ p0_viz_custom_palettes["ls"],
          grepl("mi", var) ~ p0_viz_custom_palettes["mi"],
          TRUE ~ NA
        ),
        # thin grey state lines for the sparse sectors (thermoelectric, mining)
        state_border_color = ifelse(grepl("te|mi", var), "grey60", "white"),
        state_border_linewidth = ifelse(grepl("te|mi", var), 0.35, 0.7),
        shadow_color = ifelse(grepl("te|mi", var), "grey70", "grey50")
      )
  ),
  # Viz config rows for the avg_2020 branch, in the same order as
  # p0_avg_2020_config_tbl so the two branch in lockstep
  tar_target(
    p0_avg_2020_viz_config_tbl,
    p0_viz_config_tbl |>
      filter(var %in% p0_avg_2020_config_tbl[["var"]])
  ),
  tar_target(
    p0_averaged_wu_map_config_tbl,
    tibble(
      plot_width = 16,
      plot_height = 9,
      plot_dpi = 300,
      background_color = "#FFFFFF",
      primary_font_color = "#000000",
      plot_font = "Source Sans 3",
      title_font = paste(plot_font, "Black"),
      title_font_size = 45,
      title_font_color = primary_font_color,
      subtitle_font = paste(plot_font, "ExtraLight"),
      subtitle_font_color = primary_font_color,
      units_font = paste(plot_font, "ExtraLight"),
      units_font_size = 25,
      units_font_color = primary_font_color,
      legend_font = paste(plot_font, "ExtraLight"),
      legend_font_size = 18,
      legend_font_color = primary_font_color,
      annotation_font = paste(plot_font, "Regular"),
      annotation_font_size = 23,
      annotation_font_color = "#000000"
    )
  ),
  # Same map styling, smaller annotation text - the Total map's map_note runs
  # two lines
  tar_target(
    p0_total_wu_map_config_tbl,
    p0_averaged_wu_map_config_tbl |>
      mutate(annotation_font_size = 16)
  ),
  tar_target(
    p0_usgs_logo_png,
    "3_visualize/in/usgs_logo_black_for_4800_2700.png",
    format = "file"
  ),

  ##### Source/use Sankey (2020, blended across categories) #####
  tar_target(
    p0_sankey_flows_config,
    tibble::tribble(
      ~category,        ~source,          ~table,                 ~column,
      "Public supply",  "Groundwater",    "wide_2020",            "pswdgw",
      "Public supply",  "Surface water",  "wide_2020",            "pswdsw",
      "Industrial",      "Groundwater",   "industrial_gw_csv",    "Annual_GW",
      "Industrial",      "Surface water", "industrial_sw_csv",    "Annual_SW",
      "Irrigation",      "Groundwater",   "wide",                 "irrwdgw",
      "Irrigation",      "Surface water", "wide",                 "irrwdsw",
      "Thermoelectric",  "Groundwater",   "wide_2020",            "tewdfgw",
      "Thermoelectric",  "Surface water", "wide_2020",            "tewdfsw",
      "Mining",          "Groundwater",   "mining_gw_csv",        "ANNUAL",
      "Mining",          "Surface water", "mining_sw_csv",        "ANNUAL",
      "Livestock",       "Groundwater",   "livestock_gw_csv",     "Annual",
      "Livestock",       "Surface water", "livestock_sw_csv",     "Annual",
      "Aquaculture",     "Groundwater",   "aquaculture_2018_csv", "AQ-WGWFr",
      "Aquaculture",     "Surface water", "aquaculture_2018_csv", "AQ-WSWFr",
      # Assigning domestic as gw - with caveot written in caption
      "Domestic*",       "Groundwater",   "wide",                 "domwdtot"
    )
  ),
  # Layout + styling knobs for the Sankey, mirroring
  # p0_averaged_wu_map_config_tbl's font-naming convention
  tar_target(
    p0_sankey_config,
    tibble(
      plot_width = 16,
      plot_height = 9,
      plot_dpi = 300,
      margin_cowplot = 0.04,
      background_color = "#FFFFFF",
      source_colors = list(c("Surface water" = "#539DD5", "Groundwater" = "#052030")),
      # node/ribbon layout, as fractions of the grand total (mgd)
      node_gap_frac = 0.045,
      sub_gap_frac = 0.002,
      category_floor_frac = 0.05,
      text_line_gap_frac = 0.039,
      # x-position layout (data-space units, not inches)
      x_source = 0,
      x_source_edge = 0.35,
      source_label_gap = 0.19,
      x_category_edge = 7,
      detail_bar_gap = 0.6,
      detail_bar_width = 0.12,
      detail_value_gap = 0.08,
      category_label_gap = 0.15,
      # blank margin left/right of the diagram, as a fraction of its width
      x_expand_left = 0.1,
      x_expand_right = 0.12,
      # vertical placement of the diagram body within the canvas (fractions)
      body_y = 0.09,
      body_height = 0.82,
      plot_font = "Source Sans 3",
      title_font = paste(plot_font, "Black"),
      title_font_size = 38,
      title_font_color = "#000000",
      annotation_font = paste(plot_font, "Regular"),
      annotation_font_color = "#000000",
      name_font_size = 4.4,
      detail_font_size = 3.5,
      note_font_size = 15,
      title_text = "Source and use of water in the United States, 2020",
      map_note = paste0(
        "2020 data for public supply, thermoelectric, irrigation, domestic self-supply, industrial, and mining.\n",
        "Livestock withdrawals are from 2022 and aquaculture from 2018, used as proxies for 2020."
      )
    )
  )
)