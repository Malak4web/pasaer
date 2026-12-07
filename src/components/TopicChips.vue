<script setup>
import { computed } from 'vue'
import { useSiteStore } from '@/stores/site'
import { toArDigits } from '@/utils/format'

const props = defineProps({
  modelValue: { type: String, default: '' },
  topics: { type: Array, default: null },
})
defineEmits(['update:modelValue'])
const store = useSiteStore()
const list = computed(() => props.topics ?? store.topics)
</script>

<template>
  <div class="chips" role="group" aria-label="تصفية حسب الموضوع">
    <button class="chip" :class="{ on: !modelValue }" :aria-pressed="!modelValue" @click="$emit('update:modelValue', '')">الكل</button>
    <button
      v-for="t in list"
      :key="t.slug"
      class="chip"
      :class="{ on: modelValue === t.slug }"
      :aria-pressed="modelValue === t.slug"
      @click="$emit('update:modelValue', t.slug)"
    >
      <span>{{ t.name }}</span>
      <span v-if="t.count != null" class="chip-cnt">{{ toArDigits(t.count) }}</span>
    </button>
  </div>
</template>

<style scoped>
.chips {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}
.chip {
  flex-shrink: 0;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 38px;
  padding: 0 14px;
  border-radius: 999px;
  font-size: 14px;
  background: var(--primary-soft);
  color: var(--primary);
  transition: background 0.15s var(--ease), color 0.15s var(--ease);
}
@media (max-width: 640px) {
  .chips {
    flex-wrap: nowrap;
    overflow-x: auto;
    scrollbar-width: none;
    padding-bottom: 4px;
    margin-inline: -16px;
    padding-inline: 16px;
  }
  .chips::-webkit-scrollbar { display: none; }
  .chip { height: 40px; padding: 0 14px; font-size: 13.5px; }
}
.chip-cnt { font-size: 11.5px; opacity: 0.78; }
.chip:hover { background: var(--surface-2); }
.chip.on { background: var(--primary); color: var(--on-primary); }
</style>
