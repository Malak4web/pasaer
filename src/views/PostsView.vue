<script setup>
import { ref, computed, watch } from 'vue'
import { api, shareUrl } from '@/api'
import { usePaged } from '@/composables/useFetch'
import { useSavedStore } from '@/stores/saved'
import { date as formatDate, toArDigits } from '@/utils/format'
import { slugPath } from '@/utils/slug'
import TopicChips from '@/components/TopicChips.vue'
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
const fromDate = ref('')
const toDate = ref('')
const sort = ref('')
const showRange = ref(false)
const showSavedOnly = ref(false)
const mobileFiltersOpen = ref(false)

const postTopics = ref(null)
const postYears = ref([])

let timer = null
watch(search, (val) => {
  clearTimeout(timer)
  timer = setTimeout(() => (debouncedSearch.value = val.trim()), 300)
})

const hasActiveFilters = computed(() =>
  Boolean(topic.value || debouncedSearch.value || year.value || month.value || fromDate.value || toDate.value || sort.value)
)

function clearFilters() {
  topic.value = ''
  search.value = ''
  debouncedSearch.value = ''
  year.value = ''
  month.value = ''
  fromDate.value = ''
  toDate.value = ''
  sort.value = ''
}

const list = usePaged(
  async (page) => {
    const res = await api.posts({
      topic: topic.value,
      q: debouncedSearch.value,
      year: year.value,
      month: month.value,
      from: fromDate.value,
      to: toDate.value,
      sort: sort.value,
      page,
    })
    if (page === 1) {
      if (Array.isArray(res.topics)) postTopics.value = res.topics
      if (Array.isArray(res.years)) postYears.value = res.years
    }
    return res
  },
  [topic, debouncedSearch, year, month, fromDate, toDate, sort]
)

const allDisplayed = computed(() => {
  if (!showSavedOnly.value) return list.items.value
  const q = search.value.trim().toLowerCase()
  let rows = savedPosts.value.filter((p) => {
    if (q && !(p.title + ' ' + (p.excerpt || '')).toLowerCase().includes(q)) return false
    if (topic.value && p.topic?.slug !== topic.value) return false
    const dt = p.date ? new Date(p.date) : null
    if (year.value && (!dt || dt.getFullYear() !== Number(year.value))) return false
    if (month.value && (!dt || dt.getMonth() + 1 !== Number(month.value))) return false
    if (fromDate.value && (!p.date || p.date.slice(0, 10) < fromDate.value)) return false
    if (toDate.value && (!p.date || p.date.slice(0, 10) > toDate.value)) return false
    return true
  })
  if (sort.value === 'oldest') rows = [...rows].reverse()
  return rows
})

const totalCount = computed(() => (showSavedOnly.value ? allDisplayed.value.length : (list.meta.value?.total ?? null)))
const showHero = computed(() => !showSavedOnly.value && !hasActiveFilters.value && allDisplayed.value.length > 0)
const heroPost = computed(() => (showHero.value ? allDisplayed.value[0] : null))
const gridPosts = computed(() => (showHero.value ? allDisplayed.value.slice(1) : allDisplayed.value))

const activePostId = ref(null)
const activeIndex = computed(() => allDisplayed.value.findIndex((p) => p.id === activePostId.value))
const activePost = computed(() => (activeIndex.value >= 0 ? allDisplayed.value[activeIndex.value] : null))
const openPost = (post) => { activePostId.value = post.id }
const closePost = () => { activePostId.value = null }
const prevPost = () => { if (activeIndex.value > 0) activePostId.value = allDisplayed.value[activeIndex.value - 1].id }
const nextPost = () => { if (activeIndex.value >= 0 && activeIndex.value < allDisplayed.value.length - 1) activePostId.value = allDisplayed.value[activeIndex.value + 1].id }
</script>

