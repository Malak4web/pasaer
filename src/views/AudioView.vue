<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { usePaged } from '@/composables/useFetch'
import { usePlayerStore } from '@/stores/player'
import { useSavedStore } from '@/stores/saved'
import { date as formatDate, clock, toArDigits } from '@/utils/format'
import { slugPath } from '@/utils/slug'
import TopicChips from '@/components/TopicChips.vue'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'

const player = usePlayerStore()
const savedStore = useSavedStore()
const savedAudios = computed(() => savedStore.audios)
const isSaved = (id) => savedStore.isAudioSaved(id)
function toggleSave(audio, e) {
  e?.preventDefault()
  e?.stopPropagation()
  savedStore.toggleAudio(audio)
}

const topic = ref('')
const seriesId = ref('')
const search = ref('')
const debouncedSearch = ref('')
const sort = ref('')
const showSavedOnly = ref(false)
const viewMode = ref('grid') // 'grid' | 'compact'

const audioTopics = ref(null)
const audioSeries = ref([])

let timer = null
watch(search, (val) => {
  clearTimeout(timer)
  timer = setTimeout(() => (debouncedSearch.value = val.trim()), 280)
})

const hasActiveFilters = computed(() =>
  Boolean(topic.value || seriesId.value || debouncedSearch.value || sort.value)
)

function clearFilters() {
  topic.value = ''
  seriesId.value = ''
  search.value = ''
  debouncedSearch.value = ''
  sort.value = ''
}

const list = usePaged(
  async (page) => {
    const res = await api.audios({
      topic: topic.value,
      series: seriesId.value,
      q: debouncedSearch.value,
      sort: sort.value,
      page,
    })
    if (page === 1) {
      if (Array.isArray(res.topics)) audioTopics.value = res.topics
      if (Array.isArray(res.series)) audioSeries.value = res.series
    }
    return res
  },
  [topic, seriesId, debouncedSearch, sort]
)

const displayed = computed(() => {
  if (!showSavedOnly.value) return list.items.value
  const q = search.value.trim().toLowerCase()
  return savedAudios.value.filter((a) => {
    if (q && !(a.title || '').toLowerCase().includes(q)) return false
    if (topic.value && a.topic?.slug !== topic.value) return false
    return true
  })
})

const totalCount = computed(() => (showSavedOnly.value ? displayed.value.length : (list.meta.value?.total ?? null)))

function isCurrent(audio) {
  return player.track?.id === audio.id && !player.isLive
}

function isPlaying(audio) {
  return isCurrent(audio) && player.playing
}

function playItem(audio) {
  if (isCurrent(audio)) {
    player.toggle()
    return
  }
  player.play(audio, displayed.value)
}

function playAll() {
  if (displayed.value.length) player.play(displayed.value[0], displayed.value)
}
</script>

