# water-use-20

#### Font setup

The fonts approach used in this pipeline follows that outlined [here](https://yjunechoe.github.io/posts/2021-06-24-setting-up-and-debugging-custom-fonts/) \* To get it working you need to: \* Install `ragg`, `systemfonts` and `textshaping` packages \* In RStudio \>= 1.4, go to Tools \> Global Options \> General \> Graphics and set the Backend to AGG. \* Download [Source Sans 3](https://fonts.google.com/specimen/Source+Sans+3) and make sure to install the **static** font files in the `static` subfolder.

#### Mapshaper

To run this pipeline you will need a system installation of mapshaper: <https://github.com/mbloch/mapshaper>

#### ScienceBase login

To access controlled ScienceBase items, an additional step must be completed to authenticate a ScienceBase session before the targets pipeline is run.

1.  Ensure `.gitignore` includes a line for ".Renviron" to prevent credentials from being committed the the repository by git.
2.  Run the entire contents of `00_setup.R` either (1) interactively (i.e., line by line) or (2) by running `source("00_setup.R")`.
3.  You will be prompted to enter the token text by R/RStudio. A browser window should pop-up directing you to <https://sciencebase.usgs.gov/manager/> to login.
4.  Once logged in, copy your API token: click the account drop down button (person shaped icon) and click **Copy API Token**.
5.  Paste the API token into the RStudio popup.

Once the above steps are complete, `initialize_and_cache_sb()` will cache your username and token into the .Renviron file. From here, the pipeline should be able to use those cached credentials to re-initialize and refresh ScienceBase sessions in different R sessions for up to 10 hours.
