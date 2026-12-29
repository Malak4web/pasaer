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
  <div class="page books-page">
    <header class="b-top">
      <div>
        <h1>المكتبة الأزهرية والتراثية</h1>
        <p>أمهات كتب التراث السني وعلماء الأزهر الشريف — قراءة نصية مريحة وبحث فوري داخل الكتاب.</p>
      </div>
      <div class="b-search">
        <i class="ti ti-search" aria-hidden="true"></i>
        <input v-model="search" type="search" placeholder="ابحث باسم الكتاب أو المؤلف..." aria-label="ابحث في المكتبة" />
        <button v-if="search" type="button" class="clr" aria-label="مسح" @click="search = ''">
          <i class="ti ti-x"></i>
        </button>
      </div>
    </header>

    <!-- آخر ما قرأت -->
    <section v-if="recents.length && !debouncedSearch && !category" class="recents">
      <div class="sec-head">
        <h2><i class="ti ti-bookmark"></i> متابعة القراءة</h2>
      </div>
      <div class="recents-row">
        <RouterLink
          v-for="r in recents.slice(0, 4)"
          :key="r.id"
          :to="`${slugPath('books', r.id, r.title)}?pg=${r.pg || 1}`"
          class="recent-pill"
        >
          <i class="ti ti-book"></i>
          <div class="rp-txt">
            <strong>{{ r.title }}</strong>
            <span>صفحة {{ toArDigits(r.pg || 1) }}</span>
          </div>
          <i class="ti ti-arrow-left"></i>
        </RouterLink>
      </div>
    </section>

    <!-- شريط التصنيفات (واضح بالكامل بدون قصّ) -->
    <section class="cats-panel" aria-label="أقسام المكتبة">
      <div class="chips" role="group" aria-label="تصفية حسب القسم">
        <button class="chip" :class="{ on: !category }" @click="category = ''">
          <i class="ti ti-apps" aria-hidden="true"></i>
          <span>الكل</span>
        </button>
        <button
          v-for="c in categories"
          :key="c.slug"
          class="chip"
          :class="{ on: category === c.slug }"
          @click="category = c.slug"
        >
          <i v-if="c.icon" class="ti" :class="c.icon" aria-hidden="true"></i>
          <span>{{ c.name }}</span>
          <span class="chip-cnt">{{ toArDigits(c.count) }}</span>
        </button>
      </div>
    </section>

    <div v-if="totalCount !== null" class="b-meta-bar">
      <span>{{ toArDigits(totalCount) }} كتاباً متاحاً للقراءة والبحث</span>
      <button v-if="category || debouncedSearch" type="button" class="b-reset" @click="category = ''; search = ''; debouncedSearch = ''">
        مسح الفلاتر
      </button>
    </div>

    <StateView
      :loading="list.loading.value"
      :error="list.error.value"
      :empty="!list.items.value.length"
      empty-text="لا توجد كتب مطابقة لبحثك."
      @retry="list.reload"
    >
      <div class="books-grid">
        <RouterLink
          v-for="b in list.items.value"
          :key="b.id"
          :to="slugPath('books', b.id, b.title)"
          class="book-card"
          :style="{ '--spine': SPINE_COLORS[b.category_slug] || 'var(--primary)' }"
        >
          <div class="bk-spine" aria-hidden="true"></div>
          <div class="bk-body">
            <div class="bk-head">
              <span class="bk-cat">{{ b.category_name }}</span>
              <span class="bk-pages"><i class="ti ti-file-text"></i> {{ toArDigits(b.page_count) }} ص</span>
            </div>
            <h3>{{ b.title }}</h3>
            <p class="bk-author">
              <i class="ti ti-feather"></i>
              <span>{{ b.author }}</span>
              <span v-if="b.author_death" class="bk-death">(ت {{ toArDigits(b.author_death) }} هـ)</span>
            </p>
            <div class="bk-foot">
              <span class="bk-open">فتح القارئ والبحث <i class="ti ti-arrow-left"></i></span>
            </div>
          </div>
        </RouterLink>
      </div>
    </StateView>

    <LoadMore :show="list.hasMore()" :loading="list.loadingMore.value" @more="list.more" />
  </div>
</template>

<style scoped>
.books-page { gap: 20px; }
.b-top { display: flex; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; gap: 14px; }
.b-top h1 { font-size: 26px; margin: 0 0 4px; }
.b-top p { color: var(--text-2); font-size: 14.5px; margin: 0; }