<template>
  <div class="page audio-page">
    <header class="a-top">
      <div>
        <h1>المكتبة الصوتية</h1>
        <p>استمع وأنت تتصفح الموقع، والتشغيل يستمر في الخلفية بدون انقطاع.</p>
      </div>
      <div class="a-acts">
        <div class="a-search">
          <i class="ti ti-search" aria-hidden="true"></i>
          <input v-model="search" type="search" placeholder="ابحث في الخطب والدروس..." aria-label="ابحث في الصوتيات" />
          <button v-if="search" type="button" class="clr" aria-label="مسح" @click="search = ''">
            <i class="ti ti-x"></i>
          </button>
        </div>

        <button type="button" class="pill-btn" :class="{ on: showSavedOnly }" @click="showSavedOnly = !showSavedOnly">
          <i class="ti" :class="showSavedOnly ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
          <span>المحفوظات</span>
          <span v-if="savedAudios.length" class="cnt">{{ toArDigits(savedAudios.length) }}</span>
        </button>

        <button v-if="displayed.length" type="button" class="pill-btn primary" @click="playAll">
          <i class="ti ti-player-play"></i>
          <span>تشغيل الكل</span>
        </button>
      </div>
    </header>

    <TopicChips v-if="!showSavedOnly" v-model="topic" :topics="audioTopics" />

    <!-- شريط السلاسل والترتيب ونمط العرض -->
    <section v-if="!showSavedOnly" class="filter-bar">
      <div class="fb-left">
        <label v-if="audioSeries.length" class="fb-select">
          <i class="ti ti-playlist"></i>
          <select v-model="seriesId" aria-label="تصفية حسب السلسلة">
            <option value="">كل السلاسل الصوتية</option>
            <option v-for="s in audioSeries" :key="s.id" :value="String(s.id)">
              {{ s.title }} ({{ toArDigits(s.count) }})
            </option>
          </select>
        </label>

        <label class="fb-select">
          <i class="ti ti-arrows-sort"></i>
          <select v-model="sort" aria-label="الترتيب">
            <option value="">الأحدث أولاً</option>
            <option value="oldest">الأقدم أولاً</option>
            <option value="popular">الأكثر استماعاً</option>
          </select>
        </label>

        <button v-if="hasActiveFilters" type="button" class="fb-reset" @click="clearFilters">
          <i class="ti ti-rotate-clockwise"></i> مسح الفلاتر
        </button>
      </div>

      <div class="fb-right">
        <span v-if="totalCount !== null" class="fb-count">{{ toArDigits(totalCount) }} صوتية</span>
        <div class="view-switch" role="group" aria-label="نمط العرض">
          <button type="button" :class="{ on: viewMode === 'grid' }" title="عرض بطاقات" @click="viewMode = 'grid'">
            <i class="ti ti-layout-grid"></i>
          </button>
          <button type="button" :class="{ on: viewMode === 'compact' }" title="عرض قائمة مضغوطة" @click="viewMode = 'compact'">
            <i class="ti ti-list"></i>
          </button>
        </div>
      </div>
    </section>

    <StateView
      :loading="!showSavedOnly && list.loading.value"
      :error="!showSavedOnly ? list.error.value : null"
      :empty="!displayed.length"
      :empty-text="showSavedOnly ? 'لم تحفظ أي صوتيات بعد.' : 'لا توجد صوتيات مطابقة لبحثك.'"
      @retry="list.reload"
    >
      <!-- عرض البطاقات العملية (Podcast Cards) -->
      <div v-if="viewMode === 'grid'" class="audio-grid">
        <article
          v-for="a in displayed"
          :key="a.key || a.id"
          class="audio-card"
          :class="{ playing: isCurrent(a) }"
        >
          <div class="ac-top">
            <button
              type="button"
              class="play-circle"
              :class="{ on: isPlaying(a) }"
              :aria-label="isPlaying(a) ? 'إيقاف مؤقت' : `تشغيل ${a.title}`"
              @click="playItem(a)"
            >
              <span v-if="isPlaying(a)" class="eq" aria-hidden="true"><i></i><i></i><i></i></span>
              <i v-else class="ti ti-player-play"></i>
            </button>

            <div class="ac-main">
              <div class="ac-tags">
                <span v-if="a.topic" class="tag">{{ a.topic.name }}</span>
                <button
                  v-if="a.series"
                  type="button"
                  class="tag series"
                  @click="seriesId = String(a.series.id)"
                >
                  {{ a.series.title }}
                </button>
              </div>
              <RouterLink :to="slugPath('audio', a.id, a.title)" class="ac-title">{{ a.title }}</RouterLink>
            </div>
          </div>

          <div class="ac-foot">
            <div class="ac-meta">
              <span v-if="a.date"><i class="ti ti-calendar"></i> {{ formatDate(a.date) }}</span>
              <span v-if="a.duration"><i class="ti ti-clock"></i> {{ clock(a.duration) }}</span>
            </div>

            <div class="ac-btns">
              <a
                v-if="a.audioUrl"
                :href="a.audioUrl"
                target="_blank"
                rel="noopener"
                download
                class="mini-ico"
                title="تحميل الملف الصوتي"
                @click.stop
              >
                <i class="ti ti-download"></i>
              </a>
              <button
                type="button"
                class="mini-ico"
                :class="{ on: isSaved(a.id) }"
                :title="isSaved(a.id) ? 'إزالة من المحفوظات' : 'حفظ'"
                @click="toggleSave(a, $event)"
              >
                <i class="ti" :class="isSaved(a.id) ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
              </button>
            </div>
          </div>
        </article>
      </div>

      <!-- عرض القائمة المضغوطة (Compact List) -->
      <div v-else class="compact-list">
        <div
          v-for="(a, idx) in displayed"
          :key="a.key || a.id"
          class="c-row"
          :class="{ playing: isCurrent(a) }"
        >
          <span class="c-num">{{ toArDigits(idx + 1) }}</span>
          <button type="button" class="c-play" :class="{ on: isPlaying(a) }" @click="playItem(a)">
            <span v-if="isPlaying(a)" class="eq sm" aria-hidden="true"><i></i><i></i><i></i></span>
            <i v-else class="ti ti-player-play"></i>
          </button>
          <RouterLink :to="slugPath('audio', a.id, a.title)" class="c-info">
            <strong>{{ a.title }}</strong>
            <span>
              <template v-if="a.series">{{ a.series.title }} · </template>
              <template v-else-if="a.topic">{{ a.topic.name }} · </template>
              {{ formatDate(a.date) }}
            </span>
          </RouterLink>
          <span v-if="a.duration" class="c-dur">{{ clock(a.duration) }}</span>
          <a v-if="a.audioUrl" :href="a.audioUrl" target="_blank" rel="noopener" download class="mini-ico" title="تحميل">
            <i class="ti ti-download"></i>
          </a>
          <button type="button" class="mini-ico" :class="{ on: isSaved(a.id) }" @click="toggleSave(a, $event)">
            <i class="ti" :class="isSaved(a.id) ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
          </button>
        </div>
      </div>
    </StateView>

    <LoadMore v-if="!showSavedOnly" :show="list.hasMore()" :loading="list.loadingMore.value" @more="list.more" />
  </div>
