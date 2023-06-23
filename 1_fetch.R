source("1_fetch/src/sb_fetch_helpers.R")
source("1_fetch/src/file_utils.R")

p1_targets <- list(
  # Public supply withdrawals
  tar_target(p1_PS_HUC12_total_csv,
             {
               # Depend on this dummy variable to initiate re-download of files
               p0_sb_fetch_date
               download_sb_files(sb_id = p0_sbitem_wu_reanalysis,
                                 sb_files_to_download = 'PS_HUC12_Tot_2000_2020.csv',
                                 dest_dir = "1_fetch/out",
                                 sb_secret_exists = p0_sb_credentials_exist)
             },
             format = 'file'),
  
  # HUC 12 spatial data
  # run off VPN - takes ~6-7 minutes to build
  tar_target(p1_wbd_gdb,
             download_wbd_national(out_dir = '1_fetch/out'),
             format = 'file')
)