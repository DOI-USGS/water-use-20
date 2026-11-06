<template>
  <div class="wu-map">
    <!-- category switcher -->
    <div
      class="wu-map-buttons"
      role="group"
      aria-label="Water use category"
    >
      <button
        v-for="layer in layers"
        :key="layer.id"
        type="button"
        class="wu-map-button"
        :class="{ active: layer.id === activeId }"
        :style="{ '--swatch': layer.colors[1], '--swatch-dark': layer.colors[2] }"
        :aria-pressed="layer.id === activeId"
        @mouseenter="mountLayer(layer.id)"
        @focus="mountLayer(layer.id)"
        @click="activeId = layer.id"
      >
        {{ layer.label }}
      </button>
    </div>

    <div
      v-if="activeLayer"
      class="wu-map-heading"
    >
      <!-- one title for the map + bar chart -->
      <h3>{{ activeLayer.label }} withdrawals by {{ hoverNoun }}, {{ activeLayer.year }}</h3>
      <p>Map of {{ activeLayer.year }} withdrawals by {{ activeLayer.spatialUnit }}. Bars show each {{ hoverNoun }}’s percentage of the {{ totalLabel }}. Hover over a {{ hoverNoun }} to see its share.</p>
    </div>

    <div class="wu-map-body">
      <div class="wu-map-figure">
        <!-- raster layers stacked in one svg, vector lines + hover shapes on top -->
        <svg
          v-if="frame"
          class="wu-map-svg"
          :style="{ '--line-color': lineColors[activeId] ?? '#ffffff' }"
          :viewBox="viewBox"
          role="img"
          :aria-label="activeLayer ? `Map of ${activeLayer.label.toLowerCase()} water withdrawals across the United States, ${activeLayer.year}` : ''"
          @mouseleave="hoveredId = null"
        >
          <!-- split layers (e.g. mining): land base, then state lines, then data -->
          <image
            v-for="layer in mountedLayers.filter(d => d.base)"
            :key="`${layer.id}-base`"
            :href="`${mapsPath}${layer.base}`"
            x="0"
            y="0"
            :width="frame.width"
            :height="frame.height"
            class="wu-map-layer"
            :class="{ visible: layer.id === activeId }"
            aria-hidden="true"
          />
          <template v-if="activeLayer?.base">
            <path
              v-for="line in visibleLines"
              :key="`below-${line.region}-${line.type}`"
              :d="line.d"
              :class="`wu-map-${line.type}`"
              aria-hidden="true"
            />
          </template>
          <!-- only layers that have been shown or preloaded are mounted -->
          <image
            v-for="layer in mountedLayers"
            :key="layer.id"
            :href="`${mapsPath}${layer.file}`"
            x="0"
            y="0"
            :width="frame.width"
            :height="frame.height"
            class="wu-map-layer"
            :class="{ visible: layer.id === activeId }"
            aria-hidden="true"
            @load="layer.id === activeId && preloadLayers()"
          />
          <!-- dims everything but the hovered area -->
          <path
            v-for="shape in hoverShapes"
            :key="`${hoverType}-${shape.id}`"
            :d="shape.d"
            class="wu-map-hover"
            :class="{ dimmed: hoveredId && shape.id !== hoveredId }"
            aria-hidden="true"
            @mouseenter="hoveredId = shape.id"
            @click="hoveredId = shape.id"
          />
          <template v-if="!activeLayer?.base">
            <path
              v-for="line in visibleLines"
              :key="`${line.region}-${line.type}`"
              :d="line.d"
              :class="`wu-map-${line.type}`"
              aria-hidden="true"
            />
          </template>
          <!-- region boundaries over state lines, for orientation before hovering -->
          <!-- all casings first so they don't cut across neighboring white lines -->
          <template v-if="hoverType === 'region'">
            <path
              v-for="shape in hoverShapes"
              :key="`region-casing-${shape.id}`"
              :d="shape.d"
              class="wu-map-region-casing"
              :class="{ akhi: Number(shape.akhi) }"
              aria-hidden="true"
            />
            <path
              v-for="shape in hoverShapes"
              :key="`region-line-${shape.id}`"
              :d="shape.d"
              class="wu-map-region"
              :class="{ akhi: Number(shape.akhi) }"
              aria-hidden="true"
            />
          </template>
          <g
            v-if="hoveredShape"
            aria-hidden="true"
          >
            <path
              :d="hoveredShape.d"
              class="wu-map-hover-outline"
              :class="{ akhi: hoverType === 'region' && Number(hoveredShape.akhi) }"
            />
          </g>
        </svg>

        <!-- continuous log legend, matching the R color scale -->
        <!-- screen reader version of the legend below (the drawn legend is hidden from them) -->
        <div
          v-if="activeLayer"
          class="sr-only"
        >
          <p>
            Map legend: total {{ activeLayer.year }} withdrawals, in {{ units }}, on a logarithmic color scale. Darker colors mean larger withdrawals.
          </p>
          <ul>
            <li
              v-for="(tick, i) in legendTicks"
              :key="tick.label"
            >
              {{ tick.srLabel }}<template v-if="i === 0">, lightest color</template><template v-else-if="i === legendTicks.length - 1">, darkest color</template>
            </li>
            <li v-if="withheldRows.length">
              White, {{ text.withheld.legend }}
            </li>
          </ul>
        </div>
        <div
          v-if="activeLayer"
          class="wu-map-legend"
          aria-hidden="true"
        >
          <p class="legend-title">
            Total {{ activeLayer.year }} withdrawals, in {{ units }}
          </p>
          <div
            class="legend-bar"
            :style="{ background: `linear-gradient(to right, ${activeLayer.colors.join(', ')})` }"
          />
          <div class="legend-ticks">
            <span
              v-for="tick in legendTicks"
              :key="tick.label"
              class="legend-tick"
              :class="{ 'edge-start': tick.pct === 0, 'edge-end': tick.pct === 100 }"
              :style="{ left: `${tick.pct}%` }"
            >
              {{ tick.label }}
            </span>
          </div>
          <!-- white states have a withheld value, which isn't on the color ramp -->
          <p
            v-if="withheldRows.length"
            class="legend-withheld"
          >
            <span class="legend-swatch" />
            {{ text.withheld.legend }}
          </p>
        </div>
      </div>

      <!-- share of the category total by region (or state) -->
      <RankedBarChart
        v-if="activeLayer"
        class="wu-map-bars"
        :rows="barRows"
        :highlight-row="hoveredRow"
        :highlight-id="hoveredId"
        :total="activeLayer.summary.total"
        :total-label="totalLabel"
        :color="activeLayer.colors[1]"
        :highlight-color="activeLayer.colors[2]"
        :note="barNote"
        :withheld-value="text.withheld.value"
        :withheld-note="text.withheld.note"
        :withheld-footnote="text.withheld.footnote"
        @hover="id => hoveredId = id"
      />
    </div>
  </div>
