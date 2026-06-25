# For water use data function
# remotes::install_github("DOI-USGS/dataRetrieval", ref = "develop", force = TRUE)

# Load scripts
source("0_config/src/sb_cache.R")

# ScienceBase
initialize_and_cache_sb(
  sb_username = rstudioapi::showPrompt("Username", "SB Username"),
  renviron_file = ".Renviron",
  override_login = FALSE
)
