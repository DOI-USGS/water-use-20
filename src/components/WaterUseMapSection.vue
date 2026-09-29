<template>
  <VizSection
    id="water-use-map"
    :figures="true"
    :fig-caption="true"
  >
    <!-- HEADING -->
    <template #heading>
      <h2>
        {{ text.heading }}
      </h2>
    </template>
    <template #aboveExplanation>
      <p v-html="text.paragraph1" />
    </template>
    <!-- FIGURES -->
    <template #figures>
      <WaterUseMap />
    </template>
    <!-- FIGURE CAPTION -->
    <template #figureCaption>
      <p v-html="text.caption" />
    </template>
  </VizSection>
</template>

<script setup>
  import VizSection from '@/components/VizSection.vue';
  import WaterUseMap from '@/components/WaterUseMap.vue';

  // define props
  defineProps({
    text: {
      type: Object,
      default() {
        return {}
      }
    }
  })
</script>
