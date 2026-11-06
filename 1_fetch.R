source("1_fetch/src/sb_fetch_helpers.R")
source("1_fetch/src/data_companion_helpers.R")
source("1_fetch/src/file_utils.R")
source("1_fetch/src/prep_huc_sf.R")

p1_targets <- list(
  ##### Water use data #####
  
  ###### Domestic withdrawals ######
  # https://www.sciencebase.gov/catalog/item/67128380d34eb6a152fc5ba3
  # For now, just downloaded "data.zip" into "1_fetch/out/domestic" 
  tar_target(
    p1_raw_dom_vars,
    p0_data_config_tbl |>
      dplyr::filter(grepl("dom", var) & !(is.na(data_file_in_name))) |> 
      pull(var)
  ),
  tar_target(
    p1_domestic_data_zip,
    {
      sb_filename <- "data.zip"
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == p1_raw_dom_vars[[1]])
      out_dir <- data_config_tbl[["data_file_in_dir"]]
      out_file <- file.path(out_dir, sb_filename)
      if (!dir.exists(out_dir)) dir.create(out_dir)
      sb_initialize_and_download(
        sb_id = p0_sbitem_wu_domestic,
        names = sb_filename,
        destinations = out_file
      )
      return(out_file)
    },
    format = "file"
  ),
  tar_target(
    p1_dom_csvs,
    {
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == p1_raw_dom_vars)
      unzip_files(
        zip_files = p1_domestic_data_zip, 
        path_out = data_config_tbl[["data_file_in_dir"]], 
        unzip_file_pattern = 
          tools::file_path_sans_ext(data_config_tbl[["data_file_in_name"]]),
        file_out_pattern = 
          tools::file_path_sans_ext(data_config_tbl[["data_file_in_name"]]))
    },
    pattern = map(p1_raw_dom_vars),
    format = "file"
  ),
  
  ###### Irrigation withdrawals & consumptive use ######
  # Pulled from the NWAA Data Companion web services via dataRetrieval
  tar_target(
    p1_raw_irr_models,
    p0_data_config_tbl |>
      dplyr::filter(wu_cat == "crop irrigation") |>
      pull(data_companion_model) |>
      unique()
  ),
  tar_target(
    p1_raw_irr_vars,
    p0_data_config_tbl |>
      dplyr::filter(wu_cat == "crop irrigation") |>
      pull(var)
  ),
  tar_target(
    p1_irrigation_long,
    {
      data_config_tbl <- p0_data_config_tbl |>
        filter(data_companion_model == p1_raw_irr_models)
      # skip fetch if this model's wide csvs already exist
      out_files <- file.path(data_config_tbl[["data_file_in_dir"]],
                             data_config_tbl[["data_file_in_name"]])
      if (all(file.exists(out_files))) return(NULL)
      fetch_wateruse_long(
        model = p1_raw_irr_models,
        vars = data_config_tbl[["var"]],
        startdate = paste0(unique(data_config_tbl[["map_start_year"]]), "-01"),
        enddate = paste0(unique(data_config_tbl[["map_end_year"]]), "-12"),
        time_col = p0_wu_time_col,
        conus_huc2 = p0_conus_huc2
      )
    },
    pattern = map(p1_raw_irr_models)
  ),
  # One wide csv per variable
  tar_target(
    p1_irrigation_csvs,
    {
      data_config_tbl <- p0_data_config_tbl |>
        filter(var == p1_raw_irr_vars)
      out_file <- file.path(data_config_tbl[["data_file_in_dir"]],
                            data_config_tbl[["data_file_in_name"]])
      # skip the rewrite if the wide csv already exists
      if (file.exists(out_file)) return(out_file)
      p1_irrigation_long |>
        filter(variable == p1_raw_irr_vars) |>
        write_wateruse_wide(
          out_dir = data_config_tbl[["data_file_in_dir"]],
          out_file = data_config_tbl[["data_file_in_name"]]
        )
    },
    pattern = map(p1_raw_irr_vars),
    format = "file"
  ),
  
  ###### Industrial, livestock & mining withdrawals ######
  # HUC12b monthly csvs from ScienceBase; munged to wide in 2_process
  tar_target(
    p1_industrial_csv,
    download_sb_file(p0_sbitem_wu_industrial, p0_data_config_tbl, "indwdtot"),
    format = "file"
  ),
  # Utilized for sankey viz
  tar_target(
    p1_industrial_gw_csv,
    sb_initialize_and_download(
      sb_id = p0_sbitem_wu_industrial,
      names = "in_huc12b_gw_2020_mgd.csv",
      destinations = file.path(p0_fetched_data_dir, "industrial",
                               "in_huc12b_gw_2020_mgd.csv")
    ),
    format = "file"
  ),
  tar_target(
    p1_industrial_sw_csv,
    sb_initialize_and_download(
      sb_id = p0_sbitem_wu_industrial,
      names = "in_huc12b_sw_2020_mgd.csv",
      destinations = file.path(p0_fetched_data_dir, "industrial",
                               "in_huc12b_sw_2020_mgd.csv")
    ),
    format = "file"
  ),
  tar_target(
    p1_livestock_csv,
    download_sb_file(p0_sbitem_wu_livestock, p0_data_config_tbl, "lswdtot"),
    format = "file"
  ),
  # gw/sw split, Sankey viz
  tar_target(
    p1_livestock_gw_csv,
    sb_initialize_and_download(
      sb_id = p0_sbitem_wu_livestock,
      names = "li_huc12b_gw_2022_mgd.csv",
      destinations = file.path(p0_fetched_data_dir, "livestock",
                               "li_huc12b_gw_2022_mgd.csv")
    ),
    format = "file"
  ),
  tar_target(
    p1_livestock_sw_csv,
    sb_initialize_and_download(
      sb_id = p0_sbitem_wu_livestock,
      names = "li_huc12b_sw_2022_mgd.csv",
      destinations = file.path(p0_fetched_data_dir, "livestock",
                               "li_huc12b_sw_2022_mgd.csv")
    ),
    format = "file"
  ),
  # Mining zip
  tar_target(
    p1_mining_data_zip,
    {
      sb_filename <- "mi_huc12b_2020_mgd_outputs.zip"
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == "miwdtot")
      out_dir <- data_config_tbl[["data_file_in_dir"]]
      if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
      out_file <- file.path(out_dir, sb_filename)
      sb_initialize_and_download(
        sb_id = p0_sbitem_wu_mining,
        names = sb_filename,
        destinations = out_file
      )
      return(out_file)
    },
    format = "file"
  ),
  tar_target(
    p1_mining_csv,
    {
      data_config_tbl <- p0_data_config_tbl |>
        dplyr::filter(var == "miwdtot")
      unzip_files(
        zip_files = p1_mining_data_zip,
        path_out = data_config_tbl[["data_file_in_dir"]],
        unzip_file_pattern = data_config_tbl[["data_file_in_name"]],
        file_out_pattern = data_config_tbl[["data_file_in_name"]]
      )
    },
    format = "file"
  ),
  # fresh + saline surface water, Total by source map + Sankey viz
  tar_target(
    p1_mining_sw_tot_csv,
    unzip_files(
      zip_files = p1_mining_data_zip,
      path_out = file.path(p0_fetched_data_dir, "mining"),
      unzip_file_pattern = "mi_huc12b_sw_tot_2020_mgd.csv",
      file_out_pattern = "mi_huc12b_sw_tot_2020_mgd.csv"
    ),
    format = "file"
  ),
  # fresh + saline groundwater, Total by source map + Sankey viz
  tar_target(
    p1_mining_gw_tot_csv,
    unzip_files(
      zip_files = p1_mining_data_zip,
      path_out = file.path(p0_fetched_data_dir, "mining"),
      unzip_file_pattern = "mi_huc12b_gw_tot_2020_mgd.csv",
      file_out_pattern = "mi_huc12b_gw_tot_2020_mgd.csv"
    ),
    format = "file"
  ),
  # freshwater (sw + gw), Total by salinity map
  tar_target(
    p1_mining_fr_tot_csv,
    unzip_files(
      zip_files = p1_mining_data_zip,
      path_out = file.path(p0_fetched_data_dir, "mining"),
      unzip_file_pattern = "mi_huc12b_fr_tot_2020_mgd.csv",
      file_out_pattern = "mi_huc12b_fr_tot_2020_mgd.csv"
    ),
    format = "file"
  ),
  # saline groundwater, groundwater salinity time series
  tar_target(
    p1_mining_gw_sal_csv,
    unzip_files(
      zip_files = p1_mining_data_zip,
      path_out = file.path(p0_fetched_data_dir, "mining"),
      unzip_file_pattern = "mi_huc12b_gw_sal_2020_mgd.csv",
      file_out_pattern = "mi_huc12b_gw_sal_2020_mgd.csv"
    ),
    format = "file"
  ),
  # saline surface water, surface water salinity time series
  tar_target(
    p1_mining_sw_sal_csv,
    unzip_files(
      zip_files = p1_mining_data_zip,
      path_out = file.path(p0_fetched_data_dir, "mining"),
      unzip_file_pattern = "mi_huc12b_sw_sal_2020_mgd.csv",
      file_out_pattern = "mi_huc12b_sw_sal_2020_mgd.csv"
    ),
    format = "file"
  ),
  # saline (sw + gw), Total by salinity map
  tar_target(
    p1_mining_sal_tot_csv,
    unzip_files(
      zip_files = p1_mining_data_zip,
      path_out = file.path(p0_fetched_data_dir, "mining"),
      unzip_file_pattern = "mi_huc12b_sal_tot_2020_mgd.csv",
      file_out_pattern = "mi_huc12b_sal_tot_2020_mgd.csv"
    ),
    format = "file"
  ),

  ###### Aquaculture withdrawals (annual, by state) ######
  tar_target(
    p1_aquaculture_csv,
    {
      out_dir <- file.path(p0_fetched_data_dir, "aquaculture")
      if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
      out_file <- file.path(out_dir, p0_aquaculture_config[["data_file_in_name"]])
      sb_initialize_and_download(
        sb_id = p0_sbitem_wu_aquaculture,
        names = p0_aquaculture_config[["data_file_in_name"]],
        destinations = out_file
      )
    },
    format = "file"
  ),
  # 2018 release, the 2020 proxy for the website/social maps, Sankey and time series
  tar_target(
    p1_aquaculture_2018_csv,
    sb_initialize_and_download(
      sb_id = p0_sbitem_wu_aquaculture,
      names = "Aq_State_2018_MGD.csv",
      destinations = file.path(p0_fetched_data_dir, "aquaculture",
                               "Aq_State_2018_MGD.csv")
    ),
    format = "file"
  ),

  ###### HUC12 -> IWAAS hydrologic region crosswalk (for summaries) ######
  tar_target(
    p1_crosswalk_csv,
    sb_initialize_and_download(
      sb_id = p0_sbitem_huc12_crosswalk,
      names = "HUC12_HydroRegion_crosswalk.csv",
      destinations = file.path(p0_fetched_data_dir,
                               "HUC12_HydroRegion_crosswalk.csv")
    ),
    format = "file"
  ),
  
  ##### HUC spatial data #####
  # run off VPN - takes ~6-7 minutes to build
  tar_target(
    p1_huc_tmp_dirname,
    "1_fetch/tmp"
  ),
  tar_target(
    p1_huc_zipname,
    "WBD_National_GDB.zip"
  ),
  tar_target(
    p1_huc12_shp,
    get_huc_shapefile(
      sb_id = p0_sbitem_huc12_iwaas, 
      sb_zip_filename = p1_huc_zipname, 
      huc_level = 12, 
      oconus = TRUE,
      exclude_non_plot_hucs = TRUE,
      tmp_dir = p1_huc_tmp_dirname,
      out_dir = p0_fetched_data_dir,
      out_file = "huc12.shp"),
    format = "file"
  ),
  tar_target(
    p1_huc12_conus_shp,
    get_huc_shapefile(
      sb_id = p0_sbitem_huc12_iwaas, 
      sb_zip_filename = p1_huc_zipname, 
      huc_level = 12, 
      oconus = FALSE,
      exclude_non_plot_hucs = TRUE,
      tmp_dir = p1_huc_tmp_dirname,
      out_dir = p0_fetched_data_dir,
      out_file = "conus_huc12.shp"),
    format = "file"
  ),
  tar_target(
    p1_huc8_conus_shp,
    get_huc_shapefile(
      sb_id = p0_sbitem_huc12_iwaas, 
      sb_zip_filename = p1_huc_zipname, 
      huc_level = 8, 
      oconus = FALSE,
      tmp_dir = p1_huc_tmp_dirname,
      out_dir = p0_fetched_data_dir,
      out_file = "huc8.shp"),
    format = "file"
  ),
  tar_target(
    p1_huc6_conus_shp,
    get_huc_shapefile(
      sb_id = p0_sbitem_huc12_iwaas, 
      sb_zip_filename = p1_huc_zipname, 
      huc_level = 6, 
      oconus = FALSE,
      tmp_dir = p1_huc_tmp_dirname,
      out_dir = p0_fetched_data_dir,
      out_file = "huc6.shp"),
    format = "file"
  ),
  tar_target(
    p1_huc4_conus_shp,
    get_huc_shapefile(
      sb_id = p0_sbitem_huc12_iwaas, 
      sb_zip_filename = p1_huc_zipname, 
      huc_level = 4, 
      oconus = FALSE,
      tmp_dir = p1_huc_tmp_dirname,
      out_dir = p0_fetched_data_dir,
      out_file = "huc4.shp"),
    format = "file"
  ),
  tar_target(
    p1_huc2_conus_shp,
    get_huc_shapefile(
      sb_id = p0_sbitem_huc12_iwaas, 
      sb_zip_filename = p1_huc_zipname, 
      huc_level = 2, 
      oconus = FALSE,
      tmp_dir = p1_huc_tmp_dirname,
      out_dir = p0_fetched_data_dir,
      out_file = "huc2.shp"),
    format = "file"
  ),
  tar_target(
    p1_delete_huc_zip,
    {
      # Make sure all specified huc files have been extracted
      p1_huc12_shp
      p1_huc12_conus_shp
      p1_huc8_conus_shp
      p1_huc6_conus_shp
      p1_huc4_conus_shp
      p1_huc2_conus_shp
      unlink(file.path(p0_fetched_data_dir, p1_huc_zipname))
    }
  ),
  
  ###### Thermoelectric withdrawals & consumptive use ######
  # Pulled from the NWAA Data Companion web services via dataRetrieval
  tar_target(
    p1_raw_te_models,
    p0_data_config_tbl |>
      dplyr::filter(wu_cat == "thermoelectric") |>
      pull(data_companion_model) |>
      unique()
  ),
  tar_target(
    p1_raw_te_vars,
    p0_data_config_tbl |>
      dplyr::filter(wu_cat == "thermoelectric") |>
      pull(var)
  ),
  tar_target(
    p1_thermoelectric_long,
    {
      data_config_tbl <- p0_data_config_tbl |>
        filter(data_companion_model == p1_raw_te_models)
      # skip fetch if this model's wide csvs already exist
      out_files <- file.path(data_config_tbl[["data_file_in_dir"]],
                             data_config_tbl[["data_file_in_name"]])
      if (all(file.exists(out_files))) return(NULL)
      fetch_wateruse_long(
        model = p1_raw_te_models,
        vars = data_config_tbl[["var"]],
        startdate = paste0(unique(data_config_tbl[["map_start_year"]]), "-01"),
        enddate = paste0(unique(data_config_tbl[["map_end_year"]]), "-12"),
        time_col = p0_wu_time_col,
        conus_huc2 = p0_conus_huc2
      )
    },
    pattern = map(p1_raw_te_models)
  ),
  # One wide csv per variable
  tar_target(
    p1_thermoelectric_csvs,
    {
      data_config_tbl <- p0_data_config_tbl |>
        filter(var == p1_raw_te_vars)
      out_file <- file.path(data_config_tbl[["data_file_in_dir"]],
                            data_config_tbl[["data_file_in_name"]])
      # skip the rewrite if the wide csv already exists
      if (file.exists(out_file)) return(out_file)
      p1_thermoelectric_long |>
        filter(variable == p1_raw_te_vars) |>
        write_wateruse_wide(
          out_dir = data_config_tbl[["data_file_in_dir"]],
          out_file = data_config_tbl[["data_file_in_name"]]
        )
    },
    pattern = map(p1_raw_te_vars),
    format = "file"
  ),
  
  ###### Public supply withdrawals & consumptive use ######
  # Pulled from the NWAA Data Companion web services via dataRetrieval
  tar_target(
    p1_raw_ps_models,
    p0_data_config_tbl |>
      dplyr::filter(wu_cat == "public supply") |>
      pull(data_companion_model) |>
      unique()
  ),
  tar_target(
    p1_raw_ps_vars,
    p0_data_config_tbl |>
      dplyr::filter(wu_cat == "public supply") |>
      pull(var)
  ),
  tar_target(
    p1_public_supply_long,
    {
      data_config_tbl <- p0_data_config_tbl |>
        filter(data_companion_model == p1_raw_ps_models)
      # skip fetch if this model's wide csvs already exist
      out_files <- file.path(data_config_tbl[["data_file_in_dir"]],
                             data_config_tbl[["data_file_in_name"]])
      if (all(file.exists(out_files))) return(NULL)
      fetch_wateruse_long(
        model = p1_raw_ps_models,
        vars = data_config_tbl[["var"]],
        startdate = paste0(unique(data_config_tbl[["map_start_year"]]), "-01"),
        enddate = paste0(unique(data_config_tbl[["map_end_year"]]), "-12"),
        time_col = p0_wu_time_col,
        conus_huc2 = p0_conus_huc2
      )
    },
    pattern = map(p1_raw_ps_models)
  ),
  # One wide csv per variable
  tar_target(
    p1_public_supply_csvs,
    {
      data_config_tbl <- p0_data_config_tbl |>
        filter(var == p1_raw_ps_vars)
      out_file <- file.path(data_config_tbl[["data_file_in_dir"]],
                            data_config_tbl[["data_file_in_name"]])
      # skip the rewrite if the wide csv already exists
      if (file.exists(out_file)) return(out_file)
      p1_public_supply_long |>
        filter(variable == p1_raw_ps_vars) |>
        write_wateruse_wide(
          out_dir = data_config_tbl[["data_file_in_dir"]],
          out_file = data_config_tbl[["data_file_in_name"]]
        )
    },
    pattern = map(p1_raw_ps_vars),
    format = "file"
  )
  
)

