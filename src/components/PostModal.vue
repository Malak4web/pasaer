<script setup>
import { ref, watch, onMounted, onBeforeUnmount } from 'vue'
import { api, shareUrl } from '@/api'
import { useSiteStore } from '@/stores/site'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { date as formatDate, toArDigits } from '@/utils/format'

const site = useSiteStore()
const cardBusy = ref(false)

const props = defineProps({
  post: { type: Object, default: null },
  hasPrev: { type: Boolean, default: false },
  hasNext: { type: Boolean, default: false },
  saved: { type: Boolean, default: false },
})

const emit = defineEmits(['close', 'prev', 'next', 'toggle-save'])

const detailCache = new Map()
const detail = ref(null)
const loading = ref(false)
const error = ref(null)
const fontSize = ref(18)
const warmPaper = ref(false)
const copied = ref(false)
const bodyEl = ref(null)

async function loadDetail(p) {
  if (!p) {
    detail.value = null
    return
  }
  error.value = null
  if (detailCache.has(p.id)) {
    detail.value = detailCache.get(p.id)
    if (bodyEl.value) bodyEl.value.scrollTop = 0
    return
  }
  detail.value = p
  loading.value = true
  try {
    const res = await api.post(p.id)
    if (res?.item) {
      detailCache.set(p.id, res.item)
      if (props.post?.id === p.id) detail.value = res.item
    }
  } catch (e) {
    error.value = e?.message || 'تعذّر تحميل نص المنشور.'
  } finally {
    loading.value = false
    if (bodyEl.value) bodyEl.value.scrollTop = 0
  }
}

watch(() => props.post, (p) => {
  document.body.style.overflow = p ? 'hidden' : ''
  loadDetail(p)
}, { immediate: true })

function onKey(e) {
  if (!props.post) return
  if (e.key === 'Escape') emit('close')
  else if (e.key === 'ArrowLeft' && props.hasNext) emit('next')
  else if (e.key === 'ArrowRight' && props.hasPrev) emit('prev')
}

onMounted(() => window.addEventListener('keydown', onKey))
onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKey)
  document.body.style.overflow = ''
})

async function copyText() {
  const item = detail.value || props.post
  if (!item) return
  const paragraphs = Array.isArray(item.body) ? item.body : [item.excerpt || '']
  const txt = `${item.title}\n\n${paragraphs.join('\n\n')}`
  try {
    await navigator.clipboard.writeText(txt)
    copied.value = true
    setTimeout(() => (copied.value = false), 1800)
  } catch {}
}

async function share() {
  const item = detail.value || props.post
  if (!item) return
  const url = shareUrl('posts', item.id)
  try {
    if (navigator.share) await navigator.share({ title: item.title, text: item.excerpt, url })
    else {
      await navigator.clipboard.writeText(url)
      copied.value = true
      setTimeout(() => (copied.value = false), 1800)
    }
  } catch {}
}

async function saveAsCard() {
  const item = detail.value || props.post
  if (!item || cardBusy.value) return
  cardBusy.value = true
  try {
    const bodyText = item.excerpt || (Array.isArray(item.body) ? item.body[0] : '') || item.title
    await shareOrDownloadQuoteCard({
      eyebrow: item.topic?.name || 'خاطرة ومنشور',
      title: item.title,
      body: bodyText,
      attribution: site.site.speaker ? `الشيخ ${site.site.speaker} · ${site.site.name}` : site.site.name,
      siteName: site.site.name || 'بصائر',
      theme: warmPaper.value ? 'parchment' : 'emerald',
    }, `basaer-post-${item.id}.png`)
  } catch {} finally {
    cardBusy.value = false
  }
}
</script>

