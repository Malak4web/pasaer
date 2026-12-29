<script setup>
import { ref, computed, watch, onMounted, onBeforeUnmount } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { api } from '@/api'
import { extractId, slugPath } from '@/utils/slug'
import { useSiteStore } from '@/stores/site'
import { useSavedStore } from '@/stores/saved'
import { useStudyNotesStore } from '@/stores/studyNotes'
import { useThemeStore } from '@/stores/theme'
import { usePageTitle, useJsonLd, useBreadcrumbJsonLd } from '@/utils/usePageTitle'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { toArDigits } from '@/utils/format'
import StateView from '@/components/StateView.vue'

const RECENTS_KEY = 'basaer:library:recents'
const route = useRoute()
const router = useRouter()
const site = useSiteStore()
const savedStore = useSavedStore()
const studyNotes = useStudyNotesStore()
const themeStore = useThemeStore()
const cardBusy = ref(false)
const focusMode = ref(false)

function toggleFocusMode() {
  focusMode.value = !focusMode.value
  document.body.classList.toggle('focus-reading', focusMode.value)
}

const bookId = computed(() => extractId(route.params.id))
const book = ref(null)

watch(book, (b) => {
  if (!b?.id || !b?.title) return
  const expected = slugPath('books', b.id, b.title)
  if (decodeURIComponent(route.path) !== expected) {
    router.replace({ path: expected, query: route.query })
  }
})
const loadingBook = ref(true)
const bookError = ref(null)

const currentPage = ref(Math.max(1, Number(route.query.pg) || 1))
const pageInput = ref(String(currentPage.value))
const pageData = ref(null)
const loadingPage = ref(false)
const pageError = ref(null)
const pageCache = new Map()

const fontSize = ref(20)
const warmPaper = ref(!themeStore.isDark)
const copied = ref(false)

// الشريط الجانبي: الفهرس أو البحث داخل الكتاب
const sideTab = ref('toc') // 'toc' | 'search'
const drawerOpen = ref(false)
const tocFilter = ref('')
const searchQuery = ref('')
const searchLoading = ref(false)
const searchResults = ref([])
const searchTotal = ref(0)
const searchedOnce = ref(false)

usePageTitle(() => book.value?.title || 'المكتبة الأزهرية', () => book.value ? `${book.value.title} — ${book.value.author} (${book.value.category_name})` : '')
useJsonLd(() => book.value && ({
  '@type': 'Book',
  name: book.value.title,
  author: { '@type': 'Person', name: book.value.author },
  inLanguage: 'ar',
  numberOfPages: book.value.total_pages,
  genre: book.value.category_name,
  url: window.location.href,
  publisher: { '@type': 'Organization', name: site.site.name || 'بصائر' },
}))
useBreadcrumbJsonLd(() => book.value && [
  { name: 'المكتبة الأزهرية والتراثية', url: '/books' },
  { name: book.value.title },
])

function saveRecent(b, pg) {
  if (!b) return
  try {
    const arr = JSON.parse(localStorage.getItem(RECENTS_KEY)) || []
    const next = [{ id: b.id, title: b.title, author: b.author, pg }, ...arr.filter((x) => x.id !== b.id)].slice(0, 10)
    localStorage.setItem(RECENTS_KEY, JSON.stringify(next))
  } catch {}
}

async function fetchPage(pg, { prefetch = false } = {}) {
  const key = `${bookId.value}:${pg}`
  if (pageCache.has(key)) {
    if (!prefetch) pageData.value = pageCache.get(key)
    return
  }
  if (!prefetch) {
    loadingPage.value = true
    pageError.value = null
  }
  try {
    const res = await api.libraryPage(bookId.value, pg)
    pageCache.set(key, res)
    if (!prefetch && currentPage.value === pg) {
      pageData.value = res
    }
  } catch (e) {
    if (!prefetch) pageError.value = e?.message || 'تعذّر تحميل الصفحة.'
  } finally {
    if (!prefetch) loadingPage.value = false
  }
}

async function goToPage(pg) {
  const max = book.value?.total_pages || 99999
  const target = Math.min(Math.max(1, Number(pg) || 1), max)
  currentPage.value = target
  pageInput.value = String(target)
  drawerOpen.value = false
  router.replace({ query: { ...route.query, pg: String(target) } }).catch(() => {})
  saveRecent(book.value, target)
  await fetchPage(target)
  window.scrollTo({ top: 0, behavior: 'smooth' })
  // تحميل مسبق للصفحة التالية لتقليب فوري
  if (target < max) fetchPage(target + 1, { prefetch: true })
}