############ historic 1985-2015 data - pattern: split and combine
###### Historic water use 1985-2015 ######
p1_historic_data_fetch <- 
  tarchetypes::tar_map(
    values = tibble::tibble(
      years = p0_sbitems_historic_tbl$year,
      sbitems = p0_sbitems_historic_tbl$sbitem,
      sbitem_filenames = "all_data_parquet_format.zip"),
    # Download from SB
    tar_target(
      p1_historic_parquet_zip,
      {
        out_dir <- file.path(p0_fetched_data_dir, years)
        if (!dir.exists(out_dir)) dir.create(out_dir, recursive = TRUE)
        out_file <- file.path(out_dir, sbitem_filenames)
        sb_initialize_and_download(
          sb_id = sbitems,
          names = sbitem_filenames,
          destinations = out_file
        )
        return(out_file)
      },
      format = "file"),
    # unzip
    tar_target(
      p1_historic_parquet,
      {
        unzip(p1_historic_parquet_zip, exdir = dirname(p1_historic_parquet_zip))
        return(sprintf("1_fetch/out/%s/all_data_parquet_format/%s-Revised-HUC8.parquet", years, years))
      },
      format = "file"
    ),
    # read parquet
    tar_target(
      p1_historic_df,
      arrow::read_parquet(p1_historic_parquet)
    ),
    # county file (full coverage; HUC8 is partial from 2000), for the time series
    tar_target(
      p1_historic_county_parquet,
      file.path(dirname(p1_historic_parquet),
                sprintf("%s-Revised-County.parquet", years)),
      format = "file"
    ),
    # withdrawal columns only, numeric so years bind
    tar_target(
      p1_historic_county_df,
      arrow::read_parquet(p1_historic_county_parquet) |>
        dplyr::select(Year, State, dplyr::matches("-W(GW|SW)(Fr|Sa)$")) |>
        dplyr::mutate(Year = as.integer(Year),
                      dplyr::across(-c(Year, State), \(x) suppressWarnings(as.numeric(x))))
    ),
    names = years,
    unlist = FALSE
  )

p1_historic_combined_df <-
  tar_combine(
    p1_historic_raw_df,
    p1_historic_data_fetch[["p1_historic_df"]],
    command = dplyr::bind_rows(!!!.x)
  )

p1_historic_county_combined_df <-
  tar_combine(
    p1_historic_county_raw_df,
    p1_historic_data_fetch[["p1_historic_county_df"]],
    command = dplyr::bind_rows(!!!.x)
  )