<template>
  <div class="page posts-page">
    <header class="p-top">
      <div>
        <h1>المنشورات والخواطر</h1>
        <p>كتابات ومقالات ووقفات دعوية هادئة تُقرأ في دقائق.</p>
      </div>
      <div class="p-acts">
        <div class="p-search">
          <i class="ti ti-search" aria-hidden="true"></i>
          <input v-model="search" type="search" placeholder="ابحث في المنشورات..." aria-label="ابحث في المنشورات" />
          <button v-if="search" type="button" class="clr-search" aria-label="مسح البحث" @click="search = ''">
            <i class="ti ti-x"></i>
          </button>
        </div>
        <button type="button" class="saved-btn" :class="{ on: showSavedOnly }" @click="showSavedOnly = !showSavedOnly">
          <i class="ti" :class="showSavedOnly ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
          <span>المحفوظات</span>
          <span v-if="savedPosts.length" class="cnt">{{ toArDigits(savedPosts.length) }}</span>
        </button>
      </div>
    </header>

    <TopicChips v-if="!showSavedOnly" v-model="topic" :topics="postTopics" />

    <!-- شريط فلترة التاريخ والترتيب -->
    <section class="date-bar" aria-label="تصفية المنشورات بالتاريخ">
      <div class="db-mobile-head">
        <button type="button" class="db-toggle" :class="{ on: mobileFiltersOpen || hasActiveFilters }" @click="mobileFiltersOpen = !mobileFiltersOpen">
          <i class="ti ti-adjustments-horizontal" aria-hidden="true"></i>
          <span>تصفية وترتيب</span>
        </button>
        <span v-if="totalCount !== null" class="db-count">{{ toArDigits(totalCount) }} منشور</span>
      </div>

      <div class="db-controls" :class="{ 'm-open': mobileFiltersOpen }">
        <label class="db-field">
          <i class="ti ti-calendar-event" aria-hidden="true"></i>
          <select v-model="year" aria-label="تصفية حسب السنة">
            <option value="">كل السنوات</option>
            <option v-for="y in postYears" :key="y" :value="String(y)">{{ toArDigits(y) }}</option>
          </select>
        </label>

        <label class="db-field">
          <i class="ti ti-calendar-month" aria-hidden="true"></i>
          <select v-model="month" aria-label="تصفية حسب الشهر">
            <option value="">كل الشهور</option>
            <option v-for="m in MONTHS" :key="m.v" :value="String(m.v)">{{ m.label }}</option>
          </select>
        </label>

        <label class="db-field">
          <i class="ti ti-arrows-sort" aria-hidden="true"></i>
          <select v-model="sort" aria-label="ترتيب المنشورات">
            <option value="">الأحدث أولاً</option>
            <option value="oldest">الأقدم أولاً</option>
          </select>
        </label>

        <button type="button" class="db-toggle" :class="{ on: showRange || fromDate || toDate }" @click="showRange = !showRange">
          <i class="ti ti-calendar-stats"></i>
          <span>فترة محددة</span>
        </button>

        <button v-if="hasActiveFilters" type="button" class="db-reset" @click="clearFilters">
          <i class="ti ti-rotate-clockwise"></i>
          <span>مسح الفلاتر</span>
        </button>

        <span v-if="totalCount !== null" class="db-count">
          {{ toArDigits(totalCount) }} منشور
        </span>
      </div>

      <div v-if="showRange || fromDate || toDate" class="db-range">
        <label class="db-date-input">
          <span>من</span>
          <input v-model="fromDate" type="date" aria-label="من تاريخ" />
        </label>
        <label class="db-date-input">
          <span>إلى</span>
          <input v-model="toDate" type="date" aria-label="إلى تاريخ" />
        </label>
      </div>
    </section>

    <StateView
      :loading="!showSavedOnly && list.loading.value"
      :error="!showSavedOnly ? list.error.value : null"
      :empty="!allDisplayed.length"
      :empty-text="showSavedOnly ? 'لم تحفظ أي منشورات مطابقة بعد.' : 'لا توجد منشورات مطابقة لمعايير البحث أو التاريخ.'"
      @retry="list.reload"
    >
      <!-- المنشور المميّز (Hero Editorial Card) -->
      <article v-if="heroPost" class="hero-post" @click="openPost(heroPost)">
        <div class="hp-meta">
          <span class="hp-badge"><i class="ti ti-sparkles"></i> أحدث منشور</span>
          <span v-if="heroPost.topic" class="topic-pill">{{ heroPost.topic.name }}</span>
          <span class="dot-sep"><i class="ti ti-calendar"></i> {{ formatDate(heroPost.date) }} · {{ toArDigits(heroPost.readMinutes || 1) }} د قراءة</span>
          <button
            type="button"
            class="ico-btn"
            :class="{ on: isSaved(heroPost.id) }"
            :aria-label="isSaved(heroPost.id) ? 'إزالة من المحفوظات' : 'حفظ المنشور'"
            @click="toggleSave(heroPost, $event)"
          >
            <i class="ti" :class="isSaved(heroPost.id) ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
          </button>
        </div>
        <h2>
          <a :href="slugPath('posts', heroPost.id, heroPost.title)" @click.prevent.stop="openPost(heroPost)">{{ heroPost.title }}</a>
        </h2>
        <p v-if="heroPost.excerpt" class="hp-excerpt">{{ heroPost.excerpt }}</p>
        <div class="hp-foot">
          <span class="read-more">اقرأ المنشور كاملًا <i class="ti ti-arrow-left"></i></span>
          <button type="button" class="share-mini" aria-label="مشاركة المنشور" @click="sharePost(heroPost, $event)">
            <i class="ti" :class="copiedId === heroPost.id ? 'ti-check' : 'ti-share'"></i>
            {{ copiedId === heroPost.id ? 'تم النسخ' : 'مشاركة' }}
          </button>
        </div>
      </article>

      <!-- شبكة بطاقات تحريرية مريحة للعين -->
      <div class="editorial-grid">
        <article
          v-for="p in gridPosts"
          :key="p.key || p.id"
          class="post-card"
          @click="openPost(p)"
        >
          <div class="pc-top">
            <span v-if="p.topic" class="topic-pill">{{ p.topic.name }}</span>
            <span class="pc-time"><i class="ti ti-clock"></i> {{ toArDigits(p.readMinutes || 1) }} د</span>
            <button
              type="button"
              class="ico-btn"
              :class="{ on: isSaved(p.id) }"
              :title="isSaved(p.id) ? 'إزالة من المحفوظات' : 'حفظ للقراءة لاحقًا'"
              :aria-label="isSaved(p.id) ? 'إزالة من المحفوظات' : 'حفظ للقراءة لاحقًا'"
              @click="toggleSave(p, $event)"
            >
              <i class="ti" :class="isSaved(p.id) ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
            </button>
          </div>

          <h3>
            <a :href="slugPath('posts', p.id, p.title)" @click.prevent.stop="openPost(p)">{{ p.title }}</a>
          </h3>
          <p v-if="p.excerpt" class="pc-excerpt">{{ p.excerpt }}</p>

          <div class="pc-foot">
            <span class="pc-date"><i class="ti ti-calendar"></i> {{ formatDate(p.date) }}</span>
            <div class="pc-foot-acts">
              <button type="button" class="share-mini" aria-label="مشاركة المنشور" @click="sharePost(p, $event)">
                <i class="ti" :class="copiedId === p.id ? 'ti-check' : 'ti-share'"></i>
              </button>
              <span class="read-more sm">اقرأ <i class="ti ti-arrow-left"></i></span>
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
      @close="closePost"
      @prev="prevPost"
      @next="nextPost"
      @toggle-save="toggleSave"
    />
  </div>
