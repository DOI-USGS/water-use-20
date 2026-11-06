export default {
    pageTitle: "Water use in the<br>United States",
    intro: [
        "Since 1950, the USGS has regularly produced nationwide water-use data, creating one of the most comprehensive pictures of how water is used across the United States. Building on this rich historical record, these data give water managers a critical foundation to evaluate long-term trends, plan strategically, and identify and quantify water availability so they can design more adaptive, resilient water management strategies.",
        "An understanding of where, when, why, and how much water is withdrawn for human use is fundamental to understanding the Nation's water availability."
    ],
    // shown below the authorship section; update lastUpdated when the site changes
    published: "TBD",
    lastUpdated: "October 20, 2026",
    // display names for categories whose data name differs (data keys stay as-is)
    categoryLabels: {
        Domestic: "Domestic self-supply"
    },
    // aquaculture states with a "D" (withheld) value: list value, legend key, hover callout, footnote
    withheld: {
        value: "D",
        legend: "D: no estimate (withheld)",
        note: "No estimate. Estimated value withheld by the U.S. Department of Agriculture, National Agricultural Statistics Service to avoid disclosing data for an individual farm.",
        // fixed under the state list (not on hover) so the link can be clicked
        footnote: "D: no estimate; value withheld by USDA NASS. See <a href=\"https://www.sciencebase.gov/catalog/item/66e47bcdd34e1cc1f894ed3f\" target=\"_blank\">Ransom et al. 2026</a> for details."
    },
    components: {
        WaterUseMapSection: {
            heading: "Where water is withdrawn in the lower 48 states",
            paragraph1: "How we use water varies widely across the country. The following maps show the distribution of water use by category and hydrologic region. <b>Select a category</b> to see withdrawals for that use across the U.S., and <b>hover over a region</b> to highlight the region’s water use share.",
            caption: "Maps show total withdrawals from January 1 through December 31, 2020, in millions of gallons per day. Total withdrawals include both saline and freshwater. Most categories are modeled by watershed (HUC12) for the lower 48 U.S.; mining and livestock also include Alaska and Hawaii, and aquaculture is compiled by state (2018, as a proxy for 2020). Livestock uses 2022 estimates as a proxy for 2020. Regions are the USGS hydrologic regions, areas with similar hydrology and water availability concerns used in integrated water availability assessments (<a href=\"https://doi.org/10.1007/s10661-020-08403-1\" target=\"_blank\">Van Metre et al. 2020</a>)."
        },
        WaterUseTrendsSection: {
            heading: "Water use withdrawals through time",
            paragraph1: "For more than 70 years, USGS has delivered national water use information that makes U.S. water demand visible, comparable, and understandable across sectors and regions. Through USGS Water Use Circulars published on 5-yr cycles, downloadable datasets, and tools like the National Water Availability Assessment Data Companion, the USGS has turned raw accounting of withdrawals and consumptive use into a long-term, consistently organized record for agencies, communities, and the public. <b>Toggle the chart</b> below to split the total use into each category of use.",
            caption: "Timeseries showing total annual water use every 5 years from 1985 to 2020. This timeseries combines compiled estimates by county (1985-2015) and modeled estimates (2020) for the lower 48 U.S. Water use totals combine saline and freshwater. In the by-category view, each category has its own scale, and taller rows mean larger withdrawals. 1985 aquaculture withdrawals are included in livestock; aquaculture was reported separately starting in 1990. Water use data available prior to 1985 are not shown above given varying spatial scales and categories compared to data released from 1985 to 2020."
        },
        AccessingDataSection: {
            heading: "Accessing Water Use Data",
            paragraph1: "Monthly water use estimates for 2000 through 2020 are available for the three largest categories of use in the United States through the <a href=\"https://water.usgs.gov/nwaa-data/\" target=\"_blank\">National Water Availability Assessment Data Companion</a>. The remaining five categories have been released on ScienceBase by category: Domestic self-supplied (<a href=\"https://doi.org/10.5066/P13BILQT\" target=\"_blank\">Larsen et al. 2025</a>), industrial (<a href=\"https://doi.org/10.5066/P14WTLVD\" target=\"_blank\">Luukkonen et al. 2026</a>), livestock (<a href=\"https://doi.org/10.5066/P1YUVSRN\" target=\"_blank\">Houston et al. 2026</a>), aquaculture (<a href=\"https://doi.org/10.5066/P143KF7U\" target=\"_blank\">Ransom et al. 2026</a>), and mining (<a href=\"https://doi.org/10.5066/P13CH3KR\" target=\"_blank\">McShane et al. 2026</a>). Historic 1985 to 2015 aggregated water use data (county and watershed-level) are available through ScienceBase (<a href=\"https://doi.org/10.5066/P14Q6AVK\" target=\"_blank\">Sleckman et al. 2026</a>). Data from 1950 to 1980 are <a href=\"https://www.sciencebase.gov/catalog/item/584f00cee4b0260a373819db\" target=\"_blank\">available</a> by state, with varying categories estimated depending on the year. Learn more about <a href=\"https://www.usgs.gov/mission-areas/water-resources/science/accessing-water-use-data\" target=\"_blank\">accessing USGS water data</a>."
        },
        LearnMoreSection: {
            heading: "Learn more",
            paragraph1: "<b>Select a water use category</b> to learn more about water use in the United States.",
            // ids match the map layer ids so bubbles pick up each category's color
            links: [
                { id: "irrigation", label: "Irrigation", href: "https://www.usgs.gov/mission-areas/water-resources/science/irrigation-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/wss-wateruse-irrigation-center-pivot-spray.jpg" },
                { id: "thermoelectric", label: "Thermoelectric", href: "https://www.usgs.gov/mission-areas/water-resources/science/thermoelectric-power-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/pt-powerplant_0.jpg" },
                { id: "public_supply", label: "Public supply", href: "https://www.usgs.gov/mission-areas/water-resources/science/public-supply-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/IMG_2480.jpg" },
                { id: "industrial", label: "Industrial", href: "https://www.usgs.gov/mission-areas/water-resources/science/industrial-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/cressler-brunswickcellulose.jpg" },
                { id: "aquaculture", label: "Aquaculture", href: "https://www.usgs.gov/mission-areas/water-resources/science/aquaculture-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/ars-usda-k10598-1-catfish.jpg" },
                { id: "domestic", label: "Domestic self-supply", href: "https://www.usgs.gov/mission-areas/water-resources/science/domestic-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/wudo-homewell.jpg" },
                { id: "mining", label: "Mining", href: "https://www.usgs.gov/mission-areas/water-resources/science/mining-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/mining_drag_bucket.jpg" },
                { id: "livestock", label: "Livestock", href: "https://www.usgs.gov/mission-areas/water-resources/science/livestock-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/NRCSGA02034.jpg" }
            ]
        }
    }
}
