<script setup>
import { ref, computed, watch } from 'vue'
import { api, shareUrl } from '@/api'
import { usePaged } from '@/composables/useFetch'
import { useSavedStore } from '@/stores/saved'
import { date as formatDate, toArDigits } from '@/utils/format'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'
import PostModal from '@/components/PostModal.vue'

const MONTHS = [
  { v: 1, label: 'يناير' }, { v: 2, label: 'فبراير' }, { v: 3, label: 'مارس' },
  { v: 4, label: 'أبريل' }, { v: 5, label: 'مايو' }, { v: 6, label: 'يونيو' },
  { v: 7, label: 'يوليو' }, { v: 8, label: 'أغسطس' }, { v: 9, label: 'سبتمبر' },
  { v: 10, label: 'أكتوبر' }, { v: 11, label: 'نوفمبر' }, { v: 12, label: 'ديسمبر' },
]

const savedStore = useSavedStore()
const savedPosts = computed(() => savedStore.posts)
const isSaved = (id) => savedStore.isPostSaved(id)

function toggleSave(post, e) {
  e?.preventDefault()
  e?.stopPropagation()
  savedStore.togglePost(post)
}

const copiedId = ref(null)
async function sharePost(post, e) {
  e?.preventDefault()
  e?.stopPropagation()
  const url = shareUrl('posts', post.id)
  if (navigator.share) {
    try { await navigator.share({ title: post.title, text: post.excerpt, url }); return } catch {}
  }
  try {
    await navigator.clipboard.writeText(url)
    copiedId.value = post.id
    setTimeout(() => (copiedId.value = null), 1800)
  } catch {}
}

const topic = ref('')
const search = ref('')
const debouncedSearch = ref('')
const year = ref('')
const month = ref('')
const sort = ref('')
const showSavedOnly = ref(false)
const filterOpen = ref(false)

const postTopics = ref([])
const postYears = ref([])

let timer = null
watch(search, (val) => {
  clearTimeout(timer)
  timer = setTimeout(() => (debouncedSearch.value = val.trim()), 300)
})

const activeFilterCount = computed(() =>
  (year.value ? 1 : 0) + (month.value ? 1 : 0) + (sort.value ? 1 : 0)
)

function clearFilters() {
  topic.value = ''
  search.value = ''
  debouncedSearch.value = ''
  year.value = ''
  month.value = ''
  sort.value = ''
  showSavedOnly.value = false
}

const list = usePaged(
  async (page) => {
    const res = await api.posts({
      topic: topic.value,
      q: debouncedSearch.value,
      year: year.value,
      month: month.value,
      sort: sort.value,
      page,
    })
    if (page === 1) {
      if (Array.isArray(res.topics)) postTopics.value = res.topics
      if (Array.isArray(res.years)) postYears.value = res.years
    }
    return res
  },
  [topic, debouncedSearch, year, month, sort]
)

const allDisplayed = computed(() => {
  if (!showSavedOnly.value) return list.items.value
  const q = search.value.trim().toLowerCase()
  let rows = savedPosts.value.filter((p) => {
    if (q && !(p.title + ' ' + (p.excerpt || '')).toLowerCase().includes(q)) return false
    if (topic.value && p.topic?.slug !== topic.value) return false
    return true
  })
  if (sort.value === 'oldest') rows = [...rows].reverse()
  return rows
})

const activePostId = ref(null)
const activeIndex = computed(() => allDisplayed.value.findIndex((p) => p.id === activePostId.value))
const activePost = computed(() => (activeIndex.value >= 0 ? allDisplayed.value[activeIndex.value] : null))
</script>

