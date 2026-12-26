<script setup>
import { ref, computed, watch, nextTick, onMounted, onBeforeUnmount } from 'vue'
import { useRouter } from 'vue-router'
import { api } from '@/api'
import { useSiteStore } from '@/stores/site'
import { usePlayerStore } from '@/stores/player'
import { RADIO_STATIONS } from '@/data/muslimTools'
import { typeMeta } from '@/utils/types'

const RECENTS_KEY = 'basaer:search:recents'
function loadRecents() {
  try { return JSON.parse(localStorage.getItem(RECENTS_KEY)) || [] } catch { return [] }
}
function saveRecents(arr) {
  try { localStorage.setItem(RECENTS_KEY, JSON.stringify(arr)) } catch {}
}

const props = defineProps({ open: { type: Boolean, default: false } })
const emit = defineEmits(['close'])

const router = useRouter()
const store = useSiteStore()
const player = usePlayerStore()

const inputEl = ref(null)
const q = ref('')
const loading = ref(false)
const results = ref(null)
const recentQueries = ref(loadRecents())

let timer = null
watch(q, (val) => {
  clearTimeout(timer)
  const clean = val.trim()
  if (clean.length < 2) {
    results.value = null
    loading.value = false
    return
  }
  loading.value = true
  timer = setTimeout(async () => {
    try {
      results.value = await api.search(clean)
    } catch {
      results.value = null
    } finally {
      loading.value = false
    }
  }, 240)
})

watch(() => props.open, async (isOpen) => {
  if (isOpen) {
    recentQueries.value = loadRecents()
    await nextTick()
    inputEl.value?.focus()
  } else {
    q.value = ''
    results.value = null
  }
})

function submitFull(term = q.value) {
  const clean = String(term || '').trim()
  if (clean.length < 2) return
  recentQueries.value = [clean, ...recentQueries.value.filter((x) => x !== clean)].slice(0, 6)
  saveRecents(recentQueries.value)
  emit('close')
  router.push({ name: 'search', query: { q: clean } })
}

function go(to) {
  emit('close')
  router.push(to)
}

function playRadio() {
  player.play(RADIO_STATIONS[0])
  emit('close')
}

function clearRecents() {
  recentQueries.value = []
  saveRecents([])
}

const feedPreview = computed(() => (results.value?.data || []).slice(0, 5))
const booksPreview = computed(() => (results.value?.books || []).slice(0, 3))
const seriesPreview = computed(() => (results.value?.series || []).slice(0, 3))
const hasResults = computed(() => feedPreview.value.length || booksPreview.value.length || seriesPreview.value.length)

function itemLink(it) {
  if (it.type === 'video') return `/videos/${it.id}`
  if (it.type === 'audio') return `/audio/${it.id}`
  if (it.type === 'lesson') return `/lessons/${it.id}`
  return `/posts/${it.id}`
}

function onKey(e) {
  if (e.key === 'Escape' && props.open) emit('close')
}
onMounted(() => window.addEventListener('keydown', onKey))
onBeforeUnmount(() => window.removeEventListener('keydown', onKey))
</script>

