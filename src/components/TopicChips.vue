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
  gap: 8px;
  overflow-x: auto;
  scrollbar-width: none;
  padding-bottom: 2px;
}
.chips::-webkit-scrollbar { display: none; }
.chip {
  flex-shrink: 0;
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 34px;
  padding: 0 14px;
  border-radius: 999px;
  font-size: 14px;
  background: var(--primary-soft);
  color: var(--primary);
  transition: background 0.15s var(--ease), color 0.15s var(--ease);
}
.chip-cnt { font-size: 11.5px; opacity: 0.78; }
.chip:hover { background: var(--surface-2); }
.chip.on { background: var(--primary); color: var(--on-primary); }
</style>
