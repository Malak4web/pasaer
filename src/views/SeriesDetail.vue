<script setup>
import { computed, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { api } from '@/api'
import { slugPath } from '@/utils/slug'
import { useFetch } from '@/composables/useFetch'
import { usePlayerStore } from '@/stores/player'
import { useVideoStore } from '@/stores/videos'
import { useSavedStore } from '@/stores/saved'
import { useSiteStore } from '@/stores/site'
import { usePageTitle, useJsonLd, useBreadcrumbJsonLd } from '@/utils/usePageTitle'
import { toArDigits } from '@/utils/format'
import FeedItem from '@/components/FeedItem.vue'
import StateView from '@/components/StateView.vue'

const route = useRoute()
const router = useRouter()
const site = useSiteStore()
const player = usePlayerStore()
const vs = useVideoStore()
const saved = useSavedStore()
const { data, loading, error, reload } = useFetch(() => api.series(route.params.id))
const s = computed(() => data.value?.series)
watch(s, (val) => {
  if (!val?.id || !val?.title) return
  const expected = slugPath('series', val.id, val.title)
  if (decodeURIComponent(route.path) !== expected) router.replace(expected)
})
const items = computed(() => data.value?.items || [])
const audioQueue = computed(() => items.value.filter((x) => x.type === 'audio'))
const kindLabel = { video: 'سلسلة مرئية', audio: 'سلسلة صوتية', text: 'سلسلة مكتوبة' }
usePageTitle(() => s.value?.title, () => s.value?.description)
useJsonLd(() => {
  if (!s.value) return null
  const origin = window.location.origin
  return {
    '@type': 'Course',
    name: s.value.title,
    description: s.value.description || `سلسلة علمية بعنوان ${s.value.title}`,
    inLanguage: 'ar',
    url: window.location.href,
    provider: { '@type': 'Organization', name: site.site.name || 'بصائر', url: origin },
    instructor: { '@type': 'Person', name: site.site.speaker ? `الشيخ ${site.site.speaker}` : site.site.name, url: `${origin}/about` },
  }
})
useBreadcrumbJsonLd(() => s.value && [
  { name: 'الدروس والسلاسل', url: '/lessons' },
  { name: s.value.title },
])

function isDone(it) {
  if (it.type === 'video') return vs.isWatched(it.id)
  if (it.type === 'audio') return player.progressOf(it.id) >= 0.85
  if (it.type === 'lesson') return saved.isLessonRead(it.id)
  return false
}

const doneCount = computed(() => items.value.filter(isDone).length)
const pct = computed(() => (items.value.length ? Math.round((doneCount.value / items.value.length) * 100) : 0))
</script>

<template>
  <div class="page">
    <StateView :loading="loading" :error="error" skeleton="page" @retry="reload">
      <template v-if="s">
        <header class="shead">
          <span class="eyebrow">{{ kindLabel[s.kind] }}<template v-if="s.topic"> · {{ s.topic.name }}</template></span>
          <h1>{{ s.title }}</h1>
          <p v-if="s.description">{{ s.description }}</p>
          <div class="actions">
            <span class="count">{{ toArDigits(items.length) }} {{ s.kind === 'audio' ? 'حلقات' : 'دروس' }}</span>
            <button v-if="audioQueue.length" class="btn btn-primary" @click="player.play(audioQueue[0], audioQueue)">
              <i class="ti ti-player-play" aria-hidden="true"></i> ابدأ الاستماع
            </button>
          </div>
          <div v-if="items.length" class="prog-box">
            <div class="prog-head">
              <span>تقدمك في السلسلة: <strong>{{ toArDigits(doneCount) }}</strong> من {{ toArDigits(items.length) }}</span>
              <span>{{ toArDigits(pct) }}٪</span>
            </div>
            <div class="prog-bar"><span :style="{ transform: `scaleX(${pct / 100})` }"></span></div>
          </div>
        </header>
        <p v-if="!items.length" class="empty">لسه ما فيش دروس منشورة في السلسلة دي.</p>
        <ol v-else class="steps">
          <li v-for="(it, i) in items" :key="it.key" :class="{ done: isDone(it) }">
            <span class="n" :title="isDone(it) ? 'تم إتمامه' : ''" aria-hidden="true">
              <i v-if="isDone(it)" class="ti ti-check"></i>
              <template v-else>{{ toArDigits(i + 1) }}</template>
            </span>
            <FeedItem :item="it" :queue="audioQueue" :show-badge="false" />
          </li>
        </ol>
      </template>
    </StateView>
  </div>
</template>

<style scoped>
.shead { background: var(--surface); border-radius: 16px; padding: 24px; display: flex; flex-direction: column; gap: 8px; }
.eyebrow { font-size: 13px; color: var(--primary); font-weight: 500; }
.shead h1 { font-size: 26px; }
.shead p { color: var(--text-2); max-width: 60ch; }
.actions { display: flex; align-items: center; gap: 14px; margin-top: 6px; }
.count { font-size: 14px; color: var(--text-3); }
.prog-box { margin-top: 10px; display: flex; flex-direction: column; gap: 6px; max-width: 440px; }
.prog-head { display: flex; justify-content: space-between; font-size: 13px; color: var(--text-2); }
.prog-bar { height: 7px; border-radius: 999px; background: var(--border); overflow: hidden; }
.prog-bar span { display: block; width: 100%; height: 100%; background: var(--primary); border-radius: 999px; transform-origin: right center; transition: transform 0.3s ease; }
.steps { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 10px; }
.steps li { display: flex; align-items: center; gap: 12px; }
.steps li > :last-child { flex: 1; min-width: 0; }
.n {
  width: 30px; height: 30px; border-radius: 50%;
  display: grid; place-items: center;
  font-size: 13px; font-weight: 500;
  background: var(--primary-soft); color: var(--primary);
  flex-shrink: 0;
}
.steps li.done .n { background: var(--primary); color: var(--on-primary); }
@media (max-width: 560px) {
  .shead { padding: 16px; }
  .shead h1 { font-size: 21px; }
  .n { display: none; }
}
</style>
