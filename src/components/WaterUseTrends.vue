<template>
  <div class="wu-trends">
    <div class="wu-trends-header">
      <h3>Water withdrawals, {{ yearRange }}</h3>
      <p>Annual total water use in millions of gallons per day across the lower 48 U.S.</p>
      <ToggleSwitch
        v-model="isFaceted"
        class="wu-trends-toggle"
        left-label="Total use"
        right-label="Use by category"
        left-color="var(--black-soft)"
        right-color="var(--black-soft)"
      />
    </div>
    <!-- category key; facet labels replace it in the by-category view -->
    <Transition name="legend-fade">
      <ul
        v-show="!isFaceted"
        class="wu-trends-legend"
        aria-hidden="true"
      >
        <li
          v-for="cat in categories"
          :key="cat.name"
        >
          <span
            class="swatch"
            :style="{ background: cat.color }"
          />
          {{ displayName(cat.name) }}
        </li>
      </ul>
    </Transition>
    <!-- screen reader version of the color key (the drawn key and tooltip are hidden from them) -->
    <div
      v-if="categories.length"
      class="sr-only"
    >
      <p v-if="!isFaceted">
        Chart legend: each bar is split into {{ categories.length }} water use categories, stacked from the bottom up in this order:
      </p>
      <p v-else>
        Chart legend: one row per water use category, each on its own scale, from top to bottom in this order:
      </p>
      <ul>
        <li
          v-for="cat in categories"
          :key="cat.name"
        >
          {{ displayName(cat.name) }}
        </li>
      </ul>
    </div>
    <div
      ref="chartContainer"
      class="wu-trends-chart"
    >
      <!-- bar value on hover -->
      <div
        v-show="tooltip"
        ref="tooltipEl"
        class="wu-trends-tooltip"
        :style="tooltip ? { left: `${tooltip.x}px`, top: `${tooltip.y}px`, color: tooltip.color } : {}"
        aria-hidden="true"
      >
        {{ tooltip?.text }}
      </div>
    </div>
  </div>
</template>

