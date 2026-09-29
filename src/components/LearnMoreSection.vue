<template>
  <VizSection
    id="learn-more"
    :figures="true"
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
    <!-- FIGURES -->
    <template #figures>
      <LearnMoreBubbles :links="text.links" />
    </template>
  </VizSection>
</template>

<script setup>
  import VizSection from '@/components/VizSection.vue';
  import LearnMoreBubbles from '@/components/LearnMoreBubbles.vue';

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