</template>

<style scoped>
.posts-page { gap: 22px; }
.p-top { display: flex; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; gap: 14px; }
.p-top h1 { font-size: 26px; margin: 0 0 4px; }
.p-top p { color: var(--text-2); font-size: 14.5px; margin: 0; }
.p-acts { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }

.p-search {
  display: flex; align-items: center; gap: 8px;
  height: 40px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border); min-width: 220px;
}
.p-search:focus-within { border-color: var(--primary); }
.p-search .ti { color: var(--text-3); font-size: 18px; }
.p-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14px; }
.clr-search { color: var(--text-3); font-size: 15px; display: grid; place-items: center; padding: 2px; border-radius: 50%; }
.clr-search:hover { background: var(--surface); color: var(--text); }

/* شريط فلترة التاريخ */
.date-bar { display: flex; flex-direction: column; gap: 10px; }
.db-controls { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.db-field {
  display: inline-flex; align-items: center; gap: 6px;
  height: 36px; padding: 0 12px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 13.5px; color: var(--text-2);
}
.db-field .ti { color: var(--primary); font-size: 16px; }
.db-field select {
  border: 0; background: none; outline: none; font-size: 13.5px;
  color: var(--text); font-family: inherit; cursor: pointer;
}
.db-toggle, .db-reset {
  display: inline-flex; align-items: center; gap: 5px;
  height: 36px; padding: 0 12px; border-radius: 999px;
  font-size: 13.5px; border: 1px solid var(--border);
  background: var(--card); color: var(--text-2);
  transition: background .15s ease, border-color .15s ease, color .15s ease;
}
.db-toggle.on { background: var(--primary-soft); border-color: var(--primary); color: var(--primary); }
.db-reset { color: var(--primary); border-color: var(--primary-soft); background: var(--primary-soft); }
.db-reset:hover { background: var(--primary); color: var(--on-primary); }
.db-count {
  margin-inline-start: auto; font-size: 13px; color: var(--text-3);
  font-weight: 500;
}
.db-range {
  display: flex; align-items: center; gap: 10px; flex-wrap: wrap;
  padding: 10px 14px; border-radius: 14px;
  background: var(--card); border: 1px solid var(--border);
}
.db-date-input {
  display: inline-flex; align-items: center; gap: 8px;
  font-size: 13.5px; color: var(--text-2);
}
.db-date-input input {
  height: 34px; padding: 0 10px; border-radius: 10px;
  border: 1px solid var(--border); background: var(--surface);
  color: var(--text); font-family: inherit; font-size: 13px;
}

.saved-btn {
  display: inline-flex; align-items: center; gap: 6px;
  height: 40px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 14px; font-weight: 500; color: var(--text-2);
}
.saved-btn.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.saved-btn .cnt { background: rgba(0, 0, 0, 0.12); padding: 0 7px; border-radius: 999px; font-size: 12px; }

.db-mobile-head { display: none; align-items: center; justify-content: space-between; gap: 10px; }

/* بطاقة المنشور المميّز */
.hero-post {
  display: flex; flex-direction: column; gap: 14px;
  padding: 26px 28px; border-radius: 20px; cursor: pointer;
  background: linear-gradient(135deg, var(--primary-soft), var(--card) 65%);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm); transition: transform .16s var(--ease), box-shadow .16s var(--ease);
}
.hero-post:hover { transform: translateY(-2px); box-shadow: var(--shadow-md); }
.hp-meta { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.hp-badge {
  display: inline-flex; align-items: center; gap: 4px;
  font-size: 12.5px; font-weight: 600; color: var(--primary);
  background: var(--card); padding: 3px 10px; border-radius: 999px; border: 1px solid var(--border);
}
.dot-sep { font-size: 13px; color: var(--text-3); display: inline-flex; align-items: center; gap: 4px; }
.hero-post h2 { font-size: 24px; line-height: 1.5; margin: 0; color: var(--text); }
.hp-excerpt { font-size: 16px; line-height: 1.9; color: var(--text-2); margin: 0; display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden; }
.hp-foot { display: flex; align-items: center; justify-content: space-between; padding-top: 6px; }

/* شبكة البطاقات التحريرية */
.editorial-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 16px;
}
.post-card {
  display: flex; flex-direction: column; gap: 12px; cursor: pointer;
  padding: 20px 22px; border-radius: 18px;
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  transition: transform .16s var(--ease), border-color .16s var(--ease), box-shadow .16s var(--ease);
}
.post-card:hover { transform: translateY(-2px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.pc-top { display: flex; align-items: center; gap: 8px; }
.topic-pill {
  font-size: 12px; font-weight: 600; color: var(--primary);
  background: var(--primary-soft); padding: 2px 10px; border-radius: 999px;
}
.pc-time { font-size: 12.5px; color: var(--text-3); display: inline-flex; align-items: center; gap: 3px; }
.ico-btn {
  margin-inline-start: auto; width: 38px; height: 38px; border-radius: 50%;
  display: grid; place-items: center; font-size: 18px; color: var(--text-3);
  transition: background .15s ease, color .15s ease;
}
.ico-btn:hover { background: var(--surface); color: var(--primary); }
.ico-btn.on { color: var(--primary); background: var(--primary-soft); }

.post-card h3 {
  font-size: 18px; font-weight: 700; line-height: 1.5; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.post-card:hover h3 { color: var(--primary); }
.pc-excerpt {
  font-size: 14.5px; line-height: 1.85; color: var(--text-2); margin: 0; flex: 1;
  display: -webkit-box; -webkit-line-clamp: 4; -webkit-box-orient: vertical; overflow: hidden;
}
.pc-foot {
  display: flex; align-items: center; justify-content: space-between;
  padding-top: 12px; border-top: 1px solid var(--border);
}
.pc-date { font-size: 12.5px; color: var(--text-3); display: inline-flex; align-items: center; gap: 4px; }
.pc-foot-acts { display: flex; align-items: center; gap: 10px; }
.read-more { display: inline-flex; align-items: center; gap: 5px; font-size: 14px; font-weight: 600; color: var(--primary); }
.read-more.sm { font-size: 13.5px; }
.share-mini {
  display: inline-flex; align-items: center; gap: 4px;
  font-size: 13px; color: var(--text-3); padding: 4px 8px; border-radius: 999px;
}
.share-mini:hover { background: var(--surface); color: var(--primary); }

@media (max-width: 820px) {
  .editorial-grid { grid-template-columns: 1fr; gap: 12px; }
  .hero-post { padding: 18px 18px; }
  .hero-post h2 { font-size: 20px; }
  .post-card { padding: 16px 18px; }
  .p-acts { width: 100%; }
  .p-search { flex: 1; min-width: 0; }
}
@media (max-width: 640px) {
  .db-mobile-head { display: flex; }
  .db-controls { display: none; padding-top: 8px; }
  .db-controls.m-open { display: flex; }
  .db-controls .db-count { display: none; }
}
</style>