<template>
  <Teleport to="body">
    <Transition name="pm-fade">
      <div
        v-if="post"
        class="pm-backdrop"
        role="dialog"
        aria-modal="true"
        :aria-label="post.title"
        @click.self="$emit('close')"
      >
        <div class="pm-card" :class="{ warm: warmPaper }">
          <!-- شريط التحكم العلوي -->
          <header class="pm-head">
            <div class="pm-tags">
              <span v-if="post.topic" class="pm-topic">{{ post.topic.name }}</span>
              <span class="pm-date"><i class="ti ti-calendar"></i> {{ formatDate(post.date) }}</span>
              <span class="pm-read"><i class="ti ti-clock"></i> {{ toArDigits(post.readMinutes || 1) }} د</span>
            </div>

            <div class="pm-tools">
              <button type="button" class="pm-btn" title="تصغير الخط" @click="fontSize = Math.max(15, fontSize - 2)">أ-</button>
              <button type="button" class="pm-btn" title="تكبير الخط" @click="fontSize = Math.min(26, fontSize + 2)">أ+</button>
              <button
                type="button"
                class="pm-btn"
                :class="{ on: warmPaper }"
                title="خلفية ورقية مريحة"
                @click="warmPaper = !warmPaper"
              >
                <i class="ti ti-book-2"></i>
              </button>
              <button
                type="button"
                class="pm-btn"
                :class="{ on: saved }"
                :title="saved ? 'إزالة من المحفوظات' : 'حفظ'"
                @click="$emit('toggle-save', post)"
              >
                <i class="ti" :class="saved ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
              </button>
              <button type="button" class="pm-btn pm-close" aria-label="إغلاق" @click="$emit('close')">
                <i class="ti ti-x"></i>
              </button>
            </div>
          </header>

          <!-- محتوى المنشور القابل للتمرير -->
          <div ref="bodyEl" class="pm-body">
            <h2 class="pm-title">{{ (detail || post).title }}</h2>

            <div v-if="loading && !detail?.body?.length" class="pm-loading">
              <div class="sk-line w-90"></div>
              <div class="sk-line w-100"></div>
              <div class="sk-line w-75"></div>
            </div>

            <div v-else-if="error && !detail?.body?.length" class="pm-err">
              <p>{{ error }}</p>
              <button type="button" class="pm-retry" @click="loadDetail(post)">إعادة المحاولة</button>
            </div>

            <div v-else class="pm-prose" :style="{ fontSize: fontSize + 'px' }">
              <p v-for="(para, idx) in (detail?.body?.length ? detail.body : [post.excerpt])" :key="idx">
                {{ para }}
              </p>
            </div>
          </div>

          <!-- شريط التنقل والمشاركة السفلي -->
          <footer class="pm-foot">
            <div class="pm-nav">
              <button type="button" class="pm-nav-btn" :disabled="!hasPrev" @click="$emit('prev')">
                <i class="ti ti-chevron-right"></i> السابق
              </button>
              <button type="button" class="pm-nav-btn" :disabled="!hasNext" @click="$emit('next')">
                التالي <i class="ti ti-chevron-left"></i>
              </button>
            </div>

            <div class="pm-actions">
              <button type="button" class="pm-act" :disabled="cardBusy" @click="saveAsCard">
                <i class="ti ti-photo-share"></i>
                <span>{{ cardBusy ? 'جاري...' : 'بطاقة صورة' }}</span>
              </button>
              <button type="button" class="pm-act" @click="copyText">
                <i class="ti" :class="copied ? 'ti-check' : 'ti-copy'"></i>
                <span>{{ copied ? 'تم النسخ' : 'نسخ النص' }}</span>
              </button>
              <button type="button" class="pm-act primary" @click="share">
                <i class="ti ti-share"></i>
                <span>مشاركة</span>
              </button>
            </div>
          </footer>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.pm-backdrop {
  position: fixed; inset: 0; z-index: 1200;
  background: rgba(12, 16, 20, 0.56);
  backdrop-filter: blur(6px);
  display: grid; place-items: center;
  padding: 20px;
}

