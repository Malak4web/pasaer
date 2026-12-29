<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { usePaged } from '@/composables/useFetch'
import { usePlayerStore } from '@/stores/player'
import { useSavedStore } from '@/stores/saved'
import { RADIO_STATIONS } from '@/data/muslimTools'
import { date as formatDate, clock, toArDigits } from '@/utils/format'
import { slugPath } from '@/utils/slug'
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
const filterOpen = ref(false)

const audioTopics = ref([])
const audioSeries = ref([])

let timer = null
watch(search, (val) => {
  clearTimeout(timer)
  timer = setTimeout(() => (debouncedSearch.value = val.trim()), 280)
})

const activeFilterCount = computed(() => (seriesId.value ? 1 : 0) + (sort.value ? 1 : 0))

function clearFilters() {
  topic.value = ''
  seriesId.value = ''
  search.value = ''
  debouncedSearch.value = ''
  sort.value = ''
  showSavedOnly.value = false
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

const isCurrent = (a) => player.track?.id === a.id && !player.isLive
const isPlaying = (a) => isCurrent(a) && player.playing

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

function toggleRadio() {
  if (player.isLive && player.playing) player.pause()
  else player.play(RADIO_STATIONS[0])
}
</script>

<template>
  <div class="m-screen m-audio">
    <!-- Quick Action Bar: Search + Filter Button -->
    <div class="ma-top-row">
      <div class="m-search-pill" style="flex: 1">
        <i class="ti ti-search" aria-hidden="true"></i>
        <input v-model="search" type="search" placeholder="ابحث في الصوتيات والخطب..." aria-label="ابحث في الصوتيات" />
        <button v-if="search" type="button" class="m-search-clear" aria-label="مسح" @click="search = ''">
          <i class="ti ti-x"></i>
        </button>
      </div>
      <button type="button" class="ma-filter-btn" :class="{ on: activeFilterCount > 0 }" aria-label="تصفية" @click="filterOpen = true">
        <i class="ti ti-adjustments-horizontal"></i>
        <span v-if="activeFilterCount" class="ma-f-dot">{{ toArDigits(activeFilterCount) }}</span>
      </button>
    </div>

    <!-- Live Radio Mini Banner + Play All -->
    <div class="ma-hero-strip">
      <button type="button" class="ma-play-all" :disabled="!displayed.length" @click="playAll">
        <i class="ti ti-player-play-filled"></i>
        <span>تشغيل الكل</span>
      </button>
      <button type="button" class="ma-radio-pill" :class="{ live: player.isLive && player.playing }" @click="toggleRadio">
        <i class="ti ti-radio"></i>
        <span>{{ player.isLive && player.playing ? 'إيقاف الإذاعة' : 'إذاعة القرآن مباشر' }}</span>
      </button>
    </div>

    <!-- Horizontal Filter Chips -->
    <div class="m-chips" role="group" aria-label="تصفية الصوتيات">
      <button type="button" class="m-chip" :class="{ on: !topic && !showSavedOnly }" @click="showSavedOnly = false; topic = ''">
        الكل
      </button>
      <button type="button" class="m-chip" :class="{ on: showSavedOnly }" @click="showSavedOnly = !showSavedOnly">
        <i class="ti" :class="showSavedOnly ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
        <span>المحفوظات</span>
        <span v-if="savedAudios.length" class="cnt">{{ toArDigits(savedAudios.length) }}</span>
      </button>
      <button
        v-for="t in audioTopics"
        :key="t.slug"
        type="button"
        class="m-chip"
        :class="{ on: !showSavedOnly && topic === t.slug }"
        @click="showSavedOnly = false; topic = t.slug"
      >
        <span>{{ t.name }}</span>
        <span v-if="t.count != null" class="cnt">{{ toArDigits(t.count) }}</span>
      </button>
    </div>

    <!-- Audio List -->
    <StateView
      :loading="!showSavedOnly && list.loading.value"
      :error="!showSavedOnly ? list.error.value : null"
      :empty="!displayed.length"
      :empty-text="showSavedOnly ? 'لم تحفظ أي صوتيات بعد.' : 'لا توجد صوتيات مطابقة لبحثك.'"
      @retry="list.reload"
    >
      <div class="m-group-card">
        <div
          v-for="a in displayed"
          :key="a.key || a.id"
          class="ma-item"
          :class="{ playing: isCurrent(a) }"
        >
          <button
            type="button"
            class="ma-play-btn"
            :class="{ on: isPlaying(a) }"
            :aria-label="isPlaying(a) ? 'إيقاف مؤقت' : `تشغيل ${a.title}`"
            @click="playItem(a)"
          >
            <span v-if="isPlaying(a)" class="m-eq" aria-hidden="true"><i></i><i></i><i></i></span>
            <i v-else class="ti ti-player-play-filled"></i>
          </button>

          <RouterLink :to="slugPath('audio', a.id, a.title)" class="ma-body">
            <strong>{{ a.title }}</strong>
            <span class="ma-sub">
              <template v-if="a.series">{{ a.series.title }} · </template>
              <template v-else-if="a.topic">{{ a.topic.name }} · </template>
              {{ formatDate(a.date) }}
              <template v-if="a.duration"> · {{ clock(a.duration) }}</template>
            </span>
          </RouterLink>

          <button
            type="button"
            class="ma-save"
            :class="{ on: isSaved(a.id) }"
            :aria-label="isSaved(a.id) ? 'إزالة من المحفوظات' : 'حفظ'"
            @click="toggleSave(a, $event)"
          >
            <i class="ti" :class="isSaved(a.id) ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
          </button>
        </div>
      </div>
    </StateView>

    <LoadMore v-if="!showSavedOnly" :show="list.hasMore()" :loading="list.loadingMore.value" @more="list.more" />

    <!-- Native Filter Bottom Sheet -->
    <Teleport to="body">
      <Transition name="m-fade">
        <div v-if="filterOpen" class="m-sheet-backdrop" @click="filterOpen = false"></div>
      </Transition>
      <Transition name="m-sheet-up">
        <aside v-if="filterOpen" class="m-sheet" aria-label="تصفية وترتيب الصوتيات">
          <div class="m-sheet-handle" @click="filterOpen = false"><span></span></div>
          <div class="m-sheet-head">
            <h3>تصفية وترتيب الصوتيات</h3>
            <button type="button" class="m-sheet-close" aria-label="إغلاق" @click="filterOpen = false">
              <i class="ti ti-x"></i>
            </button>
          </div>

          <div class="mf-group">
            <label>الترتيب</label>
            <div class="m-segmented">
              <button type="button" :class="{ on: sort === '' }" @click="sort = ''">الأحدث</button>
              <button type="button" :class="{ on: sort === 'popular' }" @click="sort = 'popular'">الأكثر استماعاً</button>
              <button type="button" :class="{ on: sort === 'oldest' }" @click="sort = 'oldest'">الأقدم</button>
            </div>
          </div>

          <div v-if="audioSeries.length" class="mf-group">
            <label>السلسلة الصوتية</label>
            <select v-model="seriesId" class="mf-select">
              <option value="">كل السلاسل الصوتية</option>
              <option v-for="s in audioSeries" :key="s.id" :value="String(s.id)">
                {{ s.title }} ({{ toArDigits(s.count) }})
              </option>
            </select>
          </div>

          <div class="mf-actions">
            <button type="button" class="mf-btn ghost" @click="clearFilters(); filterOpen = false">مسح الكل</button>
            <button type="button" class="mf-btn primary" @click="filterOpen = false">تطبيق</button>
          </div>
        </aside>
      </Transition>
    </Teleport>
  </div>
</template>

<style scoped>
.ma-top-row {
  display: flex;
  align-items: center;
  gap: 8px;
}
.ma-filter-btn {
  position: relative;
  width: 44px;
  height: 44px;
  border-radius: 14px;
  flex-shrink: 0;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-sm);
  display: grid;
  place-items: center;
  font-size: 20px;
  color: var(--text);
}
.ma-filter-btn.on {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}
.ma-f-dot {
  position: absolute;
  top: -4px;
  inset-inline-end: -4px;
  min-width: 18px;
  height: 18px;
  padding: 0 5px;
  border-radius: 999px;
  background: var(--primary);
  color: var(--on-primary);
  font-size: 10.5px;
  font-weight: 700;
  display: grid;
  place-items: center;
}

