<template>
  <VizSection
    id="accessing-data"
    :figures="false"
    :fig-caption="false"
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
  </VizSection>
</template>

<script setup>
  import VizSection from '@/components/VizSection.vue';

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
