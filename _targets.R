library(targets)
library(tarchetypes)

# only packages called without `pkg::`; the rest are namespaced in src/
# tidytable last: its verbs mask dplyr's
tar_option_set(packages = c("dplyr",
                            "tidyr",
                            "readr",
                            "purrr",
                            "tibble",
                            "ggplot2",
                            "sf",
                            "s2",
                            "cowplot",
                            "tidytable"))

# Also requires system installation of mapshaper
# https://github.com/mbloch/mapshaper

# Phase target makefiles
source("0_config.R")
source("1_fetch.R")
source("2_process.R")
source("3_visualize.R")

# Combined list of target outputs
c(p0_targets, p1_targets, 
  p1_historic_data_fetch, p1_historic_combined_df,
  p1_historic_county_combined_df,
  p2_targets, p3_targets)
