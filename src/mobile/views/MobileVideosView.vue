<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { usePaged } from '@/composables/useFetch'
import { useSiteStore } from '@/stores/site'
import { useVideoStore } from '@/stores/videos'
import { toArDigits, relDate, compactNum } from '@/utils/format'
import { slugPath } from '@/utils/slug'
import VideoThumb from '@/components/VideoThumb.vue'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'

const store = useSiteStore()
const vs = useVideoStore()

const topic = ref('')
const seriesId = ref('')
const length = ref('')
const sort = ref('new')
const search = ref('')
const debouncedSearch = ref('')
const showSavedOnly = ref(false)
const filterOpen = ref(false)

let searchTimer = null
watch(search, (val) => {
  clearTimeout(searchTimer)
  searchTimer = setTimeout(() => (debouncedSearch.value = val.trim()), 300)
})

const list = usePaged(
  (page) =>
    api.videos({
      topic: topic.value,
      series: seriesId.value,
      length: length.value,
      sort: sort.value,
      q: debouncedSearch.value,
      page,
    }),
  [topic, seriesId, length, sort, debouncedSearch]
)

const videoSeries = ref([])
api.videos({ page: 1 }).then((res) => {
  if (Array.isArray(res?.series)) videoSeries.value = res.series
}).catch(() => {})

const displayedItems = computed(() => {
  if (!showSavedOnly.value) return list.items.value
  const q = search.value.trim().toLowerCase()
  return q ? vs.saved.filter((v) => (v.title || '').toLowerCase().includes(q)) : vs.saved
})

const activeFilterCount = computed(() =>
  (topic.value ? 1 : 0) + (length.value ? 1 : 0) + (sort.value !== 'new' ? 1 : 0)
)

function clearFilters() {
  topic.value = ''
  seriesId.value = ''
  length.value = ''
  sort.value = 'new'
  search.value = ''
  debouncedSearch.value = ''
  showSavedOnly.value = false
}

function toggleSave(v, e) {
  e.preventDefault()
  e.stopPropagation()
  vs.toggleSave(v)
}
</script>

