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
            caption: "Timeseries combines compiled estimates by county (1985-2015) and modeled estimates (2020) for the lower 48 U.S. Water use totals combine saline and freshwater. In the by-category view, each category has its own scale, and taller rows mean larger withdrawals."
        }
    }
}
