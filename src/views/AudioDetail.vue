<script setup>
import { ref, computed, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { api, shareUrl } from '@/api'
import { slugPath } from '@/utils/slug'
import { useFetch } from '@/composables/useFetch'
import { usePlayerStore } from '@/stores/player'
import { useSavedStore } from '@/stores/saved'
import { useSiteStore } from '@/stores/site'
import { usePageTitle, useJsonLd, useBreadcrumbJsonLd, isoDuration } from '@/utils/usePageTitle'
import { date, clock } from '@/utils/format'
import PlayButton from '@/components/PlayButton.vue'
import FeedItem from '@/components/FeedItem.vue'
import StateView from '@/components/StateView.vue'

const route = useRoute()
const router = useRouter()
const site = useSiteStore()
const player = usePlayerStore()
const saved = useSavedStore()
const copied = ref(false)
const { data, loading, error, reload } = useFetch(() => api.audio(route.params.id), [() => route.params.id])
const track = computed(() => data.value?.item)
const queue = computed(() => data.value?.queue || [])

watch(track, (t) => {
  if (!t?.id || !t?.title) return
  const expected = slugPath('audio', t.id, t.title)
  if (decodeURIComponent(route.path) !== expected) router.replace(expected)
})
usePageTitle(() => track.value?.title, () => track.value?.description)
useJsonLd(() => {
  if (!track.value) return null
  const origin = window.location.origin
  return {
    '@type': 'AudioObject',
    name: track.value.title,
    description: track.value.description || track.value.title,
    inLanguage: 'ar',
    datePublished: track.value.date,
    duration: isoDuration(track.value.duration),
    contentUrl: track.value.src || undefined,
    encodingFormat: 'audio/mpeg',
    author: { '@type': 'Person', name: site.site.speaker ? `الشيخ ${site.site.speaker}` : site.site.name, url: `${origin}/about` },
    publisher: { '@type': 'Organization', name: site.site.name || 'بصائر', logo: { '@type': 'ImageObject', url: `${origin}/og-cover.png` } },
  }
})
useBreadcrumbJsonLd(() => track.value && [
  { name: 'الصوتيات', url: '/audio' },
  { name: track.value.title },
])

async function shareAudio() {
  if (!track.value) return
  const url = shareUrl('audio', track.value.id)
  if (navigator.share) {
    try { await navigator.share({ title: track.value.title, url }); return } catch {}
  }
  try {
    await navigator.clipboard.writeText(url)
    copied.value = true
    setTimeout(() => (copied.value = false), 2000)
  } catch {}
}
</script>

<template>
  <div class="page">
    <StateView :loading="loading" :error="error" skeleton="page" @retry="reload">
      <template v-if="track">
        <section class="head">
          <div class="art" aria-hidden="true"><i class="ti ti-headphones"></i></div>
          <div class="info">
            <RouterLink v-if="track.series" :to="slugPath('series', track.series.id, track.series.title)" class="eyebrow">{{ track.series.title }}</RouterLink>
            <h1>{{ track.title }}</h1>
            <p class="meta">
              <template v-if="track.topic">{{ track.topic.name }} · </template>{{ clock(track.duration) }} · {{ date(track.date) }}
            </p>
            <div class="actions">
              <PlayButton :track="track" :queue="queue" size="lg" />
              <span class="hint">{{ player.isCurrent(track.id) ? 'يُشغَّل الآن' : 'اضغط للاستماع' }}</span>
            </div>

            <div class="extra-acts">
              <button
                type="button"
                class="act-btn"
                :class="{ on: saved.isAudioSaved(track.id) }"
                @click="saved.toggleAudio(track)"
              >
                <i class="ti" :class="saved.isAudioSaved(track.id) ? 'ti-bookmark-check' : 'ti-bookmark'" aria-hidden="true"></i>
                {{ saved.isAudioSaved(track.id) ? 'محفوظ في مكتبتي' : 'حفظ للاستماع لاحقًا' }}
              </button>

              <button type="button" class="act-btn" @click="shareAudio">
                <i class="ti" :class="copied ? 'ti-check' : 'ti-share'" aria-hidden="true"></i>
                {{ copied ? 'تم نسخ الرابط' : 'مشاركة' }}
              </button>

              <a
                v-if="track.src"
                :href="track.src"
                :download="`${track.title}.mp3`"
                target="_blank"
                rel="noopener"
                class="act-btn"
              >
                <i class="ti ti-download" aria-hidden="true"></i>
                تحميل MP3
              </a>
            </div>

            <p v-if="track.description" class="desc">{{ track.description }}</p>
          </div>
        </section>

        <section v-if="queue.length > 1" class="section">
          <div class="section-head"><h2>{{ track.series ? 'حلقات السلسلة' : 'صوتيات ذات صلة' }}</h2></div>
          <div class="list">
            <FeedItem v-for="a in queue" :key="a.key" :item="a" :queue="queue" :show-badge="false" />
          </div>
        </section>
      </template>
    </StateView>
  </div>
</template>

<style scoped>
.head { display: flex; gap: 24px; align-items: center; background: var(--surface); border-radius: 16px; padding: 20px; }
.art {
  width: 160px;
  aspect-ratio: 1;
  border-radius: 14px;
  background: var(--audio);
  color: var(--audio-text);
  display: grid;
  place-items: center;
  font-size: 56px;
  flex-shrink: 0;
}
.info { display: flex; flex-direction: column; gap: 8px; min-width: 0; }
.eyebrow { font-size: 13px; color: var(--primary); font-weight: 500; }
h1 { font-size: 24px; }
.meta { color: var(--text-3); font-size: 14px; }
.actions { display: flex; align-items: center; gap: 12px; margin-top: 6px; }
.hint { color: var(--text-2); font-size: 14px; }
.extra-acts { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 6px; }
.act-btn {
  display: inline-flex; align-items: center; gap: 6px;
  height: 36px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 13.5px; font-weight: 500; color: var(--text-2);
  transition: border-color 0.15s ease, color 0.15s ease, background 0.15s ease;
}
.act-btn:hover { border-color: var(--primary); color: var(--primary); }
.act-btn.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.desc { color: var(--text-2); font-size: 14px; white-space: pre-line; margin-top: 4px; }

@media (max-width: 600px) {
  .head { flex-direction: column; align-items: flex-start; padding: 16px; }
  .art { width: 100%; aspect-ratio: 2.4; font-size: 44px; }
  h1 { font-size: 20px; }
}
</style>