</template>

<style scoped>
.audio-page { gap: 20px; }
.a-top { display: flex; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; gap: 14px; }
.a-top h1 { font-size: 26px; margin: 0 0 4px; }
.a-top p { color: var(--text-2); font-size: 14.5px; margin: 0; }
.a-acts { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }

.a-search {
  display: flex; align-items: center; gap: 8px;
  height: 40px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border); min-width: 220px;
}
.a-search:focus-within { border-color: var(--primary); }
.a-search .ti { color: var(--text-3); font-size: 18px; }
.a-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14px; }
.clr { color: var(--text-3); display: grid; place-items: center; }

.pill-btn {
  display: inline-flex; align-items: center; gap: 6px;
  height: 40px; padding: 0 15px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 13.5px; font-weight: 600; color: var(--text-2);
}
.pill-btn.on, .pill-btn.primary { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.pill-btn .cnt { background: rgba(0, 0, 0, 0.14); padding: 0 7px; border-radius: 999px; font-size: 12px; }

.filter-bar {
  display: flex; align-items: center; justify-content: space-between;
  flex-wrap: wrap; gap: 10px;
}
.fb-left, .fb-right { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.fb-select {
  display: inline-flex; align-items: center; gap: 6px;
  height: 36px; padding: 0 12px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 13px; color: var(--text-2);
}
.fb-select .ti { color: var(--primary); font-size: 16px; }
.fb-select select {
  border: 0; background: none; outline: none; font-size: 13px;
  color: var(--text); font-family: inherit; max-width: 220px; cursor: pointer;
}
.fb-reset {
  display: inline-flex; align-items: center; gap: 5px;
  height: 36px; padding: 0 12px; border-radius: 999px;
  background: var(--primary-soft); color: var(--primary); font-size: 13px; font-weight: 600;
}
.fb-count { font-size: 13px; color: var(--text-3); font-weight: 500; }

.view-switch {
  display: inline-flex; padding: 3px; border-radius: 10px;
  background: var(--surface); border: 1px solid var(--border);
}
.view-switch button {
  width: 32px; height: 28px; border-radius: 7px;
  display: grid; place-items: center; font-size: 17px; color: var(--text-3);
}
.view-switch button.on { background: var(--card); color: var(--primary); box-shadow: var(--shadow-sm); }

/* بطاقات الصوتيات */
.audio-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 14px;
}
.audio-card {
  display: flex; flex-direction: column; gap: 14px;
  padding: 18px 20px; border-radius: 18px;
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  transition: transform .15s ease, border-color .15s ease, box-shadow .15s ease, background .15s ease;
}
.audio-card:hover { transform: translateY(-2px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.audio-card.playing { border-color: var(--primary); background: linear-gradient(135deg, var(--primary-soft), var(--card) 72%); }

.ac-top { display: flex; align-items: flex-start; gap: 14px; }
.play-circle {
  width: 48px; height: 48px; border-radius: 15px; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-size: 20px;
  transition: background .15s ease, color .15s ease, transform .12s ease;
}
.play-circle:hover, .play-circle.on { background: var(--primary); color: var(--on-primary); }
.play-circle:active { transform: scale(0.95); }

.ac-main { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 7px; }
.ac-tags { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; }
.tag {
  font-size: 11.5px; font-weight: 600; color: var(--primary);
  background: var(--primary-soft); padding: 2px 9px; border-radius: 999px;
}
.tag.series { background: var(--surface); color: var(--text-2); border: 1px solid var(--border); }
.tag.series:hover { border-color: var(--primary); color: var(--primary); }

.ac-title {
  font-size: 16px; font-weight: 700; line-height: 1.5; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.audio-card:hover .ac-title { color: var(--primary); }

.ac-foot {
  display: flex; align-items: center; justify-content: space-between; gap: 10px;
  padding-top: 10px; border-top: 1px solid var(--border); margin-top: auto;
}
.ac-meta { display: flex; align-items: center; gap: 12px; font-size: 12.5px; color: var(--text-3); flex-wrap: wrap; }
.ac-meta span { display: inline-flex; align-items: center; gap: 4px; }
.ac-btns { display: flex; align-items: center; gap: 4px; }

.mini-ico {
  width: 32px; height: 32px; border-radius: 50%;
  display: grid; place-items: center; font-size: 16px; color: var(--text-3);
  transition: background .15s ease, color .15s ease;
}
.mini-ico:hover { background: var(--surface); color: var(--primary); }
.mini-ico.on { color: var(--primary); background: var(--primary-soft); }

/* القائمة المضغوطة */
.compact-list {
  display: flex; flex-direction: column;
  background: var(--card); border: 1px solid var(--border); border-radius: 18px; overflow: hidden;
}
.c-row {
  display: flex; align-items: center; gap: 10px;
  padding: 11px 16px; border-bottom: 1px solid var(--border);
  transition: background .15s ease;
}
.c-row:last-child { border-bottom: 0; }
.c-row:hover { background: var(--surface); }
.c-row.playing { background: var(--primary-soft); }
.c-num { width: 26px; text-align: center; font-size: 12.5px; color: var(--text-3); flex-shrink: 0; }
.c-play {
  width: 36px; height: 36px; border-radius: 50%; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-size: 15px;
}
.c-play.on, .c-play:hover { background: var(--primary); color: var(--on-primary); }
.c-info { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.c-info strong { font-size: 14.5px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.c-info span { font-size: 12px; color: var(--text-3); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.c-dur { font-size: 12.5px; color: var(--text-3); flex-shrink: 0; }

/* مؤشر الصوت الحي */
.eq { display: inline-flex; align-items: flex-end; gap: 2.5px; height: 15px; }
.eq.sm { height: 12px; }
.eq i {
  display: block; width: 3px; border-radius: 2px; background: currentColor;
  animation: eq-bounce .8s ease-in-out infinite alternate;
}
.eq i:nth-child(1) { height: 6px; animation-delay: 0s; }
.eq i:nth-child(2) { height: 14px; animation-delay: .2s; }
.eq i:nth-child(3) { height: 9px; animation-delay: .4s; }
@keyframes eq-bounce { from { transform: scaleY(0.35); } to { transform: scaleY(1); } }

@media (max-width: 820px) {
  .audio-grid { grid-template-columns: 1fr; gap: 10px; }
  .a-acts { width: 100%; }
  .a-search { flex: 1; min-width: 0; }
  .c-num { display: none; }
}
</style>
