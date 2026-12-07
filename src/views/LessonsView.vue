<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { useFetch, usePaged } from '@/composables/useFetch'
import TopicChips from '@/components/TopicChips.vue'
import SeriesCard from '@/components/SeriesCard.vue'
import FeedItem from '@/components/FeedItem.vue'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'

const topic = ref('')
const search = ref('')
const debouncedSearch = ref('')

let timer = null
watch(search, (val) => {
  clearTimeout(timer)
  timer = setTimeout(() => (debouncedSearch.value = val.trim()), 280)
})

const series = useFetch(() => api.seriesList())
const lessons = usePaged(
  (page) => api.lessons({ topic: topic.value, q: debouncedSearch.value, page }),
  [topic, debouncedSearch]
)

const filteredSeries = computed(() => {
  const all = series.data.value?.data || []
  const q = debouncedSearch.value.toLowerCase()
  return all.filter((s) => {
    if (topic.value && s.topic?.slug !== topic.value) return false
    if (q && !(s.title + ' ' + (s.description || '')).toLowerCase().includes(q)) return false
    return true
  })
})
</script>

<template>
  <div class="page">
    <header class="l-top">
      <div>
        <h1>الدروس والسلاسل</h1>
        <p>دروس متسلسلة مرئية وصوتية ومكتوبة. ابدأ سلسلة وكمّلها بالترتيب.</p>
      </div>
      <div class="l-search">
        <i class="ti ti-search" aria-hidden="true"></i>
        <input v-model="search" type="search" placeholder="ابحث في السلاسل والدروس..." aria-label="ابحث في الدروس والسلاسل" />
        <button v-if="search" type="button" class="clr" aria-label="مسح" @click="search = ''">
          <i class="ti ti-x"></i>
        </button>
      </div>
    </header>

    <TopicChips v-model="topic" />

    <section class="section" aria-labelledby="s-title">
      <div class="section-head"><h2 id="s-title">السلاسل</h2></div>
      <StateView
        :loading="series.loading.value"
        :error="series.error.value"
        :empty="!filteredSeries.length"
        empty-text="لا توجد سلاسل مطابقة لبحثك."
        skeleton="grid"
        @retry="series.reload"
      >
        <div class="grid-cards">
          <SeriesCard v-for="s in filteredSeries" :key="s.id" :series="s" />
        </div>
      </StateView>
    </section>

    <section class="section" aria-labelledby="l-title">
      <div class="section-head"><h2 id="l-title">أحدث الدروس المكتوبة</h2></div>
      <StateView
        :loading="lessons.loading.value"
        :error="lessons.error.value"
        :empty="!lessons.items.value.length"
        empty-text="لا توجد دروس مكتوبة مطابقة."
        @retry="lessons.reload"
      >
        <div class="list">
          <FeedItem v-for="l in lessons.items.value" :key="l.key" :item="l" :show-badge="false" />
        </div>
      </StateView>
      <LoadMore :show="lessons.hasMore()" :loading="lessons.loadingMore.value" @more="lessons.more" />
    </section>
  </div>
</template>

<style scoped>
.l-top { display: flex; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; gap: 14px; }
.l-top h1 { font-size: 26px; margin: 0 0 4px; }
.l-top p { color: var(--text-2); font-size: 14.5px; margin: 0; }
.l-search {
  display: flex; align-items: center; gap: 8px;
  height: 42px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border); min-width: 260px;
}
.l-search:focus-within { border-color: var(--primary); }
.l-search .ti { color: var(--text-3); font-size: 18px; }
.l-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14px; }
.clr { color: var(--text-3); display: grid; place-items: center; }
</style>
