<template>
  <div class="checkbox_wrap toggle-container">
    <label class="toggle-label">
      <!-- Left label for either/or use case -->
      <span 
        v-if="leftLabel" 
        class="toggle-text" 
        :class="{ tactive: !modelValue }" 
        aria-hidden="true"
      >
        {{ leftLabel }}
      </span>
      
      <!-- Toggle switch: visually hidden but focusable; screen readers announce it as an on/off switch -->
      <input
        type="checkbox"
        role="switch"
        class="toggle-input"
        :checked="modelValue"
        :aria-label="accessibleName"
        @change="$emit('update:modelValue', !modelValue)"
      >
      <span 
        class="toggle-slider"
        :style="{ backgroundColor: modelValue ? rightColor : leftColor }"
        aria-hidden="true"
      />

      <!-- Right label for either/or use case or single toggle label -->
      <span 
        v-if="rightLabel" 
        class="toggle-text" 
        :class="{ tactive: modelValue, inactive: !modelValue }"
        aria-hidden="true"
      >
        {{ rightLabel }}
      </span>
      <!-- Single label -->
      <span 
        v-else-if="label" 
        class="toggle-text"
        :class="{ tactive: modelValue, inactive: !modelValue }"
        aria-hidden="true"
      >
        {{ label }}
      </span>
    </label>
  </div>
</template>

<script setup>
import { computed } from 'vue';

const props = defineProps({
  modelValue: Boolean, // v-model binding for toggle state

  // accessible name for screen readers; defaults to the "on" label
  ariaLabel: {
    type: String,
    default: ''
  },

  // optional props for either/or labels
  leftLabel: {
    type: String,
    required: false
  },
  rightLabel: {
    type: String,
    required: false
  },

  // optional prop for single label (on/off use case)
  label: {
    type: String,
    required: false
  },
  // colors for each label and inactive state
  leftColor: {
    type: String,
    default: 'var(--inactive-grey)' 
  },
  rightColor: {
    type: String,
    default: 'var(--soft-black)' 
  },
  inactiveColor: {
    type: String,
    default: 'var(--inactive-grey)' 
  }
});

defineEmits(['update:modelValue']);

// checked = the right (or single) label, so that's what the switch is named after
const accessibleName = computed(() => props.ariaLabel || props.label || props.rightLabel || 'Toggle');
</script>

<style scoped>

.toggle-container {
  display: flex;
  align-items: start;
  gap: 10px;
}

/* toggle label for positioning */
.toggle-label {
  display: flex;
  align-items: center;
  gap: 8px;
  cursor: pointer;
  position: relative;
}

/* text styles */
.toggle-text {
  transition: color 0.3s ease;
  color: var(--inactive-grey);
}

.toggle-text.tactive {
  color: var(--black-soft); /* active label is black */
}
/* toggle input: visually hidden but still focusable and read by screen readers
   (display: none would remove it from both) */
.toggle-input {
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

/* focus ring on the visible slider when tabbing to the hidden input */
.toggle-input:focus-visible + .toggle-slider {
  outline: 2px solid var(--black-soft);
  outline-offset: 3px;
}

/* toggle slider styles */
.toggle-slider {
  flex-shrink: 0;
  position: relative;
  width: 40px;
  height: 20px;
  border-radius: 20px;
  transition: background-color 0.3s ease;
  border: 1px solid var(--black-soft);
}

.toggle-slider::before {
  content: "";
  position: absolute;
  width: 16px;
  height: 16px;
  background-color: white;
  border-radius: 50%;
  top: 1px;
  left: 1%;
  transition: transform 0.3s ease;
  border: 1px solid var(--black-soft); 
}

/* move slider to the right when checked */
.toggle-input:checked + .toggle-slider::before {
  transform: translateX(20px);
  border: 1px solid var(--black-soft); 
}

</style>