<script setup>
  import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue';
  import * as d3 from 'd3';
  import ToggleSwitch from '@/components/ToggleSwitch.vue';
  import text from '@/assets/text/text.js';

  // shown name for a category (data keys stay as-is, e.g. Domestic -> Domestic self-supply)
  const displayName = name => text.categoryLabels[name] ?? name;

  // written by R (p3_web_timeseries_json), published to S3
  const dataUrl = `${import.meta.env.VITE_APP_S3_PROD_URL}water-use-20/maps/wu_timeseries.json`;
  const duration = 800;
  // below this chart width, use the compact layout (matches the css breakpoint)
  const compactWidth = 600;
  // set from the chart width in initChart(); faceted view grows to one row per category
  let compact, margin, stackedHeight, facetMaxHeight, facetMinHeight, facetGap, barPadding;

  function setLayout(chartWidth) {
    compact = chartWidth < compactWidth;
    // left margin fits full-number ticks (e.g. 400,000) plus the rotated units title
    margin = { top: 30, right: compact ? 4 : 10, bottom: compact ? 34 : 40, left: compact ? 72 : 110 };
    stackedHeight = compact ? 380 : 520;
    // row heights scale with sqrt(category peak), clamped so small rows stay readable
    facetMaxHeight = compact ? 120 : 170;
    facetMinHeight = compact ? 34 : 44;
    // room for the category name above each row
    facetGap = compact ? 44 : 58;
    barPadding = compact ? 0.18 : 0.3;
  }

  const chartContainer = ref(null);
  const isFaceted = ref(false);
  const categories = ref([]);
  const years = ref([]);
  const tooltip = ref(null);
  const tooltipEl = ref(null);

  const yearRange = computed(() => years.value.length ? `${d3.min(years.value)} to ${d3.max(years.value)}` : '');

  let data, stacked, svg, width, resizeObserver;
  // full numbers (400,000), not SI (400k), which many readers don't know
  const formatAxis = d3.format(',');
  // fixed axis tops for facet rows (others round up from the data); labeled in thirds
  const facetAxisTop = { Irrigation: 150000 };
  // notes on 1985 bars in the by-category view: 1985 reported aquaculture within livestock
  const facetGapNotes = [
    { category: 'Aquaculture', year: 1985, lines: ['Included in', 'livestock'] },
    // white so it reads on the bar; smaller on phones so "aquaculture" fits in the narrow bar
    { category: 'Livestock', year: 1985, lines: ['Includes', 'aquaculture'], color: '#ffffff', compactSize: '0.6rem' }
  ];
  const formatTotal = d3.format(',.0f');
  const formatTooltip = d3.format(',.0f');
  // y-axis units, shown as a rotated title in both views
  const yAxisTitle = 'Million gallons per day';

  // peak value per category, in category order
  function categoryMaxes() {
    return categories.value.map(cat => d3.max(data.filter(d => d.category === cat.name), d => d.mgd) || 1);
  }

  // facet row heights: bigger categories get taller rows, on a sqrt scale
  function facetHeights() {
    const maxes = categoryMaxes();
    const overall = d3.max(maxes);
    return maxes.map(m => Math.max(facetMinHeight, facetMaxHeight * Math.sqrt(m / overall)));
  }

  // chart height in either view
  function innerHeight(faceted) {
    return faceted
      ? d3.sum(facetHeights()) + (categories.value.length - 1) * facetGap
      : stackedHeight - margin.top - margin.bottom;
  }

  // top of each category's facet row
  function facetTop(i) {
    return d3.sum(facetHeights().slice(0, i)) + i * facetGap;
  }

  // Build the svg + all marks once; positions are set by render()
  function initChart() {
    d3.select(chartContainer.value).selectAll('svg').remove();
    width = chartContainer.value.clientWidth;
    setLayout(width);

    svg = d3.select(chartContainer.value)
      .append('svg')
      .attr('width', width)
      .attr('height', stackedHeight)
      .attr('role', 'img')
      .attr('aria-label', 'Bar chart of total U.S. water withdrawals every five years from 1985 to 2020, stacked by category. Toggle to split the bars into one row per category.');

    const bounds = svg.append('g')
      .attr('transform', `translate(${margin.left}, ${margin.top})`);

    bounds.append('g').attr('class', 'y-axis-total');
    bounds.append('g').attr('class', 'x-axis');
    bounds.append('g').attr('class', 'facet-axes');
    bounds.append('g').attr('class', 'bars');
    bounds.append('g').attr('class', 'totals');
    bounds.append('g').attr('class', 'facet-labels');
    bounds.append('g').attr('class', 'facet-notes');
    svg.append('text')
      .attr('class', 'chart-text y-axis-title')
      .attr('text-anchor', 'middle')
      .attr('transform', 'rotate(-90)')
      .attr('y', compact ? 10 : 16)
      .text(yAxisTitle);

    render(false, 0);
  }

  // Position everything for the stacked (total) or faceted (by category) view
  function render(faceted, t = duration) {
    const cats = categories.value;
    const innerW = width - margin.left - margin.right;
    const innerH = innerHeight(faceted);
    const transition = d3.transition().duration(t);

    svg.transition(transition)
      .attr('height', innerH + margin.top + margin.bottom);

    // units title centered on the plot height (rotated, so x is the negative y)
    svg.select('.y-axis-title')
      .transition(transition)
      .attr('x', -(margin.top + innerH / 2));

    const x = d3.scaleBand()
      .domain(years.value)
      .range([0, innerW])
      .padding(barPadding);

    const yTotal = d3.scaleLinear()
      .domain([0, d3.max(stacked, layer => d3.max(layer, d => d[1]))])
      .nice()
      .range([innerH, 0]);

    // one free y scale per category, so small categories stay readable
    const heights = facetHeights();
    const maxes = categoryMaxes();
    const yFacet = new Map(cats.map((cat, i) => {
      const top = facetAxisTop[cat.name];
      const scale = d3.scaleLinear().domain([0, top ?? maxes[i]])
        .range([facetTop(i) + heights[i], facetTop(i)]);
      if (!top) scale.nice();
      return [cat.name, scale];
    }));

    const bounds = svg.select('g');

    // x axis sits under the bars in either view
    bounds.select('.x-axis')
      .transition(transition)
      .attr('transform', `translate(0, ${innerH})`)
      .call(d3.axisBottom(x).tickSize(0).tickPadding(10))
      .call(g => g.select('.domain').remove())
      .selectAll('text')
      .attr('class', 'chart-text');

    // shared y axis + gridlines, stacked view only
    bounds.select('.y-axis-total')
      .transition(transition)
      .style('opacity', faceted ? 0 : 1)
      .call(d3.axisLeft(yTotal).ticks(5).tickFormat(formatAxis).tickSizeInner(-innerW).tickSizeOuter(0))
      .call(g => g.select('.domain').remove())
      .call(g => g.selectAll('.tick line').attr('stroke', '#e4e4e4'))
      .selectAll('text')
      .attr('class', 'chart-text');

    // small per-category axes, faceted view only
    bounds.select('.facet-axes')
      .selectAll('g.facet-axis')
      .data(cats, d => d.name)
      .join('g')
      .attr('class', 'facet-axis')
      .each(function (cat) {
        d3.select(this)
          .call(d3.axisLeft(yFacet.get(cat.name))
            .ticks(2)
            .tickValues(facetAxisTop[cat.name] ? d3.range(0, facetAxisTop[cat.name] + 1, facetAxisTop[cat.name] / 3) : null)
            .tickFormat(formatAxis).tickSizeInner(-innerW).tickSizeOuter(0))
          .call(g => g.select('.domain').remove())
          .call(g => g.selectAll('.tick line').attr('stroke', '#e4e4e4'))
          .selectAll('text')
          .attr('class', 'chart-text');
      })
      .transition(transition)
      .style('opacity', faceted ? 1 : 0);

    // bars: one group per category, one rect per year
    bounds.select('.bars')
      .selectAll('g.category')
      .data(stacked, d => d.key)
      .join('g')
      .attr('class', 'category')
      .attr('fill', d => cats.find(c => c.name === d.key).color)
      .selectAll('rect')
      .data(d => d.map(v => ({ key: d.key, year: v.data[0], y0: v[0], y1: v[1] })), d => d.year)
      .join('rect')
      .attr('x', d => x(d.year))
      .attr('width', x.bandwidth())
      .on('mouseenter mousemove', showTooltip)
      .on('mouseleave', () => { tooltip.value = null; })
      .transition(transition)
      .attr('y', d => faceted ? yFacet.get(d.key)(d.y1 - d.y0) : yTotal(d.y1))
      .attr('height', d => faceted
        ? yFacet.get(d.key)(0) - yFacet.get(d.key)(d.y1 - d.y0)
        : yTotal(d.y0) - yTotal(d.y1));

    // yearly totals above the stacked bars
    const totals = d3.rollups(data, v => d3.sum(v, d => d.mgd), d => d.year);
    bounds.select('.totals')
      .selectAll('text')
      .data(totals, d => d[0])
      .join('text')
      .attr('class', 'chart-text total-label')
      .attr('text-anchor', 'middle')
      .attr('x', d => x(d[0]) + x.bandwidth() / 2)
      .text(d => formatTotal(d[1]))
      .transition(transition)
      .attr('y', d => yTotal(d[1]) - 8)
      .style('opacity', faceted ? 0 : 1);

    // category names above each facet
    bounds.select('.facet-labels')
      .selectAll('text')
      .data(cats, d => d.name)
      .join('text')
      .attr('class', 'facet-label')
      .attr('x', 0)
      .attr('fill', d => d3.color(d.color).darker(0.6))
      .text(d => displayName(d.name))
      .transition(transition)
      .attr('y', (d, i) => facetTop(i) - 12)
      .style('opacity', faceted ? 1 : 0);

    // notes, centered in the bar's slot of the facet row (on top of the bar when there is one)
    bounds.select('.facet-notes')
      .selectAll('text')
      .data(facetGapNotes.filter(n => cats.some(c => c.name === n.category)), d => `${d.category}-${d.year}`)
      .join('text')
      .attr('class', 'chart-text facet-note')
      // inline style so a per-note color overrides the css grey
      .style('fill', d => d.color ?? null)
      .style('font-size', d => compact && d.compactSize ? d.compactSize : null)
      .attr('text-anchor', 'middle')
      .attr('dominant-baseline', 'middle')
      .each(function (d) {
        const xMid = x(d.year) + x.bandwidth() / 2;
        // one tspan per line, offset so the block is centered on the row
        d3.select(this)
          .selectAll('tspan')
          .data(d.lines)
          .join('tspan')
          .attr('x', xMid)
          .attr('dy', (line, i) => i === 0 ? `${-(d.lines.length - 1) / 2 * 1.1}em` : '1.1em')
          .text(line => line);
      })
      .transition(transition)
      .attr('y', d => {
        const i = cats.findIndex(c => c.name === d.category);
        return facetTop(i) + facetHeights()[i] / 2;
      })
      .style('opacity', faceted ? 1 : 0);
  }

  // category + value in the total view, value only in the by-category view
  function showTooltip(event, d) {
    const cat = categories.value.find(c => c.name === d.key);
    const value = `${formatTooltip(d.y1 - d.y0)} mgd`;
    const [px, py] = d3.pointer(event, chartContainer.value);
    tooltip.value = {
      x: px,
      y: py,
      color: d3.color(cat.color).darker(1.5).formatHex(),
      text: isFaceted.value ? value : `${displayName(d.key)}: ${value}`
    };
    // once rendered, keep the centered tooltip inside the chart on both sides
    nextTick(() => {
      if (!tooltip.value || !tooltipEl.value) return;
      const half = tooltipEl.value.offsetWidth / 2;
      tooltip.value.x = Math.min(Math.max(px, half), width - half);
    });
  }

  watch(isFaceted, faceted => {
    tooltip.value = null;
    render(faceted);
  });

  onMounted(async () => {
    try {
      const json = await d3.json(dataUrl);
      categories.value = json.categories;
      years.value = json.years;
      data = json.values;
      // stack in category order (first at the bottom); aquaculture has no 1985 value
      stacked = d3.stack()
        .keys(json.categories.map(d => d.name))
        .value(([, byCat], key) => byCat.get(key)?.mgd ?? 0)(
          d3.index(data, d => d.year, d => d.category)
        );
      initChart();

      // redraw at the new width, keeping the current view
      resizeObserver = new ResizeObserver(() => {
        if (chartContainer.value.clientWidth !== width) {
          initChart();
          if (isFaceted.value) render(true, 0);
        }
      });
      resizeObserver.observe(chartContainer.value);
    } catch (error) {
      console.error('Error loading water use time series:', error);
    }
  });

  onBeforeUnmount(() => resizeObserver?.disconnect());
