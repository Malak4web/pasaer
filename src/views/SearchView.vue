<script setup>
import { computed, ref } from 'vue'
import { useRoute } from 'vue-router'
import { api } from '@/api'
import { useFetch } from '@/composables/useFetch'
import { typeMeta } from '@/utils/types'
import { slugPath } from '@/utils/slug'
import { toArDigits } from '@/utils/format'
import FeedItem from '@/components/FeedItem.vue'
import SeriesCard from '@/components/SeriesCard.vue'
import StateView from '@/components/StateView.vue'

const route = useRoute()
const type = ref('')
const q = computed(() => (route.query.q || '').toString().trim())
const tooShort = computed(() => q.value.length < 2)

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
  <div class="page">
    <header class="page-head">
      <h1 v-if="q">نتائج البحث عن «{{ q }}»</h1>
      <h1 v-else>البحث</h1>
      <p v-if="tooShort">اكتب حرفين على الأقل في خانة البحث بالأعلى.</p>
      <p v-else-if="!loading">{{ toArDigits(data?.meta?.total || 0) }} نتيجة شاملة في المحتوى والسلاسل والمكتبة التراثية</p>
    </header>

    <div v-if="!tooShort && (results.length || seriesList.length || booksList.length)" class="tabs" role="group" aria-label="نوع المحتوى">
      <button :class="{ on: !type }" :aria-pressed="!type" @click="type = ''">الكل</button>
      <template v-for="(m, key) in typeMeta" :key="key">
        <button v-if="counts[key]" :class="{ on: type === key }" :aria-pressed="type === key" @click="type = key">
          {{ m.label }} <span>{{ toArDigits(counts[key]) }}</span>
        </button>
      </template>
      <button v-if="counts.series" :class="{ on: type === 'series' }" :aria-pressed="type === 'series'" @click="type = 'series'">
        السلاسل <span>{{ toArDigits(counts.series) }}</span>
      </button>
      <button v-if="counts.book" :class="{ on: type === 'book' }" :aria-pressed="type === 'book'" @click="type = 'book'">
        المكتبة التراثية <span>{{ toArDigits(counts.book) }}</span>
      </button>
    </div>

    <StateView
      v-if="!tooShort"
      :loading="loading"
      :error="error"
      :empty="isEmpty"
      empty-text="لا توجد نتائج. جرّب كلمة أقصر أو تصفّح المواضيع من القائمة."
      @retry="reload"
    >
      <section v-if="showSeries" class="sub-sec">
        <h2 v-if="!type">السلاسل العلمية</h2>
        <div class="grid-cards">
          <SeriesCard v-for="s in seriesList" :key="s.id" :series="s" />
        </div>
      </section>

      <section v-if="showBooks" class="sub-sec">
        <h2 v-if="!type">المكتبة الأزهرية والتراثية</h2>
        <div class="books-grid">
          <RouterLink v-for="b in booksList" :key="b.id" :to="slugPath('books', b.id, b.title)" class="b-card">
            <span class="b-cat">{{ b.category_name }}</span>
            <h3>{{ b.title }}</h3>
            <p>{{ b.author }} <span v-if="b.author_death">(ت {{ toArDigits(b.author_death) }} هـ)</span></p>
          </RouterLink>
        </div>
      </section>

      <section v-if="filteredFeed.length" class="sub-sec">
        <h2 v-if="!type && (showSeries || showBooks)">المحتوى</h2>
        <div class="list">
          <FeedItem v-for="it in filteredFeed" :key="it.key" :item="it" :queue="audioQueue" />
        </div>
      </section>
    </StateView>
  </div>
</template>

<style scoped>
.tabs { display: flex; gap: 6px; border-bottom: 1px solid var(--border); margin-bottom: -12px; overflow-x: auto; scrollbar-width: none; }
.tabs::-webkit-scrollbar { display: none; }
.tabs button {
  padding: 8px 12px;
  font-size: 14px;
  color: var(--text-2);
  border-bottom: 2px solid transparent;
  margin-bottom: -1px;
  white-space: nowrap;
}
.tabs button.on { color: var(--primary); border-color: var(--primary); font-weight: 500; }
.tabs span { font-size: 12px; color: var(--text-3); }
.sub-sec { display: flex; flex-direction: column; gap: 12px; margin-bottom: 20px; }
.sub-sec h2 { font-size: 17px; color: var(--text-2); }
.books-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(230px, 1fr)); gap: 12px; }
.b-card {
  display: flex; flex-direction: column; gap: 6px;
  padding: 14px 16px; border-radius: 14px;
  background: var(--card); border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
  transition: border-color 0.15s ease, transform 0.15s ease;
}
.b-card:hover { border-color: var(--primary); transform: translateY(-2px); }
.b-cat { font-size: 11.5px; font-weight: 600; color: var(--primary); }
.b-card h3 { font-size: 15px; line-height: 1.5; margin: 0; }
.b-card p { font-size: 12.5px; color: var(--text-3); margin: 0; }
</style>
