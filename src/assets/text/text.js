export default {
    pageTitle: "Water use in the<br>United States",
    components: {
        WaterUseMapSection: {
            heading: "Where is water withdrawn?",
            paragraph1: "Water is withdrawn for many uses, and where it is withdrawn depends on the use. <b>Select a category</b> to see withdrawals for that use across the United States.",
            caption: "Maps show 2020 withdrawals in millions of gallons per day, combining saline and freshwater. Most categories are modeled by watershed (HUC12) for the lower 48 U.S.; mining and livestock also include Alaska and Hawaii, and aquaculture is compiled by state (2018, as a proxy for 2020). Livestock uses 2022 estimates as a proxy for 2020. Bars show each hydrologic region's (or, for aquaculture, each state's) percent of the category total."
        },
        WaterUseTrendsSection: {
            heading: "How has water use changed?",
            paragraph1: "Total withdrawals have declined since the 1980s, even as the population has grown. <b>Toggle the chart</b> to split the total into each category of use.",
            caption: "Timeseries combines compiled estimates by county (1985-2015) and modeled estimates (2020) for the lower 48 U.S. Water use totals combine saline and freshwater. In the by-category view, each category has its own scale, and taller rows mean larger withdrawals. 1985 aquaculture withdrawals are included in livestock; aquaculture was reported separately starting in 1990."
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
                { id: "domestic", label: "Domestic", href: "https://www.usgs.gov/mission-areas/water-resources/science/domestic-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/wudo-homewell.jpg" },
                { id: "mining", label: "Mining", href: "https://www.usgs.gov/mission-areas/water-resources/science/mining-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/mining_drag_bucket.jpg" },
                { id: "livestock", label: "Livestock", href: "https://www.usgs.gov/mission-areas/water-resources/science/livestock-water-use", image: "https://d9-wret.s3.us-west-2.amazonaws.com/assets/palladium/production/s3fs-public/thumbnails/image/NRCSGA02034.jpg" }
            ]
        }
    }
}
