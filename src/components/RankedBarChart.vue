<template>
  <div class="ranked-bars">
    <h4
      v-if="title"
      class="ranked-title"
    >
      {{ title }}
    </h4>
    <p
      v-if="subtitle"
      class="ranked-subtitle"
    >
      {{ subtitle }}
    </p>
    <!-- selected area (or overall total) callout -->
    <p
      class="ranked-callout"
      aria-live="polite"
    >
      <!-- withheld ("D") rows have no value; show the note instead -->
      <template v-if="highlightRow?.withheld">
        <b>{{ highlightRow.name }}:</b> <span v-html="withheldNote" />
      </template>
      <template v-else-if="highlightRow">
        <b>{{ highlightRow.name }}:</b> {{ formatMgd(highlightRow.mgd) }} mgd ({{ formatPct(highlightRow.pct) }} of {{ totalLabel }})
      </template>
      <template v-else>
        <b>{{ capitalize(totalLabel) }}:</b> {{ formatMgd(total) }} mgd
      </template>
    </p>
    <TransitionGroup
      tag="ul"
      name="ranked-row"
      class="ranked-list"
    >
      <li
        v-for="row in rows"
        :key="row.id"
        class="ranked-row"
        :class="{ highlight: row.id === highlightId, muted: highlightId && row.id !== highlightId }"
        tabindex="0"
        @mouseenter="emit('hover', row.id)"
        @mouseleave="emit('hover', null)"
        @focus="emit('hover', row.id)"
        @blur="emit('hover', null)"
      >
        <span class="ranked-name">{{ row.name }}</span>
        <span class="ranked-track">
          <span
            class="ranked-bar"
            :style="{ width: `${row.withheld ? 0 : 100 * row.pct / maxPct}%`, background: row.id === highlightId ? highlightColor : color }"
          />
        </span>
        <span class="ranked-value">{{ row.withheld ? withheldValue : formatPct(row.pct) }}</span>
      </li>
    </TransitionGroup>
    <p
      v-if="note"
      class="ranked-note"
    >
      {{ note }}
    </p>
    <!-- always shown (not on hover) so its link stays clickable -->
    <p
      v-if="withheldFootnote && rows.some(d => d.withheld)"
      class="ranked-note"
      v-html="withheldFootnote"
    />
  </div>
</template>

<script setup>
  import { computed } from 'vue';
  import * as d3 from 'd3';

  // define props
  const props = defineProps({
    title: { type: String, default: '' },
    subtitle: { type: String, default: '' },
    // [{ id, name, mgd, pct, withheld }], in display order
    rows: { type: Array, required: true },
    // row to call out (may be absent from `rows`, e.g. a small state)
    highlightRow: { type: Object, default: null },
    highlightId: { type: String, default: null },
    total: { type: Number, required: true },
    totalLabel: { type: String, default: 'lower 48 total' },
    color: { type: String, required: true },
    highlightColor: { type: String, required: true },
    note: { type: String, default: '' },
    // shown for withheld rows: short value in the list, note in the callout, linked footnote below
    withheldValue: { type: String, default: 'D' },
    withheldNote: { type: String, default: '' },
    withheldFootnote: { type: String, default: '' }
  });

  const emit = defineEmits(['hover']);

  // longest bar fills the track
  const maxPct = computed(() => d3.max(props.rows, d => d.pct) || 1);

  const formatMgd = d3.format(',.0f');
  const formatPct = pct => (pct < 1 ? `${d3.format('.1f')(pct)}%` : `${Math.round(pct)}%`);
  const capitalize = s => s.charAt(0).toUpperCase() + s.slice(1);
</script>

<style scoped lang="scss">
  // fills its grid cell; rows spread over whatever height is left
  .ranked-bars {
    display: flex;
    flex-direction: column;
    height: 100%;
  }
  .ranked-title {
    margin: 0;
    font-size: 2.2rem;
  }
  .ranked-subtitle {
    margin: 0.3rem 0 0 0;
    padding: 0;
    font-size: 1.6rem;
    color: #555555;
  }
  .ranked-callout {
    min-height: 2.6em;
    margin: 1rem 0 1rem 0;
    padding: 0;
    font-size: 1.7rem;
  }
  .ranked-list {
    position: relative;
    flex: 1;
    display: flex;
    flex-direction: column;
    justify-content: space-between;
    list-style: none;
    margin: 0;
    padding: 0;
  }
  .ranked-row {
    display: grid;
    grid-template-columns: 17rem 1fr 4.5rem;
    align-items: center;
    gap: 0.8rem;
    padding: 0.25rem 0.4rem;
    border-radius: 0.4rem;
    font-size: 1.5rem;
    cursor: pointer;
    transition: opacity 200ms ease;
    &.muted {
      opacity: 0.45;
    }
    &.highlight {
      font-weight: 700;
      background: #f0f0f0;
    }
    &:focus-visible {
      outline: 2px solid #1b1b1b;
      outline-offset: 2px;
    }
  }
  .ranked-name {
    text-align: right;
    white-space: nowrap;
    overflow: hidden;
    text-overflow: ellipsis;
  }
  .ranked-track {
    height: 1.4rem;
  }
  .ranked-bar {
    display: block;
    height: 100%;
    transition: width 400ms ease, background-color 200ms ease;
  }
  @media screen and (max-width: 600px) {
    .ranked-row {
      grid-template-columns: 14rem 1fr 4.5rem;
      font-size: 1.4rem;
    }
  }
  .ranked-value {
    font-variant-numeric: tabular-nums;
  }
  .ranked-note {
    margin: 0.8rem 0 0 0;
    padding: 0;
    font-size: 1.4rem;
    color: #555555;
  }
  // reorder animation when the category changes
  .ranked-row-move {
    transition: transform 400ms ease;
  }
  .ranked-row-enter-from,
  .ranked-row-leave-to {
    opacity: 0;
  }
  .ranked-row-leave-active {
    position: absolute;
  }
</style>