</template>

<script setup>
  import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue';
  import * as d3 from 'd3';
  import RankedBarChart from '@/components/RankedBarChart.vue';
  import text from '@/assets/text/text.js';

  // R writes the layers + manifest here (p3_web_* targets), published to S3
  const mapsPath = `${import.meta.env.VITE_APP_S3_PROD_URL}water-use-20/maps/`;
  // svg width in viewBox units; height follows the frame aspect
  const frameWidth = 1000;
  // state lines default to white; gray where the low end of the palette is near-white
  const lineColors = { mining: '#9a9a9a' };
  // layers that show AK/HI data but skip their outline
  const noAkhiOutline = ['mining'];
  // states are many; show the top ones (plus the hovered state)
  const maxStateRows = 18;

  const layers = ref([]);
  const lines = ref([]);
  const shapes = ref({ region: [], state: [] });
  const units = ref('');
  const frame = ref(null);
  // phone layout: crop the map to what the active layer shows (matches the css breakpoint)
  const compactQuery = '(max-width: 600px)';
  const isCompact = ref(false);
  let mediaQuery;
  const updateCompact = () => { isCompact.value = mediaQuery.matches; };
  const activeId = ref(null);
  const hoveredId = ref(null);

  // layers get an <image> once shown, hovered, or preloaded, so the page
  // doesn't fetch every category's image up front
  const mountedIds = ref([]);
  const mountLayer = id => {
    if (!mountedIds.value.includes(id)) mountedIds.value.push(id);
  };
  const mountedLayers = computed(() => layers.value.filter(d => mountedIds.value.includes(d.id)));

  // after the first layer loads, fetch the rest one at a time in the background
  let preloadStarted = false;
  const loadImage = src => new Promise(resolve => {
    const img = new Image();
    img.onload = img.onerror = resolve;
    img.src = src;
  });
  async function preloadLayers() {
    if (preloadStarted || navigator.connection?.saveData) return;
    preloadStarted = true;
    for (const layer of layers.value) {
      if (mountedIds.value.includes(layer.id)) continue;
      const files = [layer.base, layer.file].filter(Boolean);
      await Promise.all(files.map(f => loadImage(`${mapsPath}${f}`)));
      mountLayer(layer.id);
    }
  }

  const activeLayer = computed(() => layers.value.find(d => d.id === activeId.value));
  const hoverType = computed(() => activeLayer.value?.summary.hover ?? 'region');
  const hoverNoun = computed(() => hoverType.value);
  const totalLabel = computed(() => activeLayer.value?.akhi ? 'U.S. total' : 'lower 48 total');

  // AK/HI outlines + hover shapes only for layers that include them
  const visibleLines = computed(() => lines.value.filter(d =>
    d.region === 'conus' || (activeLayer.value?.akhi && !noAkhiOutline.includes(activeId.value))
  ));
  const hoverShapes = computed(() => {
    const ids = new Set(activeLayer.value?.summary.rows.map(d => d.id));
    return shapes.value[hoverType.value].filter(d => ids.has(d.id));
  });
  const hoveredShape = computed(() => hoverShapes.value.find(d => d.id === hoveredId.value));
  const hoveredRow = computed(() => activeLayer.value?.summary.rows.find(d => d.id === hoveredId.value) ?? null);

  const barRows = computed(() => {
    if (!activeLayer.value) return [];
    const rows = activeLayer.value.summary.rows;
    if (hoverType.value !== 'state') return rows;
    // top states by value, then the withheld ("D") states, which have no value to rank
    const top = [...rows.filter(d => !d.withheld).slice(0, maxStateRows), ...withheldRows.value];
    // keep a hovered state visible even if it's outside the top list
    return hoveredRow.value && !top.includes(hoveredRow.value) ? [...top, hoveredRow.value] : top;
  });
  const withheldRows = computed(() => activeLayer.value?.summary.rows.filter(d => d.withheld) ?? []);
  const barNote = computed(() => hoverType.value === 'state'
    ? `Top ${maxStateRows} states shown${withheldRows.value.length ? `, plus states with withheld (${text.withheld.value}) values` : ''}.`
    : '');

  watch(activeId, id => {
    hoveredId.value = null;
    mountLayer(id);
  });

  const formatValue = d3.format(',~g');

  // both limits, plus the R breaks and powers of 10 between them, on the log scale;
  // values below the low limit (incl. 0) get the lowest color, so it's labeled 0 (as in the social maps)
  const legendTicks = computed(() => {
    if (!activeLayer.value) return [];
    const [lo, hi] = activeLayer.value.limits;
    const scale = d3.scaleLog().domain([lo, hi]).range([0, 100]);
    const powers = d3.range(Math.floor(Math.log10(lo)) + 1, Math.ceil(Math.log10(hi))).map(e => 10 ** e);
    const inner = [...new Set([...powers, ...(activeLayer.value.breaks ?? [])])]
      .filter(v => v > lo && v < hi)
      .sort((a, b) => a - b);
    // srLabel spells out "≥" for screen readers
    return [
      { pct: 0, label: '0', srLabel: '0' },
      ...inner.map(v => ({ pct: scale(v), label: formatValue(v), srLabel: formatValue(v) })),
      { pct: 100, label: `≥${formatValue(hi)}`, srLabel: `${formatValue(hi)} or more` }
    ];
  });

  // full shared frame on desktop; on phones, zoom to the lower 48 (or + AK/HI) so the map is centered
  const viewBox = computed(() => {
    const full = `0 0 ${frame.value.width} ${frame.value.height}`;
    if (!isCompact.value || !lines.value.length) return full;
    const shown = lines.value.filter(d => d.region === 'conus' || activeLayer.value?.akhi);
    const x0 = d3.min(shown, d => d.bounds[0][0]);
    const y0 = d3.min(shown, d => d.bounds[0][1]);
    const x1 = d3.max(shown, d => d.bounds[1][0]);
    const y1 = d3.max(shown, d => d.bounds[1][1]);
    const pad = 0.02 * (x1 - x0);
    return `${x0 - pad} ${y0 - pad} ${x1 - x0 + 2 * pad} ${y1 - y0 + 2 * pad}`;
  });

  onBeforeUnmount(() => mediaQuery?.removeEventListener('change', updateCompact));

  onMounted(async () => {
    mediaQuery = window.matchMedia(compactQuery);
    updateCompact();
    mediaQuery.addEventListener('change', updateCompact);
    try {
      const manifest = await d3.json(`${mapsPath}wu_map_manifest.json`);
      const [xmin, ymin, xmax, ymax] = manifest.bbox;
      const k = frameWidth / (xmax - xmin);
      frame.value = { width: frameWidth, height: (ymax - ymin) * k };

      units.value = manifest.units;
      layers.value = manifest.layers.map(d => ({
        ...d,
        label: text.categoryLabels[d.label] ?? d.label,
        spatialUnit: d.spatial_unit
      }));
      activeId.value = layers.value[0].id;

      // projected meters -> svg units, same frame as the pngs
      const projection = d3.geoIdentity()
        .reflectY(true)
        .scale(k)
        .translate([-xmin * k, ymax * k]);
      const path = d3.geoPath(projection);
      const toPaths = geo => geo.features.map(f => ({
        ...f.properties, id: String(f.properties.id), d: path(f), bounds: path.bounds(f)
      }));

      // loaded separately so a missing hover file doesn't also drop the state lines
      lines.value = toPaths(await d3.json(`${mapsPath}${manifest.lines}`));
      const [regionGeo, stateGeo] = await Promise.all([
        d3.json(`${mapsPath}${manifest.shapes.region}`),
        d3.json(`${mapsPath}${manifest.shapes.state}`)
      ]);
      shapes.value = { region: toPaths(regionGeo), state: toPaths(stateGeo) };
    } catch (error) {
      console.error('Error loading water use map:', error);
    }
  });