.pm-card {
  width: min(760px, 100%);
  max-height: min(88dvh, 840px);
  display: flex; flex-direction: column;
  background: var(--card); color: var(--text);
  border: 1px solid var(--border);
  border-radius: 24px;
  box-shadow: 0 24px 70px rgba(0, 0, 0, 0.28);
  overflow: hidden;
  transition: background .2s ease, color .2s ease;
}
.pm-card.warm {
  --card: #fbf6eb;
  --surface: #f2ead8;
  --surface-2: #e7dcc4;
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

.pm-head {
  display: flex; align-items: center; justify-content: space-between;
  gap: 10px; flex-wrap: wrap;
  padding: 14px 20px;
  border-bottom: 1px solid var(--border);
  background: color-mix(in srgb, var(--surface) 55%, transparent);
}
.pm-tags { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
.pm-topic {
  font-size: 12.5px; font-weight: 600;
  color: var(--primary); background: var(--primary-soft);
  padding: 3px 11px; border-radius: 999px;
}
.pm-date, .pm-read {
  display: inline-flex; align-items: center; gap: 4px;
  font-size: 13px; color: var(--text-3);
}

.pm-tools { display: flex; align-items: center; gap: 6px; margin-inline-start: auto; }
.pm-btn {
  height: 34px; min-width: 34px; padding: 0 9px;
  border-radius: 10px; border: 1px solid var(--border);
  background: var(--card); color: var(--text-2);
  font-size: 13.5px; font-weight: 600;
  display: inline-flex; align-items: center; justify-content: center;
  transition: background .15s ease, color .15s ease, border-color .15s ease;
}
.pm-btn:hover { border-color: var(--primary); color: var(--primary); }
.pm-btn.on { background: var(--primary-soft); border-color: var(--primary); color: var(--primary); }
.pm-close { font-size: 17px; }
.pm-close:hover { background: var(--danger-bg); border-color: var(--danger-text); color: var(--danger-text); }

.pm-body {
  flex: 1; overflow-y: auto;
  padding: 26px 28px 30px;
}
.pm-title {
  font-size: 24px; line-height: 1.55; font-weight: 700;
  margin: 0 0 20px; color: inherit;
}
.pm-prose {
  line-height: 2; color: inherit;
}
.pm-prose p { margin: 0 0 16px; white-space: pre-line; }
.pm-prose p:last-child { margin-bottom: 0; }

.pm-loading { display: flex; flex-direction: column; gap: 12px; padding: 10px 0; }
.sk-line {
  height: 16px; border-radius: 8px;
  background: linear-gradient(90deg, var(--surface) 25%, var(--surface-2) 50%, var(--surface) 75%);
  background-size: 200% 100%; animation: pm-shimmer 1.3s infinite;
}
.w-100 { width: 100%; } .w-90 { width: 90%; } .w-75 { width: 75%; }
@keyframes pm-shimmer { 0% { background-position: 200% 0; } 100% { background-position: -200% 0; } }

.pm-err { text-align: center; padding: 24px 0; color: var(--text-2); }
.pm-retry {
  margin-top: 10px; padding: 7px 16px; border-radius: 999px;
  background: var(--primary); color: var(--on-primary); font-size: 13.5px;
}

.pm-foot {
  display: flex; align-items: center; justify-content: space-between;
  gap: 10px; flex-wrap: wrap;
  padding: 12px 20px;
  border-top: 1px solid var(--border);
  background: color-mix(in srgb, var(--surface) 55%, transparent);
}
.pm-nav { display: flex; align-items: center; gap: 8px; }
.pm-nav-btn {
  display: inline-flex; align-items: center; gap: 4px;
  height: 36px; padding: 0 14px; border-radius: 999px;
  border: 1px solid var(--border); background: var(--card);
  font-size: 13.5px; font-weight: 600; color: var(--text);
  transition: border-color .15s ease, color .15s ease;
}
.pm-nav-btn:hover:not(:disabled) { border-color: var(--primary); color: var(--primary); }
.pm-nav-btn:disabled { opacity: 0.4; cursor: not-allowed; }

.pm-actions { display: flex; align-items: center; gap: 8px; }
.pm-act {
  display: inline-flex; align-items: center; gap: 6px;
  height: 36px; padding: 0 14px; border-radius: 999px;
  border: 1px solid var(--border); background: var(--card);
  font-size: 13.5px; font-weight: 500; color: var(--text-2);
}
.pm-act:hover { border-color: var(--primary); color: var(--primary); }
.pm-act.primary {
  background: var(--primary); border-color: var(--primary); color: var(--on-primary);
}

/* أنيميشن ناعم */
.pm-fade-enter-active, .pm-fade-leave-active { transition: opacity .18s ease; }
.pm-fade-enter-active .pm-card, .pm-fade-leave-active .pm-card { transition: transform .2s cubic-bezier(.2, .8, .2, 1), opacity .18s ease; }
.pm-fade-enter-from, .pm-fade-leave-to { opacity: 0; }
.pm-fade-enter-from .pm-card, .pm-fade-leave-to .pm-card { transform: translateY(14px) scale(0.98); opacity: 0; }

@media (max-width: 640px) {
  .pm-backdrop { padding: 0; align-items: end; }
  .pm-card {
    width: 100%; max-height: 92dvh;
    border-radius: 22px 22px 0 0;
  }
  .pm-head { padding: 12px 16px; }
  .pm-body { padding: 20px 18px 24px; }
  .pm-title { font-size: 20px; }
  .pm-foot { padding: 10px 16px calc(10px + env(safe-area-inset-bottom)); }
}
</style>
