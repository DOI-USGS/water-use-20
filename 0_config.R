source("0_config/src/authentication_helpers.R")

p0_targets <- list(
  
  # Set ScienceBase item ID for water use reanalysis
  tar_target(p0_sbitem_wu_reanalysis, "6334abe1d34e900e86c6dbb8"),
  
  # Set date for re-fetching data
  # Change this if you want to repull the data
  tar_target(p0_sb_fetch_date, "2023-06-23"),
  
  # Make sure that the user can authenticate to ScienceBase for later targets that push
  # or pull. Targets that need to push/pull from ScienceBase will use this as input.
  tar_target(p0_sb_credentials_exist, has_sb_credentials())
  
)