.ma-hero-strip {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 10px;
}
.ma-play-all,
.ma-radio-pill {
  height: 42px;
  border-radius: 14px;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  font-size: 13.5px;
  font-weight: 600;
}
.ma-play-all {
  background: var(--primary);
  color: var(--on-primary);
}
.ma-radio-pill {
  background: var(--m-card);
  border: 1px solid var(--m-border);
  color: var(--primary);
}
.ma-radio-pill.live {
  background: var(--primary-soft);
  border-color: var(--primary);
}

.ma-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 13px 14px;
  border-bottom: 1px solid var(--m-border);
}
.ma-item:last-child { border-bottom: 0; }
.ma-item.playing { background: color-mix(in srgb, var(--primary-soft) 65%, transparent); }

.ma-play-btn {
  width: 44px;
  height: 44px;
  border-radius: 14px;
  flex-shrink: 0;
  background: var(--primary-soft);
  color: var(--primary);
  display: grid;
  place-items: center;
  font-size: 17px;
}
.ma-play-btn.on {
  background: var(--primary);
  color: var(--on-primary);
}

.ma-body {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 3px;
}
.ma-body strong {
  font-size: 14.5px;
  font-weight: 600;
  line-height: 1.4;
  color: var(--text);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.ma-sub {
  font-size: 12px;
  color: var(--text-3);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.ma-save {
  width: 36px;
  height: 36px;
  border-radius: 50%;
  flex-shrink: 0;
  display: grid;
  place-items: center;
  color: var(--text-3);
  font-size: 18px;
}
.ma-save.on {
  color: var(--primary);
  background: var(--primary-soft);
}

/* Filter sheet internals */
.mf-group {
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.mf-group label {
  font-size: 13px;
  font-weight: 700;
  color: var(--text-2);
}
.mf-select {
  height: 44px;
  padding: 0 14px;
  border-radius: 12px;
  border: 1px solid var(--m-border);
  background: var(--m-surface);
  color: var(--text);
  font-family: inherit;
  font-size: 14px;
}
.mf-actions {
  display: grid;
  grid-template-columns: 1fr 1.5fr;
  gap: 10px;
  margin-top: 6px;
}
.mf-btn {
  height: 44px;
  border-radius: 14px;
  font-size: 14.5px;
  font-weight: 700;
}
.mf-btn.ghost {
  background: var(--m-surface);
  color: var(--text-2);
}
.mf-btn.primary {
  background: var(--primary);
  color: var(--on-primary);
}
</style>
