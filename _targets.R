library(targets)

tar_option_set(packages = c("cli",
                            "sbtools",
                            "archive",
                            "utils",
                            "dataRetrieval",
                            "tidyverse",
                            "sf",
                            "s2",
                            "terra",
                            "tigris",
                            "rmapshaper",
                            "cowplot",
                            "grDevices",
                            "systemfonts",
                            "ggfx",
                            "arrow"))

# Also requires system installation of mapshaper
# https://github.com/mbloch/mapshaper

# Phase target makefiles
source("0_config.R")
source("1_fetch.R")
source("2_process.R")
source("3_visualize.R")

# Combined list of target outputs
c(p0_targets, p1_targets, p2_targets, p3_targets)
