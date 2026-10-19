<template>
  <section id="visualization-container">
    <div
      class="text-container"
      :class="{ mobile: mobileView}"
    >
      <h1
        class="title"
        v-html="text.pageTitle"
      />
      <p
        v-for="(paragraph, i) in text.intro"
        :key="i"
        v-html="paragraph"
      />
    </div>
    <WaterUseMapSection
      :text="text.components.WaterUseMapSection"
    />
    <WaterUseTrendsSection
      :text="text.components.WaterUseTrendsSection"
    />
    <LearnMoreSection
      :text="text.components.LearnMoreSection"
    />
    <AccessingDataSection
      :text="text.components.AccessingDataSection"
    />
    <ReferencesSection
      title-level="2"
      :references="references"
    />
    <AuthorshipSection
      title-level="2"
      :authors="authors"
    />
  </section>
</template>

<script setup>
  import { isMobile } from 'mobile-device-detect';

  import text from "@/assets/text/text.js";
  import authors from "@/assets/text/authors";
  import references from "@/assets/text/references";
  import WaterUseMapSection from '@/components/WaterUseMapSection.vue';
  import WaterUseTrendsSection from '@/components/WaterUseTrendsSection.vue';
  import LearnMoreSection from '@/components/LearnMoreSection.vue';
  import AccessingDataSection from '@/components/AccessingDataSection.vue';
  import ReferencesSection from '@/components/ReferencesSection.vue';
  import AuthorshipSection from '@/components/AuthorshipSection.vue';

  // global variables
  const mobileView = isMobile;
</script>

<style scoped>
</style>