.b-search {
  display: flex; align-items: center; gap: 8px;
  height: 42px; padding: 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border); min-width: 260px;
}
.b-search:focus-within { border-color: var(--primary); }
.b-search .ti { color: var(--text-3); font-size: 18px; }
.b-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14px; }
.clr { color: var(--text-3); display: grid; place-items: center; }

.recents { display: flex; flex-direction: column; gap: 10px; }
.sec-head h2 { font-size: 16px; margin: 0; display: inline-flex; align-items: center; gap: 6px; color: var(--text-2); }
.recents-row { display: grid; grid-template-columns: repeat(auto-fill, minmax(230px, 1fr)); gap: 10px; }
.recent-pill {
  display: flex; align-items: center; gap: 10px;
  padding: 12px 14px; border-radius: 14px;
  background: var(--primary-soft); border: 1px solid var(--border);
  color: var(--primary); transition: transform .15s ease;
}
.recent-pill:hover { transform: translateY(-1px); }
.rp-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.rp-txt strong { font-size: 13.5px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; color: var(--text); }
.rp-txt span { font-size: 12px; color: var(--text-3); }

.cats-panel {
  padding: 14px 16px;
  border-radius: 18px;
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
}
.chips {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}
.chip {
  display: inline-flex; align-items: center; gap: 6px;
  height: 36px; padding: 0 13px; border-radius: 999px;
  font-size: 13.5px; font-weight: 500;
  background: var(--surface); color: var(--text-2);
  border: 1px solid var(--border);
  transition: background .15s ease, color .15s ease, border-color .15s ease, transform .12s ease;
}
.chip:hover { border-color: var(--primary); color: var(--primary); background: var(--primary-soft); }
.chip:active { transform: scale(0.97); }
.chip .ti { font-size: 15px; opacity: 0.85; }
.chip.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.chip-cnt {
  font-size: 11.5px; font-weight: 600;
  padding: 1px 7px; border-radius: 999px;
  background: rgba(0, 0, 0, 0.06);
}
.chip.on .chip-cnt { background: rgba(255, 255, 255, 0.2); }

.b-meta-bar { display: flex; align-items: center; justify-content: space-between; font-size: 13px; color: var(--text-3); }
.b-reset { color: var(--primary); font-weight: 600; font-size: 13px; }

.books-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(290px, 1fr));
  gap: 16px;
}
.book-card {
  display: flex; border-radius: 18px 6px 6px 18px; overflow: hidden;
  background: var(--card); border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
  transition: transform .16s var(--ease), border-color .16s var(--ease), box-shadow .16s var(--ease);
}
.book-card:hover { transform: translateY(-3px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.bk-spine { width: 11px; flex-shrink: 0; background: var(--spine); }
.bk-body { flex: 1; padding: 18px 18px 16px; display: flex; flex-direction: column; gap: 10px; min-width: 0; }
.bk-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.bk-cat {
  font-size: 11.5px; font-weight: 600; color: var(--primary);
  background: var(--primary-soft); padding: 2px 9px; border-radius: 999px;
}
.bk-pages { font-size: 12px; color: var(--text-3); display: inline-flex; align-items: center; gap: 3px; }
.book-card h3 {
  font-size: 17px; line-height: 1.5; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.book-card:hover h3 { color: var(--primary); }
.bk-author {
  margin: 0; font-size: 13.5px; color: var(--text-2);
  display: flex; align-items: center; gap: 5px; flex-wrap: wrap;
}
.bk-death { font-size: 12px; color: var(--text-3); }
.bk-foot { margin-top: auto; padding-top: 10px; border-top: 1px solid var(--border); }
.bk-open { display: inline-flex; align-items: center; gap: 5px; font-size: 13.5px; font-weight: 600; color: var(--primary); }

@media (max-width: 640px) {
  .b-search { width: 100%; min-width: 0; }
  .cats-panel { padding: 10px 12px; border-radius: 14px; }
  .chips { flex-wrap: nowrap; overflow-x: auto; scrollbar-width: none; }
  .chips::-webkit-scrollbar { display: none; }
  .chip { height: 40px; padding: 0 13px; font-size: 13.5px; }
  .books-grid { grid-template-columns: 1fr; gap: 12px; }
}
</style>
