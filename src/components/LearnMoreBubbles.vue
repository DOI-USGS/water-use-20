<template>
  <div
    ref="container"
    class="lm-bubbles"
  >
    <svg
      v-if="width"
      class="lm-svg"
      :width="width"
      :height="height"
      :viewBox="`0 0 ${width} ${height}`"
      role="list"
      aria-label="Links to USGS pages for each water use category"
    >
      <defs>
        <clipPath id="lm-clip">
          <circle :r="radius" />
        </clipPath>
      </defs>
      <g
        v-for="node in nodes"
        :key="node.id"
        class="lm-node"
        :transform="`translate(${node.x}, ${node.y})`"
        role="listitem"
      >
        <a
          class="lm-link"
          :href="node.href"
          target="_blank"
          rel="noopener noreferrer"
          :aria-label="`${node.label} water use (opens in a new tab)`"
          :style="{ '--accent': colors[node.id] ?? '#939393' }"
        >
          <image
            class="lm-photo"
            :href="node.image"
            :x="-radius"
            :y="-radius"
            :width="2 * radius"
            :height="2 * radius"
            preserveAspectRatio="xMidYMid slice"
            clip-path="url(#lm-clip)"
          />
          <circle
            class="lm-tint"
            :r="radius"
          />
          <circle
            class="lm-ring"
            :r="radius"
          />
          <text
            class="lm-label"
            :y="radius + labelGap"
            text-anchor="middle"
            dominant-baseline="hanging"
          >
            {{ node.label }}
          </text>
        </a>
      </g>
    </svg>
  </div>
</template>

<script setup>
  import { nextTick, onBeforeUnmount, onMounted, ref, shallowRef, triggerRef } from 'vue';
  import { isMobile } from 'mobile-device-detect';
  import * as d3 from 'd3';

  const props = defineProps({
    links: {
      type: Array,
      default() {
        return []
      }
    }
  });

  // bubble tint/ring uses each category's map color, published to S3
  const manifestPath = `${import.meta.env.VITE_APP_S3_PROD_URL}water-use-20/maps/wu_map_manifest.json`;
  // space between bubble and its label
  const labelGap = 10;
  // room below each bubble for the label
  const labelSpace = 34;

  const container = ref(null);
  const width = ref(0);
  const height = ref(0);
  const radius = ref(0);
  const nodes = shallowRef([]);
  const colors = ref({});
  let simulation;
  let resizeObserver;

  // keep bubbles (and labels) inside the svg
  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));

  function draw() {
    const w = container.value?.clientWidth;
    if (!w) return;
    const narrow = w < 600;
    width.value = w;
    height.value = narrow ? 620 : 480;
    // size bubbles so all of them fit the box with some breathing room
    radius.value = clamp(Math.sqrt((w * height.value) / (props.links.length * Math.PI)) * 0.5, 42, 88);
    const r = radius.value;

    // reuse positions across resizes so bubbles don't jump
    const prev = new Map(nodes.value.map(d => [d.id, d]));
    nodes.value = props.links.map(d => ({
      ...d,
      x: prev.get(d.id)?.x ?? w / 2 + (Math.random() - 0.5) * w * 0.5,
      y: prev.get(d.id)?.y ?? height.value / 2 + (Math.random() - 0.5) * height.value * 0.5
    }));

    simulation?.stop();
    simulation = d3.forceSimulation(nodes.value)
      .force('charge', d3.forceManyBody().strength(-120))
      .force('x', d3.forceX(w / 2).strength(narrow ? 0.12 : 0.05))
      .force('y', d3.forceY(height.value / 2).strength(narrow ? 0.05 : 0.12))
      .force('collide', d3.forceCollide(r + labelSpace / 2 + 6))
      .on('tick', () => {
        nodes.value.forEach(d => {
          d.x = clamp(d.x, r + 4, w - r - 4);
          d.y = clamp(d.y, r + 4, height.value - r - labelSpace);
        });
        triggerRef(nodes);
      });

    // no animation for reduced motion: settle the layout up front
    if (window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      simulation.stop().tick(300);
      triggerRef(nodes);
    }

    // drag on desktop only so bubbles don't block scrolling on phones
    if (!isMobile) nextTick(addDrag);
  }

  function addDrag() {
    // d3-drag also suppresses the link click after a real drag
    const drag = d3.drag()
      .on('start', (event, d) => {
        if (!event.active) simulation.alphaTarget(0.3).restart();
        d.fx = d.x;
        d.fy = d.y;
      })
      .on('drag', (event, d) => {
        d.fx = event.x;
        d.fy = event.y;
      })
      .on('end', (event, d) => {
        if (!event.active) simulation.alphaTarget(0);
        d.fx = null;
        d.fy = null;
      });
    d3.select(container.value).selectAll('.lm-node').data(nodes.value).call(drag);
  }

  onMounted(async () => {
    draw();
    // redraw only when the width changes (height is set here)
    let lastWidth = container.value.clientWidth;
    resizeObserver = new ResizeObserver(() => {
      const w = container.value?.clientWidth;
      if (w && w !== lastWidth) {
        lastWidth = w;
        draw();
      }
    });
    resizeObserver.observe(container.value);
    try {
      const manifest = await d3.json(manifestPath);
      colors.value = Object.fromEntries(manifest.layers.map(d => [d.id, d.colors[1]]));
    } catch (error) {
      console.error('Error loading map colors:', error);
    }
  });

  onBeforeUnmount(() => {
    simulation?.stop();
    resizeObserver?.disconnect();
  });
</script>

<style scoped lang="scss">
  .lm-bubbles {
    width: 100%;
    max-width: 1100px;
    margin: 0 auto;
  }
  .lm-svg {
    display: block;
    overflow: visible;
  }
  .lm-node {
    cursor: pointer;
  }
  .lm-link {
    outline: none;
  }
  // grayscale + category tint until hovered, then the full-color photo
  .lm-photo {
    filter: grayscale(100%);
    transition: filter 250ms ease;
  }
  // 'color' blend keeps the photo's light/dark and swaps in the category hue
  .lm-tint {
    fill: var(--accent);
    mix-blend-mode: color;
    opacity: 0.9;
    pointer-events: none;
    transition: opacity 250ms ease;
  }
  .lm-ring {
    fill: none;
    stroke: #f0f0f0;
    stroke-width: 5;
    transition: stroke 250ms ease;
  }
  .lm-label {
    font-size: 1.8rem;
    font-weight: 600;
    fill: #1b1b1b;
    pointer-events: none;
  }
  .lm-link:hover,
  .lm-link:focus-visible {
    .lm-photo {
      filter: none;
    }
    .lm-tint {
      opacity: 0;
    }
    .lm-ring {
      stroke: var(--accent);
    }
    .lm-label {
      fill: var(--accent);
    }
  }
  // keyboard focus gets a visible dashed ring
  .lm-link:focus-visible .lm-ring {
    stroke-dasharray: 6 4;
  }
  @media screen and (max-width: 600px) {
    .lm-label {
      font-size: 1.5rem;
    }
  }
</style>
