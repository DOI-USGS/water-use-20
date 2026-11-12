![](USGS_ID_black.png)

# Water Use in the United States 2020

*A data pipeline and website that map 2020 water withdrawals across the United States for eight categories of use, summarized by hydrologic region, and chart national withdrawals from 1985 to 2020 using USGS water-use data.*

![](https://dfi09q69oy2jm.cloudfront.net/visualizations/water-use-20/maps/wu_map_public_supply.webp)

*Map of 2020 public supply water use by watershed (HUC12) across the lower 48 United States*

**Authors**: Elmera Azadpour, Althea Archer

**Point of contact**: Elmera Azadpour ([eazadpour\@usgs.gov](mailto:eazadpour@usgs.gov){.email})

**Repository Type**: *R* script supporting publication

**Year of Origin**: 2026 (original publication)

**Year of Version**: 2026

**Digital Object Identifier (DOI)**: [https://doi.org/[TBD]](https://doi.org/%5BTBD%5D){.uri}

**USGS Information Product Data System (IPDS) no.**: IP-195533 (internal agency tracking)

------------------------------------------------------------------------

> *A newer version of the software may be available. See <https://code.usgs.gov/wma/vizlab/water-use-20/-/releases> to view all releases.*

## Citation

Azadpour E, Archer A. 2026. Water Use in the United States. U.S. Geological Survey software release. Reston, Va. [https://doi.org/[TBD]](https://doi.org/%5BTBD%5D){.uri}.

## Setup {#setup}

Complete these one-time steps before running the pipeline.

### R packages {#r-packages}

Install the required R packages:

``` r
install.packages(c(
  "targets", "tarchetypes", "dplyr", "tidyr", "readr", "purrr", "tibble",
  "stringr", "tidyselect", "tidytable", "lubridate", "zoo", "ggplot2",
  "cowplot", "ggfx", "scales", "sf", "s2", "units", "terra", "tigris",
  "rmapshaper", "sbtools", "archive", "arrow", "jsonlite", "magick", "png",
  "webp", "cli", "systemfonts", "textshaping", "ragg", "rstudioapi"
))
```

`dataRetrieval` is installed separately: the pipeline uses `read_wateruse()` (in `fetch_wateruse_long()`) to pull the 2000-2020 Data Companion water-use data, which is only available in the **development version** of `dataRetrieval` (not on CRAN). Install it from GitHub:

``` r
# install.packages("remotes")
remotes::install_github("DOI-USGS/dataRetrieval", ref = "develop")
```

If a package is still missing when you run the pipeline, you will see an error like `Error : could not find packages zoo in library paths`; install it and re-run.

### Mapshaper

The pipeline calls the [mapshaper](https://github.com/mbloch/mapshaper) command-line tool directly (via `system()`) to simplify HUC12 boundaries and dissolve the hydrologic regions for the website. Install it with [Node.js](https://nodejs.org/) (also needed for the [website](#website)):

``` bash
npm install -g mapshaper
```

### Font setup

Maps and charts are rendered with **Source Sans 3**, set by `plot_font` in the plotting configs in [`0_config.R`](0_config.R). The pipeline registers the font's weights (Black, Regular, ExtraLight, and so on) through `systemfonts`, following the approach outlined [here](https://yjunechoe.github.io/posts/2021-06-24-setting-up-and-debugging-custom-fonts/), and stops with an error if the font is not installed. To set it up:

1.  Download Source Sans 3 from [Google Fonts](https://fonts.google.com/specimen/Source+Sans+3) (click "Download family", then use the files in the `static/` folder).
2.  Install the **static** `.ttf` files on your system (double-click each `.ttf` on macOS/Windows, or place them in `~/.local/share/fonts/` on Linux and run `fc-cache -f`).
3.  In RStudio ≥ 1.4, go to **Tools \> Global Options \> General \> Graphics** and set the Backend to **AGG** so the IDE preview also uses `ragg`.

### ScienceBase login {#sciencebase-login}

Most source data are downloaded from ScienceBase: the 2020 domestic, industrial, livestock, aquaculture, and mining data releases, the 1985-2015 historic water-use data, the HUC12 boundaries, and the HUC12-to-hydrologic-region crosswalk. These downloads use an authenticated ScienceBase session, so log in before running the pipeline:

1.  Confirm `.gitignore` includes `.Renviron` so your credentials are never committed (it does by default).
2.  Run `source("00_setup.R")`, or run its contents line by line.
3.  Enter your ScienceBase username when prompted. A browser window opens to <https://sciencebase.usgs.gov/manager/>; log in.
4.  Copy your API token: click the account drop-down (person icon) and click **Copy API Token**.
5.  Paste the token into the RStudio prompt.

`initialize_and_cache_sb()` then caches your username and token in the project `.Renviron`, so the pipeline can refresh the session in new R sessions for up to 10 hours. After that, re-run `source("00_setup.R")`.

### Website {#website}

The website is a [Vue 3](https://vuejs.org/) app built with [Vite](https://vite.dev/) in [`src/`](src/). To work on it locally, install [Node.js](https://nodejs.org/) and the site's dependencies from the repository root:

``` bash
npm install
```

## Running the pipeline

This repository is organized as a data pipeline built with the [`targets`](https://github.com/ropensci/targets) package, which tracks each step's status (up-to-date vs. out-of-date) and rebuilds only what is needed. Once the [Setup](#setup) steps above are complete, run [`targets::tar_make()`](https://docs.ropensci.org/targets/reference/tar_make.html) in the console to build the entire pipeline.

For more information on `targets`, see the [getting-started walkthrough](https://books.ropensci.org/targets/walkthrough.html) and the [Introduction to targets](https://carpentries-incubator.github.io/targets-workshop/) training.

### Verify your setup

Before running the full pipeline, confirm your installation by building a single lightweight target:

``` r
targets::tar_make(p2_conus_states_sf)
```

This downloads the U.S. state boundaries with `tigris` and should complete in under a minute. A successful build confirms that `targets` and the required R packages are installed correctly. To also confirm your ScienceBase login, build a small ScienceBase download such as `targets::tar_make(p1_crosswalk_csv)` before running the full `targets::tar_make()`.

### Code runtime

A first full run takes roughly 1 hour, most of it spent downloading the Data Companion and ScienceBase data and averaging the HUC12 values. After that, `tar_make()` only rebuilds the targets affected by your changes.

### Publishing web map assets to S3 {#publishing-web-map-assets-to-s3}

The website's interactive map layers (category webps, line/region/state geojson layers, the manifest, and the national timeseries json) are served from S3 rather than bundled with the site (`WaterUseMap.vue`, `WaterUseTrends.vue`, and `LearnMoreBubbles.vue` read them from `${VITE_APP_S3_PROD_URL}water-use-20/maps/`). When any of these outputs change, republish them so the site picks up the new files.

1.  Build the pipeline (or at least the `p3_web_*` targets) to regenerate the files under `3_visualize/out/maps/`:

    ``` r
    targets::tar_make()
    ```

2.  Install the [AWS CLI](https://aws.amazon.com/cli/), then authenticate with your own profile and export it so the AWS CLI uses it:

    ``` sh
    aws sso login --profile <your-profile>
    export AWS_PROFILE=<your-profile>
    ```

3.  Publish. The `p3_web_maps_s3` target is a production write, so it is wrapped in `tarchetypes::tar_skip()` with `skip = TRUE` in [`3_visualize.R`](3_visualize.R) and never runs on its own, even when called by name. Set `skip = FALSE`, then run it:

    ``` r
    targets::tar_make(p3_web_maps_s3)
    targets::tar_read(p3_web_maps_s3)   # the published CloudFront URL base
    ```

    It syncs the whole `3_visualize/out/maps/` directory to the prod website bucket with `sync_to_s3()`. Set `skip = TRUE` again afterward. The bucket and prefix are fixed in the target; only the AWS profile varies per user.

4.  CloudFront caches files, so the site may keep serving the old versions for a while. To refresh them immediately, create an invalidation for `/visualizations/water-use-20/maps/*`.

### Running the website locally

With the [website](#website) dependencies installed, start a local development server (uses the `test_tier` settings in `.env.test_tier`):

``` bash
npm run dev
```

The site reads its map and time series data from S3, so a local build shows whatever was last [published](#publishing-web-map-assets-to-s3).

## Limitations

- **Spatial coverage varies by category.** Most 2020 categories are modeled by watershed (HUC12) for the lower 48 states only. Mining and livestock also cover Alaska and Hawaii, and aquaculture is reported by state. The 1985-2020 time series is summed for the lower 48 states (plus DC) so it matches the lower-48 maps.
- **Proxy years for 2020.** No 2020 estimates exist for livestock or aquaculture, so livestock uses 2022 data and aquaculture uses 2023 data as proxies for 2020. Both are labeled as 2020 on the website and social media graphics, with the proxy noted in the captions
- **Withheld aquaculture values.** The U.S. Department of Agriculture, National Agricultural Statistics Service withheld aquaculture estimates for Delaware, Nevada, and North Dakota to avoid disclosing data for individual farms. These states show as "D" (no estimate) and are left out of aquaculture totals.
- **Methods differ between 1985-2015 and 2020.** The 1985-2015 values are compiled estimates by county; the 2020 values are modeled estimates by watershed. Part of the change between 2015 and 2020 reflects different methods, not only changes in water use. In 1985, aquaculture withdrawals are included in livestock; aquaculture is reported separately starting in 1990.
- **Domestic self-supply is assumed to be groundwater** in the 2020 total maps split by source.
- **Total water use maps exclude aquaculture**, since aquaculture is only available by state, not by watershed.
- **ScienceBase sessions expire.** The cached ScienceBase login lasts about 10 hours. A run that downloads from ScienceBase after that fails until you re-run `source("00_setup.R")` (see [ScienceBase login](#sciencebase-login)).
- **`dataRetrieval` development version required.** `read_wateruse()` is not yet on CRAN, so fetching the Data Companion data depends on the GitHub `develop` branch, which may change before release (see [R packages](#r-packages)).

## Repository organization

The pipeline runs in four phases. Each phase has a top-level script (`N_*.R`) that defines its `targets`, and a `N_*/src/` directory holding the functions those targets call. The website lives in `src/` and reads the pipeline's web outputs from S3.

**Phase 0** sets the configuration: ScienceBase item ids, data, plotting, and color settings for every map, chart, and web layer. **Phase 1** fetches the 2000-2020 Data Companion data (public supply, thermoelectric, irrigation), the 2020 ScienceBase data releases (domestic, industrial, livestock, aquaculture, mining), the 1985-2015 historic data, the HUC12 boundaries, and the HUC12-to-region crosswalk into `1_fetch/out/`. **Phase 2** averages each variable over its map years, joins the values to simplified HUC12 boundaries, sums the total water use layers, summarizes by hydrologic region, and builds the 1985-2020 time series and Sankey flows in `2_process/out/`. **Phase 3** renders the 16:9 maps, time series charts, Sankey diagram, and 4:5 social media graphics, and writes the website's map layers, shapes, manifest, and time series to `3_visualize/out/`.

**Top-level pipeline scripts**

- `_targets.R` defines the [targets pipeline](https://docs.ropensci.org/targets/index.html) and the global package/options setup.
- `00_setup.R` logs in to ScienceBase and caches the token (run once before the pipeline; see [ScienceBase login](#sciencebase-login)).
- `0_config.R` phase 0 ("config") — ScienceBase item ids and the `p0_*` configuration tibbles for data, maps, charts, social media, and web layers.
- `1_fetch.R` phase 1 ("fetch") — data-download targets.
- `2_process.R` phase 2 ("process") — data-processing targets.
- `3_visualize.R` phase 3 ("visualize") — map, chart, social media, and web-layer targets, plus the S3 publish target.

**`0_config/src/`** — setup functions.

- `sb_cache.R` initializes a ScienceBase session and caches the token in `.Renviron` (used by `00_setup.R`).

**`1_fetch/src/`** — data-fetch functions.

- `data_companion_helpers.R` pulls monthly water-use data from the National Water Availability Assessment Data Companion with `dataRetrieval::read_wateruse()` and writes one wide csv per variable.
- `sb_fetch_helpers.R` logs in to ScienceBase with cached credentials and downloads data release files, skipping files that are already up to date.
- `file_utils.R` lists and extracts files from downloaded archives.
- `prep_huc_sf.R` downloads the HUC boundaries and prepares HUC12 polygons.

**`2_process/src/`** — data-processing functions.

- `data_utils.R` munges the wide csvs, averages each variable over its map years, sums the total water use layers, and writes the regional summaries and plain-text summaries.
- `dom_data_utils.R` combines the domestic indoor and outdoor estimates into domestic totals.
- `spatial_utils.R` clips HUC12s to the U.S., lifts the Alaska and Hawaii insets toward the lower 48, and joins water use to HUC12 and state polygons.
- `timeseries_data_utils.R` combines the 1985-2015 county data with 2020 totals into the time series by category, source, and salinity, and writes their csvs and summaries.
- `sankey_data_utils.R` builds the 2020 source-to-use flows table for the Sankey diagram and filters tables to the lower 48.

**`3_visualize/src/`** — visualization functions.

- `plot_utils.R` builds the 16:9 maps (data layer, legend, title, locator map, and USGS logo) and registers the font variants.
- `locator_map.R` draws the orthographic globe locator maps.
- `timeseries_utils.R` builds the 1985-2020 stacked bar charts.
- `sankey_utils.R` lays out and draws the horizontal and vertical Sankey diagrams.
- `social_utils.R` composes the 4:5 social media graphics (map, legend, and time series).
- `web_utils.R` writes the website's map layers, outlines, hover shapes, manifest (legend styling and regional summaries), and time series json.
- `sync_to_s3.R` syncs a local folder to S3 with the AWS CLI.

**`3_visualize/in/`** — static image assets.

- `usgs_logo_black_for_4800_2700.png` USGS logo for the 16:9 maps.

**Outputs** (created when the pipeline runs)

- `1_fetch/out/` downloaded data: Data Companion wide csvs, ScienceBase data release files (in per-category folders), historic data by year, the HUC boundaries, and the region crosswalk.
- `2_process/out/` processed data: per-variable wide csvs, regional summaries (`*_by_region.csv`), plain-text summaries, the simplified HUC12 shapefiles, and the time series csvs.
- `3_visualize/out/` 16:9 maps (`*_average_*.png`, `totwd*_2020.png`, `aqwdftot_2023.png`), time series charts (`timeseries_*.png`), Sankey diagrams (`sankey_*.png`), social media graphics (`social_*.png`), and locator maps.
- `3_visualize/out/maps/` website assets published to S3: map layers (`wu_map_*.webp`), outlines and hover shapes (`*.geojson`), `wu_map_manifest.json`, and `wu_timeseries.json`.

**Website (`src/`)** — Vue 3 app built with Vite.

- `App.vue`, `main.js`, `router/`, and `views/` set up the app and page routing.
- `components/` holds the page sections, including `WaterUseMap.vue` (interactive map), `RankedBarChart.vue` (regional bar chart), `WaterUseTrends.vue` (1985-2020 time series), and `LearnMoreBubbles.vue`.
- `assets/text/` holds all site text (`text.js`), authors (`authors.js`), and references (`references.js`).
- `index.html`, `vite.config.mjs`, `package.json`, and `.env*` configure the build and the S3 data URL for each tier.

**Project files**

- `.gitignore`, `.gitlab/` (issue and merge request templates), `CODE_OF_CONDUCT.md`, `CONTRIBUTING.md`, `DISCLAIMER.md`, `LICENSE.md`, `README.md`, `USGS_ID_black.png`, and the `water-use-20.Rproj` [RStudio project file](https://r4ds.hadley.nz/workflow-scripts#projects).

## Expertise required

This code assumes the user is familiar with R and familiar with the [targets](https://books.ropensci.org/targets/) package (or willing to become acquainted with it). Working on the website also assumes familiarity with JavaScript and [Vue](https://vuejs.org/). No subject matter expertise is required to run the code.

## Contributing

Please read [CONTRIBUTING.md](CONTRIBUTING.md) for details on the process for submitting pull requests to us. Please read [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) for details on adhering by the [USGS Code of Scientific Conduct](https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/atoms/files/USGSCodeOfScientificConduc1.pdf).

## Built With

- [R](https://www.r-project.org/about.html) - data retrieval, processing, and visualization
- [mapshaper](https://github.com/mbloch/mapshaper) - HUC12 simplification and hydrologic region dissolves
- [Vue](https://vuejs.org/) and [Vite](https://vite.dev/) - website
- [D3](https://d3js.org/) - website charts

## Authors

- [**Elmera Azadpour**](https://www.usgs.gov/staff-profiles/elmera-azadpour) - *Data scientist/visualization specialist* - [USGS Water Mission Area](https://www.usgs.gov/mission-areas/water-resources)
- [**Althea Archer**](https://www.usgs.gov/staff-profiles/althea-a-archer) - *Data scientist* - [USGS Water Mission Area](https://www.usgs.gov/mission-areas/water-resources)

## License

This project is licensed under the Creative Commons CC0 1.0 Universal License - see the [LICENSE.md](LICENSE.md) file for details.

## Suggested Citation

In the spirit of open source, please cite any re-use of the source code stored in this repository. Below is the suggested citation:

> Azadpour E, Archer A. 2026. Water Use in the United States. U.S. Geological Survey software release. Reston, Va. [https://doi.org/[TBD]](https://doi.org/%5BTBD%5D){.uri}.

## Contact Information

If you have questions about this software, please contact Elmera Azadpour at [eazadpour\@usgs.gov](mailto:eazadpour@usgs.gov).

## Disclaimer

This software is preliminary or provisional and is subject to revision. It is being provided to meet the need for timely best science. The software has not received final approval by the U.S. Geological Survey (USGS). No warranty, expressed or implied, is made by the USGS or the U.S. Government as to the functionality of the software and related material nor shall the fact of release constitute any such warranty. The software is provided on the condition that neither the USGS nor the U.S. Government shall be held liable for any damages resulting from the authorized or unauthorized use of the software.

## Acknowledgments

- Thank you to [Cheryl Dieter](https://www.usgs.gov/staff-profiles/cheryl-dieter) and [Kurt McCoy](https://www.usgs.gov/staff-profiles/kurt-mccoy) for their subject matter expert review and guidance.

# References

DeCicco L, Hirsch R, Lorenz D, Read J, Walker J, Platt L, Watkins D, Blodgett D, Johnson M, Krall A, Stanish L, Zemmels J, Hinman E, Mahoney M (2025). *dataRetrieval: R packages for discovering and retrieving water data available from U.S. federal hydrologic web services*. [doi:10.5066/P9X4L3GE](https://doi.org/10.5066/P9X4L3GE).

Houston, N.A., Ransom, R.K., Dacurro, A.C., Rosecrans, C.Z., Martin, G.R., and Martin, D.J. (2026). Livestock water-use withdrawal estimates for 2022 by 12-digit hydrologic unit code, county, month, and year for the United States, excluding territories: U.S. Geological Survey data release. <https://doi.org/10.5066/P1YUVSRN>

Larsen, J.D., McCarthy, P.M., Ransom, R.K., Dieter, C., Niswonger, R.G., and Ely, C.P. (2025). Domestic self-supplied household locations, counts, and withdrawal estimates in the conterminous United States: model and dataset for decadal year 2020: U.S. Geological Survey data release. <https://doi.org/10.5066/P13BILQT>

Luukkonen, C.L., Buchwald, C.A., Chamberlin, C.A., Eng, L.E., Gorman Sanisaca, L.E., Haynes, J.V., Horwatich, J.A., Mccarthy, B.A., Miller, L.D., Read, A.L., Robinson, A.L., Saleh, D., Skinner, K.D., and Harris, M.A. (2026). Industrial water use for 2020 by county, HUC12, month, and year for the conterminous United States: U.S. Geological Survey data release. <https://doi.org/10.5066/P14WTLVD>

Martinez, A.J., Reddy, J.E., and Padilla, J.A. (2025). Crosswalk table between 12-digit hydrologic unit code (HUC12) and hydrologic region boundaries: U.S. Geological Survey data release. <https://doi.org/10.5066/P13XTCTM>

McShane, R.R., Scott, M.H., Grentzer, M.H., Houston, N.A., Kearns, M.R., Martin, G.R., and McDowell, J.S. (2026). Model outputs and model code for a mining water-use model, 2020, United States excluding territories: U.S. Geological Survey data release. <https://doi.org/10.5066/P13CH3KR>

Ransom, R.K., Houston, N.A., Dacurro, A.C., Martin, G.R., and Rosecrans, C.Z. (2026). Aquaculture water-use withdrawal estimates for 2013, 2018, and 2023 by state and year for the United States, excluding territories: U.S. Geological Survey data release. <https://doi.org/10.5066/P143KF7U>

Sleckman, M.J., Ross, J.C., and Cook, G.L. (2026). Water use data for various spatial scales in the United States, 1985-2015: U.S. Geological Survey data release. <https://doi.org/10.5066/P14Q6AVK>

U.S. Geological Survey (2025). USGS National Water Availability Assessment Data Companion website. <https://water.usgs.gov/nwaa-data/>

Van Metre, P.C., Qi, S., Deacon, J., Dieter, C., Driscoll, J.M., Fienen, M., Kenney, T., Lambert, P., Lesmes, D., Mason, C.A., Mueller-Solger, A., Musgrove, M., Painter, J., Rosenberry, D., Sprague, L., Tesoriero, A.J., Windham-Myers, L., and Wolock, D. (2020). Prioritizing river basins for intensive monitoring and assessment by the US Geological Survey. Environmental Monitoring and Assessment, v. 192, no. 7, article 458. <https://doi.org/10.1007/s10661-020-08403-1>
