<script setup>
import { ref, computed, watch, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { api } from '@/api'
import { useFetch } from '@/composables/useFetch'
import { useSiteStore } from '@/stores/site'
import { typeMeta } from '@/utils/types'
import { toArDigits } from '@/utils/format'
import FeedItem from '@/components/FeedItem.vue'
import SeriesCard from '@/components/SeriesCard.vue'
import StateView from '@/components/StateView.vue'

const RECENTS_KEY = 'basaer:search:recents'
function loadRecents() {
  try { return JSON.parse(localStorage.getItem(RECENTS_KEY)) || [] } catch { return [] }
}
function saveRecents(arr) {
  try { localStorage.setItem(RECENTS_KEY, JSON.stringify(arr)) } catch {}
}

const route = useRoute()
const router = useRouter()
const store = useSiteStore()

const inputEl = ref(null)
const draft = ref((route.query.q || '').toString())
const type = ref('')
const recentQueries = ref(loadRecents())

const q = computed(() => (route.query.q || '').toString().trim())
const tooShort = computed(() => q.value.length < 2)

watch(() => route.query.q, (v) => {
  draft.value = (v || '').toString()
})

function submit(term = draft.value) {
  const clean = String(term || '').trim()
  if (clean.length < 2) return
  recentQueries.value = [clean, ...recentQueries.value.filter((x) => x !== clean)].slice(0, 6)
  saveRecents(recentQueries.value)
  router.replace({ name: 'search', query: { q: clean } })
}

function clearRecents() {
  recentQueries.value = []
  saveRecents([])
}

function goBack() {
  if (window.history.length > 1) router.back()
  else router.push('/')
}

onMounted(() => {
  if (!q.value) inputEl.value?.focus()
})

const { data, loading, error, reload } = useFetch(
  () => (tooShort.value ? Promise.resolve({ data: [], series: [], books: [], meta: { total: 0 }, counts: {} }) : api.search(q.value)),
  [q]
)
const results = computed(() => data.value?.data || [])
const seriesList = computed(() => data.value?.series || [])
const booksList = computed(() => data.value?.books || [])
const counts = computed(() => data.value?.counts || {})

const filteredFeed = computed(() => {
  if (type.value === 'series' || type.value === 'book') return []
  return results.value.filter((x) => !type.value || x.type === type.value)
})
const showSeries = computed(() => (!type.value || type.value === 'series') && seriesList.value.length > 0)
const showBooks = computed(() => (!type.value || type.value === 'book') && booksList.value.length > 0)
const isEmpty = computed(() => !filteredFeed.value.length && !showSeries.value && !showBooks.value)
const audioQueue = computed(() => filteredFeed.value.filter((x) => x.type === 'audio'))
</script>

<template>
  <div class="m-search-view">
    <!-- Sticky Spotlight Search Bar -->
    <header class="msv-bar">
      <button type="button" class="msv-back" aria-label="رجوع" @click="goBack">
        <i class="ti ti-arrow-right"></i>
      </button>
      <form class="m-search-pill msv-form" @submit.prevent="submit()">
        <i class="ti ti-search" aria-hidden="true"></i>
        <input
          ref="inputEl"
          v-model="draft"
          type="search"
          placeholder="ابحث عن درس، صوتية، كتاب..."
          aria-label="ابحث في التطبيق"
          autocomplete="off"
        />
        <button
          v-if="draft"
          type="button"
          class="m-search-clear"
          aria-label="مسح"
          @click="draft = ''; router.replace({ name: 'search' })"
        >
          <i class="ti ti-x"></i>
        </button>
      </form>
    </header>

    <div class="m-screen">
      <!-- Empty / Discovery State -->
      <template v-if="tooShort">
        <section v-if="recentQueries.length" class="msv-sec">
          <div class="m-sec-head">
            <h2>عمليات بحث سابقة</h2>
            <button type="button" class="m-sec-link" @click="clearRecents">مسح</button>
          </div>
          <div class="msv-chips-wrap">
            <button
              v-for="item in recentQueries"
              :key="item"
              type="button"
              class="msv-recent-pill"
              @click="draft = item; submit(item)"
            >
              <i class="ti ti-history"></i>
              <span>{{ item }}</span>
            </button>
          </div>
        </section>

        <section v-if="store.topics.length" class="msv-sec">
          <div class="m-sec-head">
            <h2>تصفح المواضيع</h2>
          </div>
          <div class="msv-chips-wrap">
            <RouterLink
              v-for="t in store.topics"
              :key="t.slug"
              :to="`/topics/${t.slug}`"
              class="msv-topic"
            >
              <i class="ti" :class="t.icon || 'ti-tag'"></i>
              <span>{{ t.name }}</span>
            </RouterLink>
          </div>
        </section>
      </template>

      <!-- Results State -->
      <template v-else>
        <div v-if="results.length || seriesList.length || booksList.length" class="m-chips">
          <button type="button" class="m-chip" :class="{ on: !type }" @click="type = ''">
            الكل <span class="cnt">{{ toArDigits(data?.meta?.total || 0) }}</span>
          </button>
          <template v-for="(m, key) in typeMeta" :key="key">
            <button v-if="counts[key]" type="button" class="m-chip" :class="{ on: type === key }" @click="type = key">
              {{ m.label }} <span class="cnt">{{ toArDigits(counts[key]) }}</span>
            </button>
          </template>
          <button v-if="counts.series" type="button" class="m-chip" :class="{ on: type === 'series' }" @click="type = 'series'">
            السلاسل <span class="cnt">{{ toArDigits(counts.series) }}</span>
          </button>
          <button v-if="counts.book" type="button" class="m-chip" :class="{ on: type === 'book' }" @click="type = 'book'">
            الكتب <span class="cnt">{{ toArDigits(counts.book) }}</span>
          </button>
        </div>

        <StateView
          :loading="loading"
          :error="error"
          :empty="isEmpty"
          empty-text="لا توجد نتائج مطابقة. جرّب كلمة أخرى."
          @retry="reload"
        >
          <section v-if="showSeries" class="msv-sec">
            <div v-if="!type" class="m-sec-head"><h2>السلاسل العلمية</h2></div>
            <div class="msv-stack">
              <SeriesCard v-for="s in seriesList" :key="s.id" :series="s" />
            </div>
          </section>

          <section v-if="showBooks" class="msv-sec">
            <div v-if="!type" class="m-sec-head"><h2>المكتبة التراثية</h2></div>
            <div class="m-group-card">
              <RouterLink v-for="b in booksList" :key="b.id" :to="`/books/${b.id}`" class="msv-book">
                <span class="msv-b-cat">{{ b.category_name }}</span>
                <strong>{{ b.title }}</strong>
                <small>{{ b.author }}</small>
              </RouterLink>
            </div>
          </section>

          <section v-if="filteredFeed.length" class="msv-sec">
            <div v-if="!type && (showSeries || showBooks)" class="m-sec-head"><h2>المحتوى</h2></div>
            <div class="msv-stack">
              <FeedItem v-for="it in filteredFeed" :key="it.key" :item="it" :queue="audioQueue" />
            </div>
          </section>
        </StateView>
      </template>
    </div>
  </div>
</template>

<style scoped>
.msv-bar {
  position: sticky;
  top: 0;
  z-index: 30;
  display: flex;
  align-items: center;
  gap: 8px;
  padding: calc(10px + env(safe-area-inset-top)) 14px 10px;
  background: var(--m-glass);
  backdrop-filter: saturate(1.7) blur(18px);
  -webkit-backdrop-filter: saturate(1.7) blur(18px);
  border-bottom: 1px solid var(--m-border);
}
.msv-back {
  width: 40px;
  height: 40px;
  border-radius: 50%;
  flex-shrink: 0;
  background: var(--m-surface);
  color: var(--text);
  display: grid;
  place-items: center;
  font-size: 20px;
}
.msv-form { flex: 1; height: 42px; }

.msv-sec { display: flex; flex-direction: column; gap: 10px; }
.msv-stack { display: flex; flex-direction: column; gap: 10px; }
.msv-chips-wrap { display: flex; flex-wrap: wrap; gap: 8px; }

.msv-recent-pill,
.msv-topic {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  padding: 8px 13px;
  border-radius: 999px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  font-size: 13.5px;
  color: var(--text-2);
}
.msv-topic .ti { color: var(--primary); }

.msv-book {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 12px 14px;
  border-bottom: 1px solid var(--m-border);
}
.msv-book:last-child { border-bottom: 0; }
.msv-b-cat { font-size: 11px; font-weight: 700; color: var(--primary); }
.msv-book strong { font-size: 14.5px; color: var(--text); }
.msv-book small { font-size: 12px; color: var(--text-3); }
</style>
