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
  # The 8 vars summed into the Total map; tewdssw added here to keep the fetch targets valid
  tar_target(
    p0_total_wu_vars_tbl,
    p0_data_config_tbl |>
      filter(include_in_total | var == "tewdssw")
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
         "ind" = list("#F0F0F0", "#212423"),
         "ls" = list("#e5eadf", "#3f4b30"),
         "aq" = list("#c6dedd", "#244242"),
         "mi" = list("#f5e7d3", "#342109"),
         "tot" = list("#D0E6F2", "#052030"),
         "totsw" = list("#DDEBF7", "#123F66"),
         "totgw" = list("#DCE0E8", "#0A1A33"),
         "totfr" = list("#D8EDEF", "#083B45"),
         "totsal" = list("#E4E0EE", "#2A2145"))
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
        "2020 data, except livestock (2022, used as a proxy). Fresh and saline. ",
        "Excludes aquaculture.\nAK/HI insets reflect livestock and mining only."
      ),
      # summary text phrasing
      summary_water = "water (fresh and saline)",
      summary_categories = paste0("public supply, thermoelectric, irrigation, ",
                                  "domestic self-supply, industrial, mining, and livestock")
    )
  ),
  # Per-HUC12 components summed into each source/salinity Total map
  tar_target(
    p0_total_wu_components_config,
    tibble::tribble(
      ~var,       ~category,        ~table,               ~column,
      # Surface water (fresh + saline)
      "totwdsw",  "Public supply",  "wide_2020",          "pswdsw",
      "totwdsw",  "Thermoelectric", "wide_2020",          "tewdfsw",
      "totwdsw",  "Thermoelectric", "wide_2020",          "tewdssw",
      "totwdsw",  "Irrigation",     "wide",               "irrwdsw",
      "totwdsw",  "Industrial",     "industrial_sw_csv",  "Annual_SW",
      "totwdsw",  "Mining",         "mining_sw_tot_csv",  "ANNUAL",
      "totwdsw",  "Livestock",      "livestock_sw_csv",   "Annual",
      # Groundwater (fresh + saline); domestic assumed all groundwater
      "totwdgw",  "Public supply",  "wide_2020",          "pswdgw",
      "totwdgw",  "Thermoelectric", "wide_2020",          "tewdfgw",
      "totwdgw",  "Irrigation",     "wide",               "irrwdgw",
      "totwdgw",  "Domestic",       "wide",               "domwdtot",
      "totwdgw",  "Industrial",     "industrial_gw_csv",  "Annual_GW",
      "totwdgw",  "Mining",         "mining_gw_tot_csv",  "ANNUAL",
      "totwdgw",  "Livestock",      "livestock_gw_csv",   "Annual",
      # Freshwater; industrial assumed all fresh
      "totwdfr",  "Public supply",  "wide_2020",          "pswdtot",
      "totwdfr",  "Thermoelectric", "wide_2020",          "tewdftot",
      "totwdfr",  "Irrigation",     "wide",               "irrwdtot",
      "totwdfr",  "Domestic",       "wide",               "domwdtot",
      "totwdfr",  "Industrial",     "wide",               "indwdtot",
      "totwdfr",  "Mining",         "mining_fr_tot_csv",  "ANNUAL",
      "totwdfr",  "Livestock",      "wide",               "lswdtot",
      # Saline; only thermoelectric and mining report saline withdrawals
      "totwdsal", "Thermoelectric", "wide_2020",          "tewdssw",
      "totwdsal", "Mining",         "mining_sal_tot_csv", "ANNUAL"
    )
  ),
  # Source/salinity Total maps, one row per map; shared styling from p0_total_wu_config
  tar_target(
    p0_total_wu_split_config,
    tibble(
      var = unique(p0_total_wu_components_config[["var"]])
    ) |>
      mutate(
        wu_cat = case_when(
          var == "totwdsw" ~ "total surface water",
          var == "totwdgw" ~ "total groundwater",
          var == "totwdfr" ~ "total freshwater",
          var == "totwdsal" ~ "total saline"
        ),
        display_name = "Total water use withdrawals",
        display_subtitle_salinity = case_when(
          var == "totwdfr" ~ "fresh",
          var == "totwdsal" ~ "saline",
          TRUE ~ ""
        ),
        display_subtitle_location = "",
        display_subtitle_source = case_when(
          var == "totwdsw" ~ "surface water",
          var == "totwdgw" ~ "groundwater",
          TRUE ~ ""
        ),
        pal_custom_colors = case_when(
          var == "totwdsw" ~ p0_viz_custom_palettes["totsw"],
          var == "totwdgw" ~ p0_viz_custom_palettes["totgw"],
          var == "totwdfr" ~ p0_viz_custom_palettes["totfr"],
          var == "totwdsal" ~ p0_viz_custom_palettes["totsal"]
        ),
        map_note = case_when(
          var == "totwdsw" ~ paste0(
            "2020 data, except livestock (2022, used as a proxy). Fresh and saline. ",
            "Excludes aquaculture and domestic\nself-supply (assumed groundwater). ",
            "AK/HI insets reflect livestock and mining only."
          ),
          var == "totwdgw" ~ paste0(
            "2020 data, except livestock (2022, used as a proxy). Fresh and saline. ",
            "Excludes aquaculture. Domestic\nself-supply assumed groundwater. ",
            "AK/HI insets reflect livestock and mining only."
          ),
          var == "totwdfr" ~ paste0(
            "2020 data, except livestock (2022, used as a proxy). Excludes aquaculture.\n",
            "Industrial assumed fresh. AK/HI insets reflect livestock and mining only."
          ),
          var == "totwdsal" ~ paste0(
            "2020 data. Thermoelectric (surface water) and mining only.\n",
            "AK/HI insets reflect mining only."
          )
        ),
        summary_water = case_when(
          var == "totwdsw" ~ "surface water (fresh and saline)",
          var == "totwdgw" ~ "groundwater (fresh and saline)",
          var == "totwdfr" ~ "freshwater",
          var == "totwdsal" ~ "saline water"
        ),
        summary_categories = case_when(
          var == "totwdsw" ~ paste0("public supply, thermoelectric, irrigation, ",
                                    "industrial, mining, and livestock"),
          var %in% c("totwdgw", "totwdfr") ~ paste0("public supply, thermoelectric, irrigation, ",
                                                    "domestic self-supply, industrial, mining, and livestock"),
          var == "totwdsal" ~ "thermoelectric and mining"
        )
      ) |>
      dplyr::cross_join(
        dplyr::select(p0_total_wu_config, map_start_year, map_end_year, units,
                      include_oconus, shadow_color, state_border_color,
                      state_border_linewidth, breaks)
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
        shadow_color = ifelse(grepl("te|mi", var), "grey70", "grey50"),
        # mining only lists HUC12s with mining, so fill the land with its lowest color (no mining = 0)
        land_fill = ifelse(var == "miwdtot", unlist(p0_viz_custom_palettes[["mi"]])[1], "white"),
        # livestock (2022 proxy) and industrial are estimated, not modeled
        map_note = case_when(
          var == "lswdtot" ~ "Estimated monthly values averaged from\nJanuary to December 2022 by HUC12",
          var == "indwdtot" ~ "Estimated monthly values averaged from\nJan to Dec 2020 by HUC12",
          TRUE ~ NA_character_
        )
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
      # saline; summed with tewdfsw into one flow
      "Thermoelectric",  "Surface water", "wide_2020",            "tewdssw",
      # fresh + saline
      "Mining",          "Groundwater",   "mining_gw_tot_csv",    "ANNUAL",
      "Mining",          "Surface water", "mining_sw_tot_csv",    "ANNUAL",
      "Livestock",       "Groundwater",   "livestock_gw_csv",     "Annual",
      "Livestock",       "Surface water", "livestock_sw_csv",     "Annual",
      "Aquaculture",     "Groundwater",   "aquaculture_csv",      "AQ-WGWFr",
      "Aquaculture",     "Surface water", "aquaculture_csv",      "AQ-WSWFr",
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
      # placement of the diagram body within the canvas (fractions)
      body_x = 0,
      body_y = 0.09,
      body_width = 1,
      body_height = 0.82,
      # flow left-to-right (FALSE) or top-to-bottom (TRUE)
      vertical = FALSE,
      plot_font = "Source Sans 3",
      title_font = paste(plot_font, "Black"),
      title_font_size = 38,
      title_font_color = "#000000",
      title_lineheight = 1.2,
      # title alignment (0 = left at the margin, 0.5 = centered) and top position
      title_hjust = 0,
      title_y = 0.96,
      # optional subtitle under the title ("" for none)
      subtitle_text = "",
      subtitle_font = paste(plot_font, "Regular"),
      subtitle_font_size = 15,
      subtitle_y = 0.915,
      annotation_font = paste(plot_font, "Regular"),
      annotation_font_color = "#000000",
      name_font_size = 4.4,
      detail_font_size = 3.5,
      note_font_size = 15,
      title_text = "Source and use of water in the United States, 2020",
      map_note = paste0(
        "2020 data for public supply, thermoelectric, irrigation, domestic self-supply, industrial, and mining.\n",
        "Livestock withdrawals are from 2022 and aquaculture from 2023, used as proxies for 2020."
      )
    )
  ),
  # 4:5 social version
  tar_target(
    p0_sankey_social_config,
    dplyr::mutate(
      p0_sankey_config,
      plot_width = 4,
      plot_height = 5,
      plot_dpi = 300,
      title_text = "Water Use Sources",
      title_font = paste(plot_font, "Bold"),
      title_font_size = 22,
      title_hjust = 0.5,
      title_y = 0.975,
      subtitle_text = "2020",
      vertical = TRUE,
      node_gap_frac = 0.05,
      category_floor_frac = 0.08,
      detail_bar_gap = 0.75,
      name_font_size = 2.8,
      detail_font_size = 2.3,
      share_font_size = 3,
      x_expand_left = 0.12,
      x_expand_right = 0.17,
      stack_expand = 0.03,
      # no note
      body_x = 0.04,
      body_y = 0.01,
      body_width = 0.92,
      body_height = 0.85,
      map_note = ""
    )
  ),

  ##### Water use time series, 1985-2020 (national) #####
  # Historic category codes -> 2020 categories (excludes commercial; IT replaces IR from 2000)
  tar_target(
    p0_timeseries_codes_config,
    tibble::tribble(
      ~code, ~category,        ~start_year, ~end_year,
      "PS",  "Public supply",  1985,        2015,
      "DO",  "Domestic",       1985,        2015,
      "IN",  "Industrial",     1985,        2015,
      "PF",  "Thermoelectric", 1985,        1995,
      "PG",  "Thermoelectric", 1985,        1995,
      "PN",  "Thermoelectric", 1985,        1995,
      "PO",  "Thermoelectric", 2000,        2015,
      "PC",  "Thermoelectric", 2000,        2015,
      "MI",  "Mining",         1985,        2015,
      "LS",  "Livestock",      1985,        1995,
      "LI",  "Livestock",      2000,        2015,
      "LA",  "Aquaculture",    1990,        1995,
      "AQ",  "Aquaculture",    2000,        2015,
      "IR",  "Irrigation",     1985,        1995,
      "IT",  "Irrigation",     2000,        2015
    )
  ),
  # Time series layout + styling
  tar_target(
    p0_timeseries_config,
    tibble(
      plot_width = 16,
      plot_height = 9,
      plot_dpi = 300,
      margin_cowplot = 0.04,
      background_color = "#FFFFFF",
      # lower 48 + DC (drops AK, HI, PR and VI), matching the lower-48 2020 model data
      states = list(c(setdiff(state.abb, c("AK", "HI")), "DC")),
      # all 50 states + DC, for social charts whose maps show AK/HI
      states_us = list(c(state.abb, "DC")),
      # shared x-axis years
      years = list(seq(1985, 2020, by = 5)),
      # surface water in category charts; mid swatch of each palette
      category_colors = list(c(
        "Irrigation" = "#B38C00",
        "Thermoelectric" = "#7297B6",
        "Public supply" = "#D57C7C",
        "Industrial" = "#858E8D",
        "Aquaculture" = "#569F9F",
        "Domestic" = "#9F8EB4",
        "Mining" = "#CE8525",
        "Livestock" = "#7E9560"
      )),
      # total chart, stack order; lightness alternates (L* 42/68) for grayscale contrast
      total_colors = list(c(
        "Irrigation" = "#7E5F00",
        "Thermoelectric" = "#85AACA",
        "Public supply" = "#9C4A4C",
        "Industrial" = "#9EA8A7",
        "Aquaculture" = "#1F6E6E",
        "Domestic" = "#B09FC5",
        "Mining" = "#935400",
        "Livestock" = "#96AE77"
      )),
      # groundwater in category charts; 6:1 swatch of each palette
      category_gw_colors = list(c(
        "Irrigation" = "#756000",
        "Thermoelectric" = "#436582",
        "Public supply" = "#8D5353",
        # darkened for contrast with surface water
        "Industrial" = "#3F4545",
        "Aquaculture" = "#396A6A",
        "Domestic" = "#4B3F63",
        "Mining" = "#8E561A",
        "Livestock" = "#4F6831"
      )),
      # groundwater salinity chart; mid + dark swatch of the total palette
      salinity_colors = list(c("Fresh" = "#539DD5", "Saline" = "#052030")),
      # total-by-source chart, stack order; same as the social total layout
      source_colors = list(c("Surface water" = "#539DD5", "Groundwater" = "#052030")),
      bar_width = 0.6,
      # chart body placement (fractions of canvas)
      map_y = 0.1,
      body_height = 0.8,
      plot_font = "Source Sans 3",
      title_font = paste(plot_font, "Black"),
      title_font_size = 38,
      title_font_color = "#000000",
      units_font = paste(plot_font, "ExtraLight"),
      units_font_size = 22,
      axis_font = paste(plot_font, "Regular"),
      axis_font_size = 18,
      label_font_size = 4.5,
      annotation_font = paste(plot_font, "Regular"),
      annotation_font_color = "#000000",
      note_font_size = 15,
      units = "millions of gallons per day"
    )
  ),

  ##### Social media layouts (4:5, map + time series) #####
  # One row per layout; map_layer picks the sf, ts_type picks the time series
  tar_target(
    p0_social_layouts_tbl,
    tibble::tribble(
      ~id,                   ~title,                     ~map_var,   ~style_var, ~map_layer,    ~map_year, ~map_mid_color, ~ts_type,   ~ts_key,          ~map_label,
      "irrigation",          "Irrigation Water Use",     "irrwdtot", "irrwdtot", "conus",       2020,      "#B38C00",      "category", "Irrigation",     "Mean monthly withdrawals",
      "thermoelectric",      "Thermoelectric Water Use", "tewdtot",  "tewdftot", "conus_2020",  2020,      "#7297B6",      "category", "Thermoelectric", "Mean monthly withdrawals",
      "public_supply",       "Public Supply Water Use",  "pswdtot",  "pswdtot",  "conus_2020",  2020,      "#D57C7C",      "category", "Public supply",  "Mean monthly withdrawals",
      "industrial",          "Industrial Water Use",     "indwdtot", "indwdtot", "conus",       2020,      "#858E8D",      "category", "Industrial",     "Mean monthly withdrawals",
      "aquaculture",         "Aquaculture Water Use",    "aqwdftot", "aqwdftot", "aquaculture", 2020,      "#569F9F",      "category", "Aquaculture",    "Annual withdrawals",
      "domestic",            "Domestic Water Use",       "domwdtot", "domwdtot", "conus",       2020,      "#9F8EB4",      "category", "Domestic",       "Mean monthly withdrawals",
      "mining",              "Mining Water Use",         "miwdtot",  "miwdtot",  "oconus",      2020,      "#CE8525",      "category", "Mining",         "Mean monthly withdrawals",
      "livestock",           "Livestock Water Use",      "lswdtot",  "lswdtot",  "oconus",      2020,      "#7E9560",      "category", "Livestock",      "Mean monthly withdrawals",
      "total",               "Total Water Use",          "totwdtot", "totwdtot", "total",       2020,      "#539DD5",      "total",    NA,               "Mean monthly withdrawals",
      "total_groundwater",   "Total Groundwater Use",    "totwdgw",  "totwdgw",  "total_split", 2020,      NA,             "salinity", "Groundwater",    "Mean monthly withdrawals",
      "total_surface_water", "Total Surface Water Use",  "totwdsw",  "totwdsw",  "total_split", 2020,      NA,             "salinity", "Surface water",  "Mean monthly withdrawals"
    )
  ),
  # Map styling per style_var, from the existing map configs
  tar_target(
    p0_social_viz_tbl,
    dplyr::bind_rows(
      p0_viz_config_tbl,
      p0_aquaculture_config,
      p0_total_wu_config,
      p0_total_wu_split_config
    ) |>
      dplyr::select(var, pal_custom_colors, shadow_color, state_border_color,
                    state_border_linewidth, breaks, land_fill)
  ),
  # Layout + styling, 1080 x 1350 px
  tar_target(
    p0_social_config,
    tibble(
      plot_width = 4,
      plot_height = 5,
      plot_dpi = 300,
      background_color = "#FFFFFF",
      years = p0_timeseries_config[["years"]],
      bar_width = 0.6,
      plot_font = "Source Sans 3",
      title_font = paste(plot_font, "Bold"),
      title_font_size = 22,
      title_font_color = "#000000",
      year_font = paste(plot_font, "Regular"),
      year_font_size = 15,
      axis_font = paste(plot_font, "Regular"),
      axis_font_size = 8,
      label_font_size = 2.2,
      legend_font_size = 8,
      legend_key_size = 0.14,
      legend_bar_width = 1.6,
      border_scale = 0.4,
      # total layout time series; same as the Sankey source colors (high contrast)
      total_source_colors = list(c("Surface water" = "#539DD5", "Groundwater" = "#052030")),
      # groundwater colors overriding p0_timeseries_config, for more sw/gw contrast
      category_gw_overrides = list(c("Thermoelectric" = "#253A51")),
      # headroom above bars so value labels fit the shorter chart
      chart_top_expand = 0.15,
      # component placement (fractions of canvas)
      map_y = 0.425,
      map_height = 0.47,
      legend_x = 0.23,
      legend_y = 0.385,
      divider_y = 0.335,
      divider_color = "grey75",
      chart_y = 0.01,
      chart_height = 0.265,
      # section labels for the map legend and time series
      label_x = 0.05,
      label_font_color = "#000000",
      section_font_size = 9,
      chart_label_y = 0.305
    )
  ),

  ##### Website interactive map layers #####
  # The 8 category layouts, drawn map-only in one shared OCONUS frame
  tar_target(
    p0_web_layouts_tbl,
    dplyr::filter(p0_social_layouts_tbl, ts_type == "category")
  ),
  tar_target(
    p0_web_map_config,
    tibble(
      # written into pipeline out/, then published to S3 (see p3_web_maps_s3)
      out_dir = "3_visualize/out/maps",
      plot_width = 7,
      plot_dpi = 300,
      # lossy webp quality (0-100) for the layer images
      webp_quality = 85,
      # padding around the OCONUS extent (fraction of width) so shadows aren't cropped
      pad_frac = 0.03,
      # layers split into a land base + data-only png, so the site can draw
      # state lines between them
      lines_below = list("mining"),
      units = "millions of gallons per day"
    )
  )
)