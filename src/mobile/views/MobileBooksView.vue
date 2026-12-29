<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { usePaged } from '@/composables/useFetch'
import { toArDigits } from '@/utils/format'
import { slugPath } from '@/utils/slug'
import StateView from '@/components/StateView.vue'
import LoadMore from '@/components/LoadMore.vue'

const RECENTS_KEY = 'basaer:library:recents'
function loadRecents() {
  try { return JSON.parse(localStorage.getItem(RECENTS_KEY)) || [] } catch { return [] }
}

const recents = ref(loadRecents())
const category = ref('')
const search = ref('')
const debouncedSearch = ref('')
const categories = ref([])

let timer = null
watch(search, (val) => {
  clearTimeout(timer)
  timer = setTimeout(() => (debouncedSearch.value = val.trim()), 280)
})

const list = usePaged(
  async (page) => {
    const res = await api.libraryBooks({
      category: category.value,
      q: debouncedSearch.value,
      page,
    })
    if (page === 1 && Array.isArray(res.categories)) {
      categories.value = res.categories
    }
    return res
  },
  [category, debouncedSearch]
)

const totalCount = computed(() => list.meta.value?.total ?? null)

const SPINE_COLORS = {
  tafsir: '#1b6b52',
  hadith: '#215a7a',
  shafii: '#6b4c2a',
  hanafi: '#5c4b7d',
  maliki: '#7a5421',
  hanbali: '#3f5e4d',
  usul: '#3a5370',
  aqeedah: '#7a3b44',
  tazkiyah: '#2f6d5d',
  seerah: '#6e5230',
  arabic: '#4c5a67',
}
</script>

<template>
  <div class="m-screen m-books">
    <!-- Search Bar -->
    <div class="m-search-pill">
      <i class="ti ti-search" aria-hidden="true"></i>
      <input v-model="search" type="search" placeholder="ابحث باسم الكتاب أو المؤلف..." aria-label="ابحث في المكتبة" />
      <button v-if="search" type="button" class="m-search-clear" aria-label="مسح" @click="search = ''">
        <i class="ti ti-x"></i>
      </button>
    </div>

    <!-- Continue Reading Shelf -->
    <section v-if="recents.length && !debouncedSearch && !category" class="mb-sec">
      <div class="m-sec-head">
        <h2>متابعة القراءة</h2>
      </div>
      <div class="m-hscroll">
        <RouterLink
          v-for="r in recents.slice(0, 6)"
          :key="r.id"
          :to="`${slugPath('books', r.id, r.title)}?pg=${r.pg || 1}`"
          class="mb-recent"
        >
          <span class="mbr-ico"><i class="ti ti-book"></i></span>
          <div class="mbr-txt">
            <strong>{{ r.title }}</strong>
            <span>صفحة {{ toArDigits(r.pg || 1) }}</span>
          </div>
        </RouterLink>
      </div>
    </section>

    <!-- Category Chips -->
    <div class="m-chips" role="group" aria-label="أقسام المكتبة">
      <button type="button" class="m-chip" :class="{ on: !category }" @click="category = ''">
        الكل
      </button>
      <button
        v-for="c in categories"
        :key="c.slug"
        type="button"
        class="m-chip"
        :class="{ on: category === c.slug }"
        @click="category = c.slug"
      >
        <span>{{ c.name }}</span>
        <span class="cnt">{{ toArDigits(c.count) }}</span>
      </button>
    </div>

    <div v-if="totalCount !== null" class="mb-count">
      <span>{{ toArDigits(totalCount) }} كتاباً متاحاً</span>
      <button v-if="category || debouncedSearch" type="button" class="mb-reset" @click="category = ''; search = ''; debouncedSearch = ''">
        مسح الفلاتر
      </button>
    </div>

    <!-- 2-Column Visual Book Cover Grid -->
    <StateView
      :loading="list.loading.value"
      :error="list.error.value"
      :empty="!list.items.value.length"
      empty-text="لا توجد كتب مطابقة لبحثك."
      skeleton="grid"
      @retry="list.reload"
    >
      <div class="mb-grid">
        <RouterLink
          v-for="b in list.items.value"
          :key="b.id"
          :to="slugPath('books', b.id, b.title)"
          class="mb-cover"
          :style="{ '--spine': SPINE_COLORS[b.category_slug] || '#26604f' }"
        >
          <span class="mbc-spine"></span>
          <div class="mbc-body">
            <span class="mbc-cat">{{ b.category_name }}</span>
            <h3>{{ b.title }}</h3>
            <p class="mbc-author">
              {{ b.author }}
              <span v-if="b.author_death">(ت {{ toArDigits(b.author_death) }} هـ)</span>
            </p>
            <span v-if="b.pages_count" class="mbc-pages">{{ toArDigits(b.pages_count) }} ص</span>
          </div>
        </RouterLink>
      </div>
    </StateView>

    <LoadMore :show="list.hasMore()" :loading="list.loadingMore.value" @more="list.more" />
  </div>
</template>

<style scoped>
.mb-sec { display: flex; flex-direction: column; gap: 10px; }
.mb-recent {
  flex: 0 0 210px;
  scroll-snap-align: start;
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 12px;
  border-radius: var(--m-radius-md);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-sm);
}
.mbr-ico {
  width: 38px;
  height: 38px;
  border-radius: 11px;
  flex-shrink: 0;
  background: var(--primary-soft);
  color: var(--primary);
  display: grid;
  place-items: center;
  font-size: 19px;
}
.mbr-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.mbr-txt strong { font-size: 13.5px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.mbr-txt span { font-size: 11.5px; color: var(--primary); font-weight: 600; }

.mb-count {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-size: 12.5px;
  color: var(--text-3);
  padding: 0 2px;
}
.mb-reset {
  font-size: 12.5px;
  font-weight: 600;
  color: var(--primary);
}

.mb-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 12px;
}
.mb-cover {
  display: flex;
  min-height: 184px;
  border-radius: 16px 6px 6px 16px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-card);
  overflow: hidden;
  transition: transform 0.14s var(--m-ease-spring);
}
.mb-cover:active { transform: scale(0.97); }
.mbc-spine {
  width: 12px;
  flex-shrink: 0;
  background: var(--spine);
}
.mbc-body {
  flex: 1;
  min-width: 0;
  padding: 13px 11px;
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.mbc-cat {
  font-size: 10.5px;
  font-weight: 700;
  color: var(--primary);
}
.mbc-body h3 {
  font-size: 14px;
  font-weight: 700;
  line-height: 1.45;
  color: var(--text);
  display: -webkit-box;
  -webkit-line-clamp: 3;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mbc-author {
  font-size: 11.5px;
  color: var(--text-3);
  line-height: 1.5;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mbc-pages {
  margin-top: auto;
  font-size: 11px;
  font-weight: 600;
  color: var(--text-2);
  background: var(--m-surface);
  padding: 2px 8px;
  border-radius: 999px;
  align-self: flex-start;
}
</style>