<template>
  <div class="m-screen m-videos">
    <!-- Search + Filter Row -->
    <div class="mv-top-row">
      <div class="m-search-pill" style="flex: 1">
        <i class="ti ti-search" aria-hidden="true"></i>
        <input v-model="search" type="search" placeholder="ابحث في المرئيات..." aria-label="ابحث في المرئيات" />
        <button v-if="search" type="button" class="m-search-clear" aria-label="مسح" @click="search = ''">
          <i class="ti ti-x"></i>
        </button>
      </div>

      <button type="button" class="mv-filter-btn" :class="{ on: activeFilterCount > 0 }" aria-label="تصفية" @click="filterOpen = true">
        <i class="ti ti-adjustments-horizontal"></i>
        <span v-if="activeFilterCount" class="mv-f-dot">{{ toArDigits(activeFilterCount) }}</span>
      </button>
    </div>

    <!-- Series & Saved Chips -->
    <div class="m-chips" role="group" aria-label="السلاسل المرئية">
      <button type="button" class="m-chip" :class="{ on: !seriesId && !showSavedOnly }" @click="showSavedOnly = false; seriesId = ''">
        الكل
      </button>
      <button type="button" class="m-chip" :class="{ on: showSavedOnly }" @click="showSavedOnly = !showSavedOnly">
        <i class="ti" :class="showSavedOnly ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
        <span>شاهد لاحقًا</span>
        <span v-if="vs.saved.length" class="cnt">{{ toArDigits(vs.saved.length) }}</span>
      </button>
      <button
        v-for="s in videoSeries"
        :key="s.id"
        type="button"
        class="m-chip"
        :class="{ on: !showSavedOnly && seriesId === String(s.id) }"
        @click="showSavedOnly = false; seriesId = seriesId === String(s.id) ? '' : String(s.id)"
      >
        <span>{{ s.title }}</span>
        <span class="cnt">{{ toArDigits(s.count) }}</span>
      </button>
    </div>

    <!-- Native Feed of 16:9 Mobile Video Cards -->
    <StateView
      :loading="!showSavedOnly && list.loading.value"
      :error="!showSavedOnly ? list.error.value : null"
      :empty="!displayedItems.length"
      :empty-text="showSavedOnly ? 'قائمة «شاهد لاحقًا» فارغة.' : 'لا توجد مقاطع مطابقة.'"
      skeleton="grid"
      @retry="list.reload"
    >
      <div class="mv-feed">
        <RouterLink v-for="v in displayedItems" :key="v.key || v.id" :to="slugPath('videos', v.id, v.title)" class="mv-card">
          <div class="mv-thumb-wrap">
            <VideoThumb :video="v" />
            <span v-if="vs.isWatched(v.id)" class="mv-watched">
              <i class="ti ti-check"></i> شُوهد
            </span>
            <button
              type="button"
              class="mv-bm"
              :class="{ on: vs.isSaved(v.id) }"
              :aria-label="vs.isSaved(v.id) ? 'إزالة من شاهد لاحقًا' : 'حفظ للمشاهدة لاحقًا'"
              @click="toggleSave(v, $event)"
            >
              <i class="ti" :class="vs.isSaved(v.id) ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
            </button>
          </div>

          <div class="mv-info">
            <h3>{{ v.title }}</h3>
            <p class="mv-meta">
              <span v-if="v.series" class="mv-series">{{ v.series.title }}</span>
              <template v-else-if="v.topic">{{ v.topic.name }}</template>
              · {{ compactNum(v.views) }} مشاهدة · {{ relDate(v.date) }}
            </p>
          </div>
        </RouterLink>
      </div>
    </StateView>

    <LoadMore v-if="!showSavedOnly" :show="list.hasMore()" :loading="list.loadingMore.value" @more="list.more" />

    <!-- Native Filter Bottom Sheet -->
    <Teleport to="body">
      <Transition name="m-fade">
        <div v-if="filterOpen" class="m-sheet-backdrop" @click="filterOpen = false"></div>
      </Transition>
      <Transition name="m-sheet-up">
        <aside v-if="filterOpen" class="m-sheet" aria-label="تصفية المرئيات">
          <div class="m-sheet-handle" @click="filterOpen = false"><span></span></div>
          <div class="m-sheet-head">
            <h3>تصفية المرئيات</h3>
            <button type="button" class="m-sheet-close" aria-label="إغلاق" @click="filterOpen = false">
              <i class="ti ti-x"></i>
            </button>
          </div>

          <div class="mf-group">
            <label>الترتيب</label>
            <div class="m-segmented">
              <button type="button" :class="{ on: sort === 'new' }" @click="sort = 'new'">الأحدث</button>
              <button type="button" :class="{ on: sort === 'popular' }" @click="sort = 'popular'">الأكثر مشاهدة</button>
            </div>
          </div>

          <div class="mf-group">
            <label>مدة المقطع</label>
            <div class="mf-pills">
              <button type="button" class="m-chip" :class="{ on: length === '' }" @click="length = ''">الكل</button>
              <button type="button" class="m-chip" :class="{ on: length === 'short' }" @click="length = 'short'">قصيرة (&lt; ١٠ د)</button>
              <button type="button" class="m-chip" :class="{ on: length === 'medium' }" @click="length = 'medium'">متوسطة</button>
              <button type="button" class="m-chip" :class="{ on: length === 'long' }" @click="length = 'long'">دروس كاملة</button>
            </div>
          </div>

          <div class="mf-group">
            <label>الموضوع</label>
            <select v-model="topic" class="mf-select">
              <option value="">كل المواضيع</option>
              <option v-for="t in store.topics" :key="t.slug" :value="t.slug">{{ t.name }}</option>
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
.mv-top-row {
  display: flex;
  align-items: center;
  gap: 8px;
}
.mv-filter-btn {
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
.mv-filter-btn.on {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}
.mv-f-dot {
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

.mv-feed {
  display: flex;
  flex-direction: column;
  gap: 14px;
}
.mv-card {
  display: flex;
  flex-direction: column;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-sm);
  overflow: hidden;
}
.mv-thumb-wrap { position: relative; }
.mv-bm {
  position: absolute;
  top: 10px;
  inset-inline-end: 10px;
  width: 36px;
  height: 36px;
  border-radius: 50%;
  background: rgba(15, 23, 20, 0.72);
  backdrop-filter: blur(6px);
  color: #fff;
  display: grid;
  place-items: center;
  font-size: 18px;
  z-index: 2;
}
.mv-bm.on { background: var(--primary); color: var(--on-primary); }
.mv-watched {
  position: absolute;
  top: 10px;
  inset-inline-start: 10px;
  display: inline-flex;
  align-items: center;
  gap: 3px;
  padding: 3px 9px;
  border-radius: 999px;
  background: rgba(15, 23, 20, 0.76);
  color: #bbf7d0;
  font-size: 11px;
  font-weight: 600;
  z-index: 2;
}
.mv-info {
  padding: 12px 14px 14px;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.mv-info h3 {
  font-size: 15.5px;
  font-weight: 700;
  line-height: 1.45;
  color: var(--text);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mv-meta { font-size: 12.5px; color: var(--text-3); }
.mv-series { color: var(--primary); font-weight: 600; }

.mf-group { display: flex; flex-direction: column; gap: 8px; }
.mf-group label { font-size: 13px; font-weight: 700; color: var(--text-2); }
.mf-pills { display: flex; flex-wrap: wrap; gap: 8px; }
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
.mf-actions { display: grid; grid-template-columns: 1fr 1.5fr; gap: 10px; margin-top: 6px; }
.mf-btn { height: 44px; border-radius: 14px; font-size: 14.5px; font-weight: 700; }
.mf-btn.ghost { background: var(--m-surface); color: var(--text-2); }
.mf-btn.primary { background: var(--primary); color: var(--on-primary); }
</style>