async function loadBook() {
  loadingBook.value = true
  bookError.value = null
  try {
    const res = await api.libraryBook(bookId.value)
    book.value = res.book
    const startPg = Math.max(1, Number(route.query.pg) || 1)
    await goToPage(startPg)
  } catch (e) {
    bookError.value = e?.message || 'تعذّر تحميل بيانات الكتاب.'
  } finally {
    loadingBook.value = false
  }
}

watch(bookId, () => {
  pageCache.clear()
  searchResults.value = []
  searchedOnce.value = false
  loadBook()
}, { immediate: true })

const filteredHeadings = computed(() => {
  const all = book.value?.headings || []
  const q = tocFilter.value.trim()
  if (!q) return all.slice(0, 300)
  return all.filter((h) => (h.title || '').includes(q)).slice(0, 200)
})

async function runSearch() {
  const q = searchQuery.value.trim()
  if (q.length < 2) return
  searchLoading.value = true
  searchedOnce.value = true
  try {
    const res = await api.librarySearchBook(bookId.value, q)
    searchResults.value = res.results || []
    searchTotal.value = res.count || 0
  } catch {
    searchResults.value = []
    searchTotal.value = 0
  } finally {
    searchLoading.value = false
  }
}

function stripHtml(html = '') {
  const div = document.createElement('div')
  div.innerHTML = html
  return (div.textContent || div.innerText || '').trim()
}

async function copyWithCitation() {
  if (!pageData.value?.text || !book.value) return
  const plain = stripHtml(pageData.value.text)
  const m = pageData.value.meta || {}
  const loc = [m.vol ? `ج ${m.vol}` : '', m.page ? `ص ${m.page}` : `ص ${currentPage.value}`].filter(Boolean).join('، ')
  const citation = `\n\n— [${book.value.title}، ${book.value.author} (${loc})]`
  try {
    await navigator.clipboard.writeText(plain + citation)
    copied.value = true
    setTimeout(() => (copied.value = false), 2000)
  } catch {}
}

async function savePageAsCard() {
  if (!pageData.value?.text || !book.value || cardBusy.value) return
  cardBusy.value = true
  try {
    const selected = window.getSelection?.()?.toString()?.trim()
    const plain = selected || stripHtml(pageData.value.text)
    const m = pageData.value.meta || {}
    const loc = [m.vol ? `ج ${m.vol}` : '', m.page ? `ص ${m.page}` : `ص ${currentPage.value}`].filter(Boolean).join('، ')
    await shareOrDownloadQuoteCard({
      eyebrow: book.value.category_name || 'المكتبة الأزهرية والتراثية',
      title: book.value.title,
      body: plain.slice(0, 380),
      attribution: `${book.value.author} (${loc}) · ${site.site.name}`,
      siteName: site.site.name || 'بصائر',
      theme: warmPaper.value ? 'parchment' : 'emerald',
    }, `basaer-book-${book.value.id}-p${currentPage.value}.png`)
  } catch {} finally {
    cardBusy.value = false
  }
}

const bookNotesCount = computed(() => (book.value ? studyNotes.countForBook(book.value.id) : 0))

watch(
  () => [book.value, currentPage.value, pageData.value],
  () => {
    if (!book.value) return
    studyNotes.setContext({
      bookId: book.value.id,
      bookTitle: book.value.title,
      author: book.value.author || '',
      page: currentPage.value,
      vol: pageData.value?.meta?.vol || '',
      bookPage: pageData.value?.meta?.page || currentPage.value,
    })
  },
  { immediate: true }
)

function quickPinToNotebook() {
  if (!book.value) return
  const selected = (window.getSelection?.()?.toString() || '').trim()
  studyNotes.open(`فوائد: ${book.value.title}`)
  studyNotes.addCitationToActive(
    {
      bookId: book.value.id,
      bookTitle: book.value.title,
      author: book.value.author || '',
      page: currentPage.value,
      vol: pageData.value?.meta?.vol || '',
      bookPage: pageData.value?.meta?.page || currentPage.value,
      quote: selected,
    },
    { appendQuote: Boolean(selected) }
  )
}

function onKey(e) {
  if (e.target && ['INPUT', 'TEXTAREA'].includes(e.target.tagName)) return
  if (e.key === 'ArrowLeft') goToPage(currentPage.value + 1)
  else if (e.key === 'ArrowRight') goToPage(currentPage.value - 1)
  else if (e.key === 'Escape' && focusMode.value) toggleFocusMode()
}
onMounted(() => window.addEventListener('keydown', onKey))
onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKey)
  document.body.classList.remove('focus-reading')
  studyNotes.clearContext()
})
</script>