<template>
  <Teleport to="body">
    <Transition name="sp-fade">
      <div v-if="open" class="sp-backdrop" role="dialog" aria-modal="true" aria-label="البحث السريع" @click.self="$emit('close')">
        <div class="sp-modal">
          <form class="sp-input-row" @submit.prevent="submitFull()">
            <i class="ti ti-search" aria-hidden="true"></i>
            <input
              ref="inputEl"
              v-model="q"
              type="search"
              placeholder="ابحث عن درس، صوتية، مرئية، كتاب تراثي، أو خاطرة..."
              autocomplete="off"
            />
            <button v-if="q" type="button" class="sp-clear" aria-label="مسح" @click="q = ''">
              <i class="ti ti-x"></i>
            </button>
            <kbd class="sp-esc" @click="$emit('close')">ESC</kbd>
          </form>

          <div class="sp-body">
            <!-- Empty state: recents + quick shortcuts + topics -->
            <template v-if="q.trim().length < 2">
              <div v-if="recentQueries.length" class="sp-sec">
                <div class="sp-sec-head">
                  <span>عمليات بحث سابقة</span>
                  <button type="button" @click="clearRecents">مسح</button>
                </div>
                <div class="sp-pills">
                  <button v-for="item in recentQueries" :key="item" type="button" class="sp-pill" @click="submitFull(item)">
                    <i class="ti ti-history"></i> {{ item }}
                  </button>
                </div>
              </div>

              <div class="sp-sec">
                <div class="sp-sec-head"><span>وصول سريع</span></div>
                <div class="sp-quick">
                  <button type="button" class="sp-q" @click="go('/quran')"><i class="ti ti-book-2"></i> المصحف الشريف</button>
                  <button type="button" class="sp-q" @click="playRadio"><i class="ti ti-radio"></i> إذاعة القرآن مباشر</button>
                  <button type="button" class="sp-q" @click="go('/tools?tab=azkar')"><i class="ti ti-sun-high"></i> الأذكار</button>
                  <button type="button" class="sp-q" @click="go('/tools?tab=prayer')"><i class="ti ti-clock"></i> مواقيت الصلاة</button>
                  <button type="button" class="sp-q" @click="go('/books')"><i class="ti ti-books"></i> المكتبة التراثية</button>
                  <button type="button" class="sp-q" @click="go('/ask')"><i class="ti ti-message-question"></i> اسأل الشيخ</button>
                </div>
              </div>

              <div v-if="store.topics.length" class="sp-sec">
                <div class="sp-sec-head"><span>المواضيع</span></div>
                <div class="sp-pills">
                  <button v-for="t in store.topics" :key="t.slug" type="button" class="sp-pill" @click="go(`/topics/${t.slug}`)">
                    <i class="ti" :class="t.icon || 'ti-tag'"></i> {{ t.name }}
                  </button>
                </div>
              </div>
            </template>

            <!-- Live search results -->
            <template v-else>
              <div v-if="loading" class="sp-status">جاري البحث في بصائر...</div>
              <div v-else-if="!hasResults" class="sp-status">لا توجد نتائج مطابقة لـ «{{ q.trim() }}».</div>
              <template v-else>
                <div v-if="seriesPreview.length" class="sp-sec">
                  <div class="sp-sec-head"><span>السلاسل العلمية</span></div>
                  <button v-for="s in seriesPreview" :key="s.id" type="button" class="sp-res" @click="go(`/series/${s.id}`)">
                    <span class="sp-res-ico"><i class="ti ti-stack-2"></i></span>
                    <span class="sp-res-txt">
                      <strong>{{ s.title }}</strong>
                      <small v-if="s.topic">{{ s.topic.name }}</small>
                    </span>
                    <i class="ti ti-arrow-left sp-arr"></i>
                  </button>
                </div>

                <div v-if="booksPreview.length" class="sp-sec">
                  <div class="sp-sec-head"><span>المكتبة التراثية</span></div>
                  <button v-for="b in booksPreview" :key="b.id" type="button" class="sp-res" @click="go(`/books/${b.id}`)">
                    <span class="sp-res-ico"><i class="ti ti-book"></i></span>
                    <span class="sp-res-txt">
                      <strong>{{ b.title }}</strong>
                      <small>{{ b.author }}</small>
                    </span>
                    <i class="ti ti-arrow-left sp-arr"></i>
                  </button>
                </div>

                <div v-if="feedPreview.length" class="sp-sec">
                  <div class="sp-sec-head"><span>المحتوى</span></div>
                  <button v-for="it in feedPreview" :key="it.key" type="button" class="sp-res" @click="go(itemLink(it))">
                    <span class="sp-res-ico"><i class="ti" :class="typeMeta[it.type]?.icon || 'ti-file-text'"></i></span>
                    <span class="sp-res-txt">
                      <strong>{{ it.title }}</strong>
                      <small>{{ typeMeta[it.type]?.label }}<template v-if="it.topic"> · {{ it.topic.name }}</template></small>
                    </span>
                    <i class="ti ti-arrow-left sp-arr"></i>
                  </button>
                </div>

                <button type="button" class="sp-all" @click="submitFull()">
                  عرض كل النتائج عن «{{ q.trim() }}» <i class="ti ti-arrow-left"></i>
                </button>
              </template>
            </template>
          </div>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.sp-backdrop {
  position: fixed;
  inset: 0;
  z-index: 1100;
  background: rgba(11, 17, 15, 0.52);
  backdrop-filter: blur(8px);
  -webkit-backdrop-filter: blur(8px);
  display: flex;
  align-items: flex-start;
  justify-content: center;
  padding: 10vh 20px 20px;
}

