<template>
  <VizSection
    id="authors"
    :figures="false"
    :fig-caption="false"
  >
    <!-- HEADING -->
    <template #heading>
      <h1
        v-if="titleLevel === '1'"
        v-html="authors.title"
      />
      <h2
        v-if="titleLevel === '2'"
        v-html="authors.title"
      />
      <h3
        v-if="titleLevel === '3'"
        v-html="authors.title"
      />
    </template>
    <template #aboveExplanation>
      <p v-html="formatAuthorText(authors)" />
    </template>
  </VizSection>
</template>

<script setup>
  import VizSection from '@/components/VizSection.vue';

  // define props
  defineProps({
    titleLevel: {
      type: String,
      default: "2"
    },
    authors: {
      type: Object,
      // Object or array defaults must be returned from
      // a factory function.
      default() {
        return {
          title: "USGS Vizlab",
          authorText: "",
          projectTeam: [],
          leadAuthors: [],
          additionalAuthors: [],
          lastAuthor: []
        }
      }
    },
  })


  function createLink(data) {
    return data.link ? `<a href="${data.link}" target="_blank">${data.name}</a>` : data.name;
  }

  // "A", "A and B", or "A, B, and C"
  function joinNames(people) {
    const links = people.map(createLink);
    if (links.length <= 2) return links.join(' and ');
    return `${links.slice(0, -1).join(', ')}, and ${links.slice(-1)}`;
  }

  function formatAuthorText(data) {
    // contributors are additional + last authors, joined so any count reads correctly
    const contributors = [...data.additionalAuthors, ...data.lastAuthor];
    const text = data.authorText.replace('{additionalAuthors}, and {lastAuthor}', joinNames(contributors));
    // Map placeholders to their replacement text
    const replacements = {
      "{projectTeam}": createLink(data.projectTeam[0]),
      "{leadAuthors}": data.leadAuthors.length > 2 ? `${data.leadAuthors.slice(0, data.leadAuthors.length - 1).map(createLink).join(', ')}, and ${data.leadAuthors.slice(-1).map(createLink)}` : data.leadAuthors.map(createLink).join(' and '),
    };

    // Replace placeholders in the authorText
    return text.replace(/{\w+}/g, (match) => {
      return replacements[match] || match; // Return the replacement or the original text if not found
    });
  }

</script>

<style>
</style>