<template>
  <div class="page reader-page" :class="{ 'notebook-open': studyNotes.isOpen }">
    <StateView :loading="loadingBook" :error="bookError" skeleton="page" @retry="loadBook">
      <template v-if="book">
        <!-- شريط القارئ العلوي -->
        <header class="r-top">
          <div class="r-title-wrap">
            <RouterLink to="/books" class="back-btn">
              <i class="ti ti-arrow-right"></i> المكتبة
            </RouterLink>
            <div class="r-titles">
              <h1>{{ book.title }}</h1>
              <p>
                {{ book.author }}
                <span v-if="book.author_death"> (ت {{ toArDigits(book.author_death) }} هـ)</span>
                · {{ book.category_name }}
              </p>
            </div>
          </div>

          <div class="r-tools">
            <button type="button" class="tool-btn mobile-only" @click="drawerOpen = !drawerOpen">
              <i class="ti ti-list-search"></i> الفهرس والبحث
            </button>
            <button type="button" class="tool-btn" title="تصغير الخط" @click="fontSize = Math.max(16, fontSize - 2)">أ-</button>
            <button type="button" class="tool-btn" title="تكبير الخط" @click="fontSize = Math.min(30, fontSize + 2)">أ+</button>
            <button type="button" class="tool-btn" :class="{ on: warmPaper }" title="خلفية ورقية" aria-label="تبديل الخلفية الورقية" @click="warmPaper = !warmPaper">
              <i class="ti ti-book-2"></i>
            </button>
            <button type="button" class="tool-btn" :class="{ on: focusMode }" title="وضع القراءة المركّز" aria-label="وضع القراءة المركّز" @click="toggleFocusMode">
              <i class="ti" :class="focusMode ? 'ti-minimize' : 'ti-maximize'"></i>
            </button>
            <button
              type="button"
              class="tool-btn"
              :class="{ on: studyNotes.isOpen || bookNotesCount > 0 }"
              title="فتح دفتر طالب العلم بجانب الكتاب"
              aria-label="دفتر طالب العلم"
              @click="studyNotes.toggle()"
            >
              <i class="ti ti-notebook"></i>
              <span>دفتر التدوين</span>
              <span v-if="bookNotesCount > 0" class="tb-cnt">{{ toArDigits(bookNotesCount) }}</span>
            </button>
            <button
              type="button"
              class="tool-btn"
              :class="{ on: savedStore.isBookSaved(book.id) }"
              :title="savedStore.isBookSaved(book.id) ? 'إزالة من المحفوظات' : 'حفظ الكتاب في مكتبتي'"
              @click="savedStore.toggleBook(book)"
            >
              <i class="ti" :class="savedStore.isBookSaved(book.id) ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
            </button>
            <button type="button" class="tool-btn" :disabled="cardBusy" title="مشاركة الصفحة (أو النص المحدد) كبطاقة صورة" @click="savePageAsCard">
              <i class="ti ti-photo-share"></i>
              <span>{{ cardBusy ? 'جاري...' : 'بطاقة' }}</span>
            </button>
            <button type="button" class="tool-btn" @click="copyWithCitation">
              <i class="ti" :class="copied ? 'ti-check' : 'ti-quote'"></i>
              <span>{{ copied ? 'تم النسخ بالتوثيق' : 'نسخ بالتوثيق' }}</span>
            </button>
          </div>
        </header>

        <div class="r-layout">
          <!-- اللوحة الجانبية: الفهرس + البحث داخل الكتاب -->
          <aside class="r-side" :class="{ open: drawerOpen }">
            <div class="side-tabs">
              <button type="button" :class="{ on: sideTab === 'toc' }" @click="sideTab = 'toc'">
                <i class="ti ti-list-tree"></i> الفهرس
              </button>
              <button type="button" :class="{ on: sideTab === 'search' }" @click="sideTab = 'search'">
                <i class="ti ti-search"></i> بحث في الكتاب
              </button>
              <button type="button" class="side-close mobile-only" @click="drawerOpen = false">
                <i class="ti ti-x"></i>
              </button>
            </div>

            <!-- تبويب الفهرس -->
            <div v-if="sideTab === 'toc'" class="side-pane">
              <input v-model="tocFilter" type="search" class="side-input" placeholder="تصفية عناوين الفهرس..." />
              <div class="toc-list">
                <button
                  v-for="(h, idx) in filteredHeadings"
                  :key="idx"
                  type="button"
                  class="toc-item"
                  :class="{ active: currentPage === h.page, sub: (h.level || 1) > 1 }"
                  @click="goToPage(h.page)"
                >
                  <span class="toc-t">{{ h.title }}</span>
                  <span class="toc-p">{{ toArDigits(h.page) }}</span>
                </button>
                <p v-if="!filteredHeadings.length" class="side-empty">لا توجد عناوين مطابقة.</p>
              </div>
            </div>

            <!-- تبويب البحث النصي داخل الكتاب -->
            <div v-else class="side-pane">
              <form class="search-form" @submit.prevent="runSearch">
                <input v-model="searchQuery" type="search" class="side-input" placeholder="ابحث عن كلمة أو عبارة..." />
                <button type="submit" class="search-go" :disabled="searchLoading">بحث</button>
              </form>
              <p v-if="searchedOnce && !searchLoading" class="search-stat">
                {{ toArDigits(searchTotal) }} نتيجة في الكتاب
              </p>
              <div class="res-list">
                <button
                  v-for="(r, idx) in searchResults"
                  :key="idx"
                  type="button"
                  class="res-item"
                  @click="goToPage(r.page_id)"
                >
                  <div class="res-meta">
                    <span v-if="r.vol">ج {{ toArDigits(r.vol) }} · </span>
                    <span>ص {{ toArDigits(r.page || r.page_id) }}</span>
                  </div>
                  <div class="res-snip" v-html="r.snip"></div>
                </button>
                <p v-if="searchedOnce && !searchLoading && !searchResults.length" class="side-empty">
                  لم يُعثر على نتائج مطابقة.
                </p>
              </div>
            </div>
          </aside>

          <!-- لوحة القراءة الرئيسية -->
          <div class="r-main">
            <article class="paper" :class="{ warm: warmPaper }">
              <div class="paper-bar">
                <span class="loc-badge">
                  <template v-if="pageData?.meta?.vol">الجزء {{ toArDigits(pageData.meta.vol) }} · </template>
                  صفحة {{ toArDigits(pageData?.meta?.page || currentPage) }}
                  <span class="of-total">من {{ toArDigits(book.total_pages) }}</span>
                </span>
                <div class="paper-bar-acts">
                  <button
                    type="button"
                    class="pin-note-btn"
                    title="اربط هذه الصفحة (أو النص المحدد) بدفتر التدوين"
                    @click="quickPinToNotebook"
                  >
                    <i class="ti ti-pin"></i>
                    <span>ربط بالدفتر</span>
                  </button>
                  <form class="jump-form" @submit.prevent="goToPage(pageInput)">
                    <label>انتقال:</label>
                    <input v-model="pageInput" type="number" min="1" :max="book.total_pages" />
                    <button type="submit">اذهب</button>
                  </form>
                </div>
              </div>

              <div v-if="loadingPage" class="page-loading">
                <div class="sk w-90"></div>
                <div class="sk w-100"></div>
                <div class="sk w-85"></div>
                <div class="sk w-95"></div>
              </div>

              <div v-else-if="pageError" class="page-err">
                <p>{{ pageError }}</p>
                <button type="button" class="retry-btn" @click="fetchPage(currentPage)">إعادة المحاولة</button>
              </div>

              <div
                v-else
                class="book-prose"
                :style="{ fontSize: fontSize + 'px' }"
                v-html="pageData?.text || '<p>لا يوجد نص في هذه الصفحة.</p>'"
              ></div>

              <!-- أزرار التقليب السفلية -->
              <footer class="paper-nav">
                <button type="button" class="nav-btn" :disabled="currentPage <= 1" @click="goToPage(currentPage - 1)">
                  <i class="ti ti-chevron-right"></i> الصفحة السابقة
                </button>
                <span class="pg-ind">{{ toArDigits(currentPage) }} / {{ toArDigits(book.total_pages) }}</span>
                <button type="button" class="nav-btn primary" :disabled="currentPage >= book.total_pages" @click="goToPage(currentPage + 1)">
                  الصفحة التالية <i class="ti ti-chevron-left"></i>
                </button>
              </footer>
            </article>
          </div>
        </div>
      </template>
    </StateView>
  </div>
