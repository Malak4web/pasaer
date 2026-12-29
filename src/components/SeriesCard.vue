<script setup>
import { computed } from 'vue'
import { seriesKind as kind } from '@/utils/types'
import { slugPath } from '@/utils/slug'
import { toArDigits } from '@/utils/format'
import { useVideoStore } from '@/stores/videos'
import { usePlayerStore } from '@/stores/player'
import { useSavedStore } from '@/stores/saved'

const props = defineProps({ series: { type: Object, required: true } })
const vs = useVideoStore()
const player = usePlayerStore()
const saved = useSavedStore()

const doneCount = computed(() => {
  const keys = props.series.itemKeys || []
  if (!keys.length) return 0
  let count = 0
  for (const k of keys) {
    const [t, rawId] = String(k).split(':')
    const id = Number(rawId)
    if (t === 'video' && vs.isWatched(id)) count++
    else if (t === 'audio' && player.progressOf(id) >= 0.85) count++
    else if (t === 'lesson' && saved.isLessonRead(id)) count++
  }
  return count
})

const totalCount = computed(() => props.series.count || props.series.itemKeys?.length || 0)
const pct = computed(() => (totalCount.value ? Math.min(100, Math.round((doneCount.value / totalCount.value) * 100)) : 0))
</script>

<template>
  <RouterLink :to="slugPath('series', series.id, series.title)" class="scard">
    <div class="cover" :class="kind[series.kind]?.cls" aria-hidden="true">
      <i class="ti ti-stack-2"></i>
    </div>
    <div class="body">
      <h3>{{ series.title }}</h3>
      <p v-if="series.description" class="desc">{{ series.description }}</p>
      <p class="meta">
        <i class="ti" :class="kind[series.kind]?.icon" aria-hidden="true"></i>
        {{ toArDigits(totalCount) }} {{ series.kind === 'audio' ? 'حلقات' : 'دروس' }} · {{ kind[series.kind]?.label }}
        <template v-if="series.topic"> · {{ series.topic.name }}</template>
      </p>
      <div v-if="doneCount > 0" class="s-prog">
        <div class="s-bar"><span :style="{ transform: `scaleX(${pct / 100})` }"></span></div>
        <span class="s-lbl">أتممت {{ toArDigits(doneCount) }} من {{ toArDigits(totalCount) }} ({{ toArDigits(pct) }}٪)</span>
      </div>
    </div>
  </RouterLink>
</template>

<style scoped>
.scard {
  display: flex;
  flex-direction: column;
  border: 1px solid var(--border);
  border-radius: var(--radius);
  overflow: hidden;
  background: var(--bg);
  transition: border-color 0.15s var(--ease), transform 0.2s var(--ease);
}
.scard:hover { border-color: var(--border-strong); transform: translateY(-2px); }
.cover {
  height: 96px;
  display: grid;
  place-items: center;
  font-size: 32px;
}
.cover.video { background: var(--video); color: var(--video-text); }
.cover.audio { background: var(--audio); color: var(--audio-text); }
.cover.lesson { background: var(--lesson); color: var(--lesson-text); }
.body { padding: 12px 14px 14px; display: flex; flex-direction: column; gap: 4px; flex: 1; }
h3 { font-size: 16px; font-weight: 500; }
.desc {
  font-size: 13px;
  color: var(--text-2);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.meta { font-size: 12px; color: var(--text-3); display: flex; align-items: center; gap: 4px; margin-top: 4px; }
.s-prog { margin-top: auto; padding-top: 8px; display: flex; flex-direction: column; gap: 4px; }
.s-bar { height: 5px; border-radius: 999px; background: var(--surface-2); overflow: hidden; }
.s-bar span { display: block; width: 100%; height: 100%; background: var(--primary); border-radius: 999px; transform-origin: right center; transition: transform 0.25s ease; }
.s-lbl { font-size: 11.5px; color: var(--primary); font-weight: 500; }
</style>