</script>

<style scoped lang="scss">
  // note: 1rem = 10px in this template (body text is 2rem)
  .wu-trends {
    max-width: 1100px;
    margin: 0 auto;
  }
  .wu-trends-header {
    text-align: center;
    h3 {
      margin: 0;
      font-size: 2.6rem;
    }
    p {
      margin: 0.5rem 0 2rem 0;
      padding: 0;
      font-size: 1.7rem;
      color: #555555;
    }
  }
  .wu-trends-toggle {
    justify-content: center;
    font-size: 1.8rem;
    margin-bottom: 2.4rem;
  }
  // read by screen readers but not shown
  .sr-only {
    position: absolute;
    width: 1px;
    height: 1px;
    margin: -1px;
    padding: 0;
    overflow: hidden;
    clip: rect(0 0 0 0);
    white-space: nowrap;
    border: 0;
  }
  .wu-trends-legend {
    display: flex;
    flex-wrap: wrap;
    justify-content: center;
    gap: 0.6rem 2rem;
    list-style: none;
    margin: 0 0 1.6rem 0;
    padding: 0;
    font-size: 1.6rem;
    li {
      display: inline-flex;
      align-items: center;
      gap: 0.6rem;
    }
    .swatch {
      width: 1.6rem;
      height: 1.6rem;
    }
  }
  .wu-trends-chart {
    position: relative;
    width: 100%;
  }
  .wu-trends-tooltip {
    position: absolute;
    transform: translate(-50%, calc(-100% - 12px));
    padding: 0.5rem 1rem;
    background: #ffffff;
    border: 1px solid #d0d0d0;
    border-radius: 0.4rem;
    box-shadow: 0 2px 6px rgba(0, 0, 0, 0.15);
    font-size: 1.6rem;
    font-weight: 700;
    white-space: nowrap;
    pointer-events: none;
    z-index: 1;
  }
  .legend-fade-enter-active,
  .legend-fade-leave-active {
    transition: opacity 300ms ease;
  }
  .legend-fade-enter-from,
  .legend-fade-leave-to {
    opacity: 0;
  }
  // axis lines off (gridlines only); hidden in css so they never flash mid-transition
  :deep(.domain) {
    display: none;
  }
  :deep(.chart-text) {
    font-size: 1.5rem;
    fill: #333333;
  }
  :deep(.total-label) {
    font-size: 1.4rem;
    fill: #1b1b1b;
  }
  :deep(.y-axis-title) {
    font-size: 1.5rem;
    fill: #555555;
  }
  :deep(.facet-label) {
    font-size: 1.7rem;
    font-weight: 700;
  }
  :deep(.facet-note) {
    font-size: 1.3rem;
    font-style: italic;
    fill: #555555;
    // let hovers reach the bar underneath, so its tooltip still shows
    pointer-events: none;
  }
  @media screen and (max-width: 600px) {
    :deep(.chart-text) {
      font-size: 1.2rem;
    }
    // full-number totals (e.g. 392,813) fit the narrow phone bars at this size
    :deep(.total-label) {
      font-size: 0.95rem;
    }
    :deep(.y-axis-title) {
      font-size: 1.2rem;
    }
    :deep(.facet-label) {
      font-size: 1.4rem;
    }
    // after .chart-text so it wins
    :deep(.facet-note) {
      font-size: 0.9rem;
    }
  }
</style>