</template>

<style scoped>
.reader-page { gap: 18px; transition: padding-inline-end 0.22s var(--ease); }
@media (min-width: 1180px) {
  .reader-page.notebook-open { max-width: none; padding-inline-end: 420px; }
}
.tb-cnt {
  font-size: 11px;
  font-weight: 700;
  padding: 1px 6px;
  border-radius: 999px;
  background: var(--primary);
  color: var(--on-primary);
}
.paper-bar-acts { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
.pin-note-btn {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  height: 32px;
  padding: 0 11px;
  border-radius: 999px;
  background: var(--primary-soft);
  color: var(--primary);
  font-size: 12.5px;
  font-weight: 700;
  transition: background 0.14s ease, color 0.14s ease;
}
.pin-note-btn:hover { background: var(--primary); color: var(--on-primary); }
.r-top {
  display: flex; align-items: center; justify-content: space-between;
  flex-wrap: wrap; gap: 12px;
  padding-bottom: 12px; border-bottom: 1px solid var(--border);
}
.r-title-wrap { display: flex; align-items: center; gap: 12px; min-width: 0; }
.back-btn {
  display: inline-flex; align-items: center; gap: 5px;
  height: 36px; padding: 0 12px; border-radius: 999px;
  background: var(--primary-soft); color: var(--primary); font-size: 13.5px; font-weight: 600;
  flex-shrink: 0;
}
.r-titles h1 { font-size: 20px; margin: 0 0 2px; line-height: 1.4; }
.r-titles p { margin: 0; font-size: 13px; color: var(--text-3); }

.r-tools { display: flex; align-items: center; gap: 6px; flex-wrap: wrap; }
.tool-btn {
  display: inline-flex; align-items: center; gap: 5px;
  height: 36px; padding: 0 11px; border-radius: 10px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 13.5px; font-weight: 600; color: var(--text-2);
}
.tool-btn:hover { border-color: var(--primary); color: var(--primary); }
.tool-btn.on { background: var(--primary-soft); border-color: var(--primary); color: var(--primary); }
.mobile-only { display: none; }

.r-layout {
  display: grid;
  grid-template-columns: 310px minmax(0, 1fr);
  gap: 18px;
  align-items: start;
}

.r-side {
  position: sticky; top: 84px;
  max-height: calc(100dvh - 110px);
  display: flex; flex-direction: column;
  background: var(--card); border: 1px solid var(--border);
  border-radius: 18px; overflow: hidden;
}
.side-tabs {
  display: flex; border-bottom: 1px solid var(--border);
  background: var(--surface);
}
.side-tabs button {
  flex: 1; height: 42px; display: inline-flex; align-items: center; justify-content: center; gap: 6px;
  font-size: 13.5px; font-weight: 600; color: var(--text-2);
}
.side-tabs button.on { background: var(--card); color: var(--primary); border-bottom: 2px solid var(--primary); }
.side-close { flex: 0 0 42px !important; }

.side-pane { display: flex; flex-direction: column; gap: 10px; padding: 12px; overflow: hidden; flex: 1; }
.side-input {
  width: 100%; height: 38px; padding: 0 12px; border-radius: 10px;
  border: 1px solid var(--border); background: var(--surface);
  font-size: 13.5px; color: var(--text); outline: none;
}
.side-input:focus { border-color: var(--primary); }

.toc-list, .res-list { overflow-y: auto; display: flex; flex-direction: column; gap: 4px; max-height: 62dvh; }
.toc-item {
  display: flex; align-items: baseline; justify-content: space-between; gap: 8px;
  text-align: start; padding: 8px 10px; border-radius: 10px;
  font-size: 13.5px; color: var(--text-2);
}
.toc-item.sub { padding-inline-start: 22px; font-size: 13px; }
.toc-item:hover { background: var(--surface); color: var(--primary); }
.toc-item.active { background: var(--primary-soft); color: var(--primary); font-weight: 600; }
.toc-p { font-size: 11.5px; color: var(--text-3); flex-shrink: 0; }

.search-form { display: flex; gap: 6px; }
.search-go {
  padding: 0 14px; border-radius: 10px;
  background: var(--primary); color: var(--on-primary); font-size: 13px; font-weight: 600;
}
.search-stat { margin: 0; font-size: 12px; color: var(--text-3); }
.res-item {
  text-align: start; padding: 10px; border-radius: 12px;
  border: 1px solid var(--border); background: var(--surface);
  display: flex; flex-direction: column; gap: 4px;
}
.res-item:hover { border-color: var(--primary); }
.res-meta { font-size: 11.5px; font-weight: 600; color: var(--primary); }
.res-snip { font-size: 13px; line-height: 1.7; color: var(--text-2); }
.res-snip :deep(em) { background: var(--mark-bg); color: var(--mark-text); font-style: normal; padding: 0 3px; border-radius: 4px; }
.side-empty { text-align: center; color: var(--text-3); font-size: 13px; padding: 16px 0; }

.paper {
  background: var(--card); color: var(--text);
  border: 1px solid var(--border); border-radius: 22px;
  padding: 24px 30px; box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 22px;
  min-height: 68dvh;
  transition: background .2s ease, color .2s ease;
}
.paper.warm {
  --card: #fbf6eb;
  --surface: #f2ead8;
  --border: #e4d8be;
  --text: #2b2316;
  --text-2: #524532;
  --text-3: #6c5d47;
  --primary: #26604f;
  --primary-soft: #e2efe9;
  --on-primary: #ffffff;
  background: var(--card);
  color: var(--text);
}
.note-box {
  background: var(--surface); border: 1px solid var(--border); border-radius: 14px;
  padding: 14px 16px; display: flex; flex-direction: column; gap: 10px;
}
.note-head { display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; gap: 6px; font-size: 13.5px; color: var(--text); }
.note-hint { font-size: 12px; color: var(--text-3); }
.note-box textarea {
  width: 100%; padding: 10px 12px; border-radius: 10px; border: 1px solid var(--border);
  background: var(--card); color: var(--text); font: inherit; font-size: 14px; line-height: 1.75; resize: vertical;
}
.note-acts { display: flex; justify-content: flex-end; }

.paper-bar {
  display: flex; align-items: center; justify-content: space-between;
  flex-wrap: wrap; gap: 10px;
  padding-bottom: 14px; border-bottom: 1px solid var(--border);
}
.loc-badge { font-size: 13.5px; font-weight: 600; color: var(--primary); }
.of-total { font-weight: 400; color: var(--text-3); margin-inline-start: 4px; }
.jump-form { display: flex; align-items: center; gap: 6px; font-size: 13px; color: var(--text-2); }
.jump-form input {
  width: 74px; height: 32px; padding: 0 8px; border-radius: 8px;
  border: 1px solid var(--border); background: var(--surface); color: var(--text);
}
.jump-form button {
  height: 32px; padding: 0 10px; border-radius: 8px;
  background: var(--primary-soft); color: var(--primary); font-weight: 600;
}

.book-prose {
  font-family: 'Amiri', 'Tajawal', serif;
  line-height: 2.15;
  white-space: pre-line;
  flex: 1;
}
.book-prose :deep([data-type="title"]) {
  display: block; font-weight: 700; color: var(--primary);
  margin: 14px 0 8px; font-size: 1.08em;
}
.book-prose :deep(.hamesh) {
  display: block; margin-top: 20px; padding-top: 12px;
  border-top: 1px dashed var(--border);
  font-size: 0.85em; opacity: 0.85;
}

.page-loading { display: flex; flex-direction: column; gap: 14px; padding: 12px 0; flex: 1; }
.sk { height: 18px; border-radius: 8px; background: var(--surface); }
.w-100 { width: 100%; } .w-95 { width: 95%; } .w-90 { width: 90%; } .w-85 { width: 85%; }
.page-err { text-align: center; padding: 30px 0; color: var(--text-2); flex: 1; }
.retry-btn { margin-top: 10px; padding: 7px 16px; border-radius: 999px; background: var(--primary); color: var(--on-primary); }

.paper-nav {
  display: flex; align-items: center; justify-content: space-between;
  padding-top: 16px; border-top: 1px solid var(--border);
}
.nav-btn {
  display: inline-flex; align-items: center; gap: 5px;
  height: 40px; padding: 0 16px; border-radius: 999px;
  border: 1px solid var(--border); background: var(--card);
  font-size: 14px; font-weight: 600; color: var(--text);
}
.nav-btn.primary { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.nav-btn:disabled { opacity: 0.4; cursor: not-allowed; }
.pg-ind { font-size: 13px; color: var(--text-3); }

@media (max-width: 960px) {
  .mobile-only { display: inline-flex; }
  .r-layout { grid-template-columns: 1fr; }
  .r-side {
    display: none; position: fixed; inset: 0; z-index: 1100;
    max-height: 100dvh; border-radius: 0;
    padding-top: env(safe-area-inset-top);
    padding-bottom: env(safe-area-inset-bottom);
  }
  .r-side.open { display: flex; }
  .paper { padding: 18px 16px; }
}
</style>
