<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { useFetch, usePaged } from '@/composables/useFetch'
import { useSiteStore } from '@/stores/site'
import SeriesCard from '@/components/SeriesCard.vue'
import FeedItem from '@/components/FeedItem.vue'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'

const store = useSiteStore()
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
  <div class="m-screen m-lessons">
    <!-- Native Segmented Control -->
    <div class="m-segmented" role="tablist" aria-label="نوع المحتوى">
      <button type="button" role="tab" :class="{ on: tab === 'series' }" @click="tab = 'series'">
        <i class="ti ti-stack-2"></i> السلاسل العلمية
      </button>
      <button type="button" role="tab" :class="{ on: tab === 'lessons' }" @click="tab = 'lessons'">
        <i class="ti ti-book"></i> الدروس المكتوبة
      </button>
    </div>

    <!-- Search Bar -->
    <div class="m-search-pill">
      <i class="ti ti-search" aria-hidden="true"></i>
      <input
        v-model="search"
        type="search"
        :placeholder="tab === 'series' ? 'ابحث في السلاسل العلمية...' : 'ابحث في الدروس المكتوبة...'"
        aria-label="ابحث"
      />
      <button v-if="search" type="button" class="m-search-clear" aria-label="مسح" @click="search = ''">
        <i class="ti ti-x"></i>
      </button>
    </div>

    <!-- Topic Chips -->
    <div class="m-chips" role="group" aria-label="تصفية حسب الموضوع">
      <button type="button" class="m-chip" :class="{ on: !topic }" @click="topic = ''">الكل</button>
      <button
        v-for="t in store.topics"
        :key="t.slug"
        type="button"
        class="m-chip"
        :class="{ on: topic === t.slug }"
        @click="topic = t.slug"
      >
        {{ t.name }}
      </button>
    </div>

    <!-- Tab 1: Series -->
    <StateView
      v-if="tab === 'series'"
      :loading="series.loading.value"
      :error="series.error.value"
      :empty="!filteredSeries.length"
      empty-text="لا توجد سلاسل مطابقة لبحثك."
      skeleton="grid"
      @retry="series.reload"
    >
      <div class="ml-list">
        <SeriesCard v-for="s in filteredSeries" :key="s.id" :series="s" />
      </div>
    </StateView>

    <!-- Tab 2: Written Lessons -->
    <template v-else>
      <StateView
        :loading="lessons.loading.value"
        :error="lessons.error.value"
        :empty="!lessons.items.value.length"
        empty-text="لا توجد دروس مكتوبة مطابقة."
        @retry="lessons.reload"
      >
        <div class="ml-list">
          <FeedItem v-for="l in lessons.items.value" :key="l.key" :item="l" :show-badge="false" />
        </div>
      </StateView>
      <LoadMore :show="lessons.hasMore()" :loading="lessons.loadingMore.value" @more="lessons.more" />
    </template>
  </div>
</template>

<style scoped>
.ml-list {
  display: flex;
  flex-direction: column;
  gap: 12px;
}
</style>
