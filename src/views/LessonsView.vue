<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { useFetch, usePaged } from '@/composables/useFetch'
import { toArDigits } from '@/utils/format'
import TopicChips from '@/components/TopicChips.vue'
import SeriesCard from '@/components/SeriesCard.vue'
import FeedItem from '@/components/FeedItem.vue'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'

const tab = ref('series') // 'series' | 'lessons'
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
  <div class="page lessons-page">
    <header class="l-top">
      <div>
        <h1>الدروس والسلاسل</h1>
        <p>دروس متسلسلة مرئية وصوتية ومكتوبة. ابدأ سلسلة وكمّلها بالترتيب.</p>
      </div>
      <div class="l-acts">
        <div class="l-seg" role="tablist" aria-label="نوع المحتوى">
          <button type="button" role="tab" :class="{ on: tab === 'series' }" @click="tab = 'series'">
            <i class="ti ti-stack-2"></i>
            <span>السلاسل العلمية</span>
            <span v-if="filteredSeries.length" class="seg-cnt">{{ toArDigits(filteredSeries.length) }}</span>
          </button>
          <button type="button" role="tab" :class="{ on: tab === 'lessons' }" @click="tab = 'lessons'">
            <i class="ti ti-book"></i>
            <span>الدروس المكتوبة</span>
            <span v-if="lessons.meta.value?.total" class="seg-cnt">{{ toArDigits(lessons.meta.value.total) }}</span>
          </button>
        </div>

        <div class="l-search">
          <i class="ti ti-search" aria-hidden="true"></i>
          <input v-model="search" type="search" placeholder="ابحث في السلاسل والدروس..." aria-label="ابحث في الدروس والسلاسل" />
          <button v-if="search" type="button" class="clr" aria-label="مسح" @click="search = ''">
            <i class="ti ti-x"></i>
          </button>
        </div>
      </div>
    </header>

    <TopicChips v-model="topic" />

    <section v-if="tab === 'series'" class="section" aria-labelledby="s-title">
      <h2 id="s-title" class="sr-only">السلاسل</h2>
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

    <section v-else class="section" aria-labelledby="l-title">
      <h2 id="l-title" class="sr-only">أحدث الدروس المكتوبة</h2>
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
.lessons-page { gap: 20px; }
.l-top { display: flex; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; gap: 16px; }
.l-top h1 { font-size: 26px; margin: 0 0 4px; }
.l-top p { color: var(--text-2); font-size: 14.5px; margin: 0; }
.l-acts { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }

.l-seg {
  display: inline-flex;
  padding: 4px;
  border-radius: 14px;
  background: var(--surface);
  border: 1px solid var(--border);
  gap: 4px;
}
.l-seg button {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 36px;
  padding: 0 14px;
  border-radius: 10px;
  font-size: 13.5px;
  font-weight: 600;
  color: var(--text-2);
  transition: background 0.16s ease, color 0.16s ease, box-shadow 0.16s ease;
}
.l-seg button.on {
  background: var(--card);
  color: var(--primary);
  box-shadow: var(--shadow-sm);
}
.seg-cnt {
  font-size: 11px;
  padding: 1px 6px;
  border-radius: 999px;
  background: var(--primary-soft);
  color: var(--primary);
}

.l-search {
  display: flex; align-items: center; gap: 8px;
  height: 44px; padding: 0 14px; border-radius: 14px;
  background: var(--card); border: 1px solid var(--border);
  box-shadow: var(--shadow-sm); min-width: 240px;
}
.l-search:focus-within { border-color: var(--primary); }
.l-search .ti { color: var(--text-3); font-size: 18px; }
.l-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14px; }
.clr { color: var(--text-3); display: grid; place-items: center; }
</style>