.sp-modal {
  width: min(640px, 100%);
  max-height: 76vh;
  display: flex;
  flex-direction: column;
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 22px;
  box-shadow: var(--shadow-float);
  overflow: hidden;
}

.sp-input-row {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 14px 18px;
  border-bottom: 1px solid var(--border);
}
.sp-input-row .ti-search { font-size: 21px; color: var(--primary); }
.sp-input-row input {
  flex: 1;
  min-width: 0;
  border: 0;
  background: none;
  outline: none;
  font-size: 16px;
  color: var(--text);
}
.sp-clear {
  width: 28px; height: 28px; border-radius: 50%;
  background: var(--surface); color: var(--text-2);
  display: grid; place-items: center;
}
.sp-esc {
  font-family: inherit;
  font-size: 11px;
  font-weight: 700;
  padding: 3px 8px;
  border-radius: 7px;
  background: var(--surface);
  border: 1px solid var(--border);
  color: var(--text-3);
  cursor: pointer;
}

.sp-body {
  flex: 1;
  overflow-y: auto;
  padding: 16px 18px 18px;
  display: flex;
  flex-direction: column;
  gap: 16px;
}
.sp-sec { display: flex; flex-direction: column; gap: 8px; }
.sp-sec-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-size: 12px;
  font-weight: 700;
  color: var(--text-3);
}
.sp-sec-head button { font-size: 12px; color: var(--primary); font-weight: 600; }

.sp-pills { display: flex; flex-wrap: wrap; gap: 7px; }
.sp-pill {
  display: inline-flex; align-items: center; gap: 5px;
  padding: 6px 12px; border-radius: 999px;
  background: var(--surface); border: 1px solid var(--border);
  font-size: 13px; color: var(--text-2);
  transition: border-color 0.14s ease, color 0.14s ease;
}
.sp-pill:hover { border-color: var(--primary); color: var(--primary); }

.sp-quick { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px; }
.sp-q {
  display: flex; align-items: center; gap: 8px;
  padding: 10px 12px; border-radius: 12px;
  background: var(--surface); border: 1px solid var(--border);
  font-size: 13px; font-weight: 600; color: var(--text);
  transition: border-color 0.14s ease, background 0.14s ease;
}
.sp-q:hover { border-color: var(--primary); background: var(--primary-soft); color: var(--primary); }
.sp-q .ti { font-size: 18px; color: var(--primary); }

.sp-status { padding: 28px 10px; text-align: center; color: var(--text-3); font-size: 14px; }

.sp-res {
  display: flex; align-items: center; gap: 11px;
  padding: 9px 10px; border-radius: 12px;
  text-align: right;
  transition: background 0.14s ease;
}
.sp-res:hover { background: var(--surface); }
.sp-res-ico {
  width: 34px; height: 34px; border-radius: 10px; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-size: 17px;
}
.sp-res-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 1px; }
.sp-res-txt strong { font-size: 14px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.sp-res-txt small { font-size: 12px; color: var(--text-3); }
.sp-arr { font-size: 16px; color: var(--text-3); }

.sp-all {
  display: inline-flex; align-items: center; justify-content: center; gap: 6px;
  height: 40px; border-radius: 12px;
  background: var(--primary-soft); color: var(--primary);
  font-size: 13.5px; font-weight: 700;
}
.sp-all:hover { background: var(--primary); color: var(--on-primary); }

.sp-fade-enter-active, .sp-fade-leave-active { transition: opacity 0.16s ease; }
.sp-fade-enter-active .sp-modal, .sp-fade-leave-active .sp-modal { transition: transform 0.2s cubic-bezier(0.22, 1, 0.36, 1), opacity 0.16s ease; }
.sp-fade-enter-from, .sp-fade-leave-to { opacity: 0; }
.sp-fade-enter-from .sp-modal, .sp-fade-leave-to .sp-modal { transform: translateY(-10px) scale(0.98); opacity: 0; }
</style>