<template>
  <div class="m-screen m-posts">
    <!-- Search + Filter -->
    <div class="mp-top-row">
      <div class="m-search-pill" style="flex: 1">
        <i class="ti ti-search" aria-hidden="true"></i>
        <input v-model="search" type="search" placeholder="ابحث في المنشورات والخواطر..." aria-label="ابحث في المنشورات" />
        <button v-if="search" type="button" class="m-search-clear" aria-label="مسح" @click="search = ''">
          <i class="ti ti-x"></i>
        </button>
      </div>

      <button type="button" class="mp-filter-btn" :class="{ on: activeFilterCount > 0 }" aria-label="تصفية" @click="filterOpen = true">
        <i class="ti ti-adjustments-horizontal"></i>
        <span v-if="activeFilterCount" class="mp-f-dot">{{ toArDigits(activeFilterCount) }}</span>
      </button>
    </div>

    <!-- Topic & Saved Chips -->
    <div class="m-chips" role="group" aria-label="تصنيفات المنشورات">
      <button type="button" class="m-chip" :class="{ on: !topic && !showSavedOnly }" @click="showSavedOnly = false; topic = ''">
        الكل
      </button>
      <button type="button" class="m-chip" :class="{ on: showSavedOnly }" @click="showSavedOnly = !showSavedOnly">
        <i class="ti" :class="showSavedOnly ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
        <span>المحفوظات</span>
        <span v-if="savedPosts.length" class="cnt">{{ toArDigits(savedPosts.length) }}</span>
      </button>
      <button
        v-for="t in postTopics"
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

    <!-- Editorial Feed -->
    <StateView
      :loading="!showSavedOnly && list.loading.value"
      :error="!showSavedOnly ? list.error.value : null"
      :empty="!allDisplayed.length"
      :empty-text="showSavedOnly ? 'لم تحفظ أي منشورات بعد.' : 'لا توجد منشورات مطابقة.'"
      @retry="list.reload"
    >
      <div class="mp-feed">
        <article
          v-for="(p, idx) in allDisplayed"
          :key="p.key || p.id"
          class="mp-card"
          :class="{ featured: idx === 0 && !showSavedOnly && !debouncedSearch && !topic }"
          @click="activePostId = p.id"
        >
          <div class="mpc-meta">
            <span v-if="p.topic" class="mpc-tag">{{ p.topic.name }}</span>
            <span class="mpc-read"><i class="ti ti-clock"></i> {{ toArDigits(p.readMinutes || 1) }} د</span>
            <button
              type="button"
              class="mpc-save"
              :class="{ on: isSaved(p.id) }"
              :aria-label="isSaved(p.id) ? 'إزالة من المحفوظات' : 'حفظ'"
              @click="toggleSave(p, $event)"
            >
              <i class="ti" :class="isSaved(p.id) ? 'ti-bookmark-filled' : 'ti-bookmark'"></i>
            </button>
          </div>

          <h3>{{ p.title }}</h3>
          <p v-if="p.excerpt" class="mpc-excerpt">{{ p.excerpt }}</p>

          <div class="mpc-foot">
            <span class="mpc-date">{{ formatDate(p.date) }}</span>
            <div class="mpc-acts">
              <button type="button" class="mpc-share" aria-label="مشاركة" @click="sharePost(p, $event)">
                <i class="ti" :class="copiedId === p.id ? 'ti-check' : 'ti-share'"></i>
              </button>
              <span class="mpc-more">اقرأ <i class="ti ti-arrow-left"></i></span>
            </div>
          </div>
        </article>
      </div>
    </StateView>

    <LoadMore v-if="!showSavedOnly" :show="list.hasMore()" :loading="list.loadingMore.value" @more="list.more" />

    <PostModal
      :post="activePost"
      :has-prev="activeIndex > 0"
      :has-next="activeIndex >= 0 && activeIndex < allDisplayed.length - 1"
      :saved="activePost ? isSaved(activePost.id) : false"
      @close="activePostId = null"
      @prev="activeIndex > 0 && (activePostId = allDisplayed[activeIndex - 1].id)"
      @next="activeIndex < allDisplayed.length - 1 && (activePostId = allDisplayed[activeIndex + 1].id)"
      @toggle-save="toggleSave"
    />

    <!-- Filter Bottom Sheet -->
    <Teleport to="body">
      <Transition name="m-fade">
        <div v-if="filterOpen" class="m-sheet-backdrop" @click="filterOpen = false"></div>
      </Transition>
      <Transition name="m-sheet-up">
        <aside v-if="filterOpen" class="m-sheet" aria-label="تصفية المنشورات">
          <div class="m-sheet-handle" @click="filterOpen = false"><span></span></div>
          <div class="m-sheet-head">
            <h3>تصفية وترتيب المنشورات</h3>
            <button type="button" class="m-sheet-close" aria-label="إغلاق" @click="filterOpen = false">
              <i class="ti ti-x"></i>
            </button>
          </div>

          <div class="mf-group">
            <label>الترتيب</label>
            <div class="m-segmented">
              <button type="button" :class="{ on: sort === '' }" @click="sort = ''">الأحدث أولاً</button>
              <button type="button" :class="{ on: sort === 'oldest' }" @click="sort = 'oldest'">الأقدم أولاً</button>
            </div>
          </div>

          <div class="mf-row2">
            <div class="mf-group">
              <label>السنة</label>
              <select v-model="year" class="mf-select">
                <option value="">الكل</option>
                <option v-for="y in postYears" :key="y" :value="String(y)">{{ toArDigits(y) }}</option>
              </select>
            </div>
            <div class="mf-group">
              <label>الشهر</label>
              <select v-model="month" class="mf-select">
                <option value="">الكل</option>
                <option v-for="m in MONTHS" :key="m.v" :value="String(m.v)">{{ m.label }}</option>
              </select>
            </div>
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
.mp-top-row { display: flex; align-items: center; gap: 8px; }
.mp-filter-btn {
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
.mp-filter-btn.on { background: var(--primary-soft); border-color: var(--primary); color: var(--primary); }
.mp-f-dot {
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

.mp-feed { display: flex; flex-direction: column; gap: 12px; }
.mp-card {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding: 16px;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-sm);
  cursor: pointer;
}
.mp-card.featured {
  background: linear-gradient(145deg, var(--primary-soft), var(--m-card) 70%);
  border-color: color-mix(in srgb, var(--primary) 35%, var(--m-border));
}
.mpc-meta { display: flex; align-items: center; gap: 8px; }
.mpc-tag {
  font-size: 11.5px;
  font-weight: 700;
  color: var(--primary);
  background: var(--primary-soft);
  padding: 2px 10px;
  border-radius: 999px;
}
.mpc-read {
  font-size: 12px;
  color: var(--text-3);
  display: inline-flex;
  align-items: center;
  gap: 3px;
}
.mpc-save {
  margin-inline-start: auto;
  width: 34px;
  height: 34px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  color: var(--text-3);
  font-size: 18px;
}
.mpc-save.on { color: var(--primary); background: var(--primary-soft); }

.mp-card h3 {
  font-size: 16.5px;
  font-weight: 700;
  line-height: 1.48;
  color: var(--text);
}
.mpc-excerpt {
  font-size: 14px;
  line-height: 1.8;
  color: var(--text-2);
  display: -webkit-box;
  -webkit-line-clamp: 3;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mpc-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding-top: 10px;
  border-top: 1px solid var(--m-border);
}
.mpc-date { font-size: 12px; color: var(--text-3); }
.mpc-acts { display: flex; align-items: center; gap: 10px; }
.mpc-share {
  width: 32px;
  height: 32px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  color: var(--text-3);
  font-size: 16px;
}
.mpc-more {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 13px;
  font-weight: 700;
  color: var(--primary);
}

.mf-row2 { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
.mf-group { display: flex; flex-direction: column; gap: 8px; }
.mf-group label { font-size: 13px; font-weight: 700; color: var(--text-2); }
.mf-select {
  height: 44px;
  padding: 0 12px;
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
