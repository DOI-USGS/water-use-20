<template>
  <section class="vizSection">
    <div class="vizSectionContent">
      <div
        v-if="heading"
        class="text-container"
        :class="{ mobile: mobileView}"
      >
        <slot name="heading">
          <!-- Heading -->
        </slot>
      </div>
      <div
        class="text-container"
        :class="{ mobile: mobileView}"
      >
        <slot name="aboveExplanation">
          <!-- Above Explanation -->
        </slot>
      </div>
      <div
        v-if="figures"
        class="figures figure-container"
        :class="{ mobile: mobileView}"
      >
        <slot name="figures">
          <!-- Figure -->
        </slot>
      </div>
      <div
        v-if="figCaption"
        class="figureCaption text-container"
        :class="{ mobile: mobileView}"
      >
        <slot name="figureCaption">
          <!-- Figure Caption -->
        </slot>
      </div>
      <div
        class="text-container"
        :class="{ mobile: mobileView}"
      >
        <slot name="belowExplanation">
          <!-- Below Explanation -->
        </slot>
      </div>
    </div>
  </section>
</template>

<script setup>
  import { isMobile } from 'mobile-device-detect';

  // define props
  defineProps({
    heading:{
      type: Boolean,
      default: true
    },
    figCaption:{
      type: Boolean,
      default: true
    },
    figures:{
      type: Boolean,
      default: true
    }
  })

  // global variables
  const mobileView = isMobile;
</script>

<style lang="scss">
  $spacing: 2rem;

  /*#####vizSectionContent#####*/
  .vizSectionContent {
    flex: 1;
  }
  .vizSection + .vizSection {
    margin-top: var(--space-section);
  }

  /*#####FIGURES#####*/
  .figures {
    margin-top: var(--space-block);
    &>*{
      margin-bottom: var(--space-block);
    }
  }
  /*#####FIGURE CAPTION#####*/
  .figureCaption {
    display: flex;
    justify-content: center;
    font-style: italic;
    font-size: 1.7rem;
    line-height: 1.4;
    color: #444444;
    margin-top: 2rem;
  }

  /*#####CUSTOMIZATION CLASSES#####*/
  .maxWidth {
    max-width: 1500px;
    margin: 0 auto 15px auto;
    p {
      margin: 0 auto;
    }
  }
  .single {
    text-align: center;
    figure {
      margin-bottom: $spacing;
      img {
        width:100%;
      }
    }
  }
  .group {
    /* prevent too large mobile graphs from creating a x scroll */
    overflow: hidden;
    align-items: center;
    figure {
      margin-bottom: $spacing;
      img {
        width:100%;
      }
    }
  }
  .center {
    justify-items: center; 
  }
  @media screen and (min-width: 1024px){
    /*#####CUSTOMIZATION CLASSES#####*/
    .group {
      display: grid;
      gap: 15px;
    }
    .two {
      grid-template-columns: repeat(2, 1fr);
    }
    .three{
      grid-template-columns: repeat(3, 1fr);
    }   
  }
</style>