</script>

<style scoped lang="scss">
  // note: 1rem = 10px in this template (body text is 2rem)
  .wu-map {
    max-width: 1500px;
    margin: 0 auto;
  }
  // 4 x 2 grid of categories
  .wu-map-buttons {
    display: grid;
    grid-template-columns: repeat(4, 1fr);
    gap: 1rem;
    max-width: 900px;
    margin: 0 auto var(--space-block) auto;
  }
  .wu-map-button {
    display: inline-flex;
    align-items: center;
    justify-content: center;
    gap: 0.8rem;
    padding: 0.8rem 1.2rem;
    border: 1px solid #c8c8c8;
    border-radius: 999px;
    background: #ffffff;
    color: #1b1b1b;
    font: inherit;
    font-size: 1.8rem;
    cursor: pointer;
    // thicker ring via shadow so the button doesn't shift size
    &:hover {
      border-color: var(--swatch);
      box-shadow: 0 0 0 1.5px var(--swatch);
      color: var(--swatch-dark);
      font-weight: 700;
    }
    &.active {
      background: var(--swatch);
      border-color: var(--swatch);
      color: #ffffff;
      font-weight: 600;
    }
  }
  .wu-map-heading {
    text-align: center;
    margin-bottom: 2.4rem;
    h3 {
      margin: 0;
      font-size: 2.6rem;
    }
    p {
      margin: 0.5rem 0 0 0;
      padding: 0;
      font-size: 1.7rem;
      color: #555555;
    }
  }
  // map left, bars right on wide screens
  .wu-map-body {
    display: grid;
    grid-template-columns: 1fr;
    gap: var(--space-block);
  }
  @media screen and (min-width: 1024px) {
    .wu-map-body {
      grid-template-columns: minmax(0, 1.9fr) minmax(0, 1fr);
      // bar panel stretches to the map + legend height
      align-items: stretch;
      column-gap: 5rem;
    }
  }
  .wu-map-svg {
    display: block;
    width: 100%;
    height: auto;
  }
  .wu-map-layer {
    opacity: 0;
    transition: opacity 400ms ease;
    &.visible {
      opacity: 1;
    }
  }
  // gray out everything but the hovered area (as in the water-availability site)
  .wu-map-hover {
    fill: #d3d3d3;
    fill-opacity: 0;
    stroke: none;
    cursor: pointer;
    transition: fill-opacity 200ms ease;
    &.dimmed {
      fill-opacity: 0.8;
    }
  }
  // white edge on the un-dimmed area, a touch heavier than the region lines
  .wu-map-hover-outline {
    fill: none;
    stroke: #ffffff;
    stroke-width: 2.4;
    stroke-linejoin: round;
    pointer-events: none;
    // AK/HI regions (mining, livestock) are small; full width swamps them
    &.akhi {
      stroke-width: 1.4;
    }
  }
  // white, heavier than the state lines; faint dark casing keeps it visible on pale areas
  .wu-map-region {
    fill: none;
    stroke: #ffffff;
    stroke-width: 2;
    stroke-linejoin: round;
    &.akhi {
      stroke-width: 1;
    }
  }
  .wu-map-region-casing {
    fill: none;
    stroke: #000000;
    stroke-opacity: 0.35;
    stroke-width: 3.4;
    stroke-linejoin: round;
    &.akhi {
      stroke-width: 1.8;
    }
  }
  .wu-map-outline,
  .wu-map-border,
  .wu-map-region,
  .wu-map-region-casing {
    pointer-events: none;
  }
  .wu-map-outline {
    fill: none;
    stroke: var(--line-color);
    stroke-width: 0.9;
    transition: stroke 400ms ease;
  }
  .wu-map-border {
    fill: none;
    stroke: var(--line-color);
    stroke-width: 1.2;
    transition: stroke 400ms ease;
    stroke-linejoin: round;
    stroke-linecap: round;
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
  .wu-map-legend {
    width: min(640px, 100%);
    margin: 2.4rem auto 0 auto;
    .legend-title {
      margin: 0 0 0.8rem 0;
      padding: 0;
      text-align: center;
      font-size: 2rem;
      font-weight: 600;
      color: #1b1b1b;
    }
    .legend-bar {
      height: 2.6rem;
    }
    .legend-ticks {
      position: relative;
      height: 3.4rem;
    }
    // tick mark above each centered label
    .legend-tick {
      position: absolute;
      top: 0;
      transform: translateX(-50%);
      padding-top: 0.8rem;
      font-size: 1.8rem;
      color: #333333;
      white-space: nowrap;
      &::before {
        content: "";
        position: absolute;
        top: 0;
        left: 50%;
        height: 0.6rem;
        border-left: 1px solid #555555;
      }
    }
    // white swatch for withheld ("D") states, below the ramp
    .legend-withheld {
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 0.8rem;
      margin: 0.4rem 0 0 0;
      padding: 0;
      font-size: 1.7rem;
      color: #333333;
    }
    .legend-swatch {
      width: 2.6rem;
      height: 1.6rem;
      background: #ffffff;
      border: 1px solid #999999;
    }
  }
  @media screen and (max-width: 600px) {
    .wu-map-buttons {
      grid-template-columns: repeat(2, 1fr);
      gap: 0.6rem;
    }
    .wu-map-button {
      padding: 0.6rem 0.6rem;
      font-size: 1.5rem;
    }
    // title stays centered; the multi-line subtitle reads better left-aligned on phones
    .wu-map-heading p {
      text-align: left;
    }
    .wu-map-legend .legend-title {
      font-size: 1.6rem;
    }
    .wu-map-legend .legend-bar {
      height: 2rem;
    }
    .wu-map-legend .legend-tick {
      font-size: 1.4rem;
    }
    // end labels sit inside the bar so they don't run off screen
    .wu-map-legend .legend-tick.edge-start {
      transform: none;
      &::before {
        left: 0;
      }
    }
    .wu-map-legend .legend-tick.edge-end {
      transform: translateX(-100%);
      &::before {
        left: auto;
        right: 0;
      }
    }
  }
</style>
