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
    <div
      class="text-container"
      :class="{ mobile: mobileView}"
    >
      <p class="page-dates">
        Published {{ text.published }} · Last updated {{ text.lastUpdated }}
      </p>
    </div>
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
  /* extra room above (separates it from the credits), none below (sits close to the footer links) */
  .page-dates {
    margin: 4rem 0 0 0;
    padding-bottom: 0;
    font-size: 1.6rem;
    font-style: italic;
    color: #555555;
  }
</style>
