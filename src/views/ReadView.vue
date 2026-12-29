<script setup>
import { ref, computed, watch, onMounted, onBeforeUnmount } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { api, shareUrl } from '@/api'
import { extractId, slugPath } from '@/utils/slug'
import { useFetch } from '@/composables/useFetch'
import { useSiteStore } from '@/stores/site'
import { useSavedStore } from '@/stores/saved'
import { usePageTitle, useJsonLd, useBreadcrumbJsonLd } from '@/utils/usePageTitle'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { date, toArDigits } from '@/utils/format'
import TypeBadge from '@/components/TypeBadge.vue'
import StateView from '@/components/StateView.vue'

const props = defineProps({ kind: { type: String, required: true } })
const route = useRoute()
const router = useRouter()
const site = useSiteStore()
const savedStore = useSavedStore()
const { data, loading, error, reload } = useFetch(
  () => (props.kind === 'lesson' ? api.lesson(route.params.id) : api.post(route.params.id)),
  [() => route.params.id]
)
const item = computed(() => data.value?.item)
usePageTitle(() => item.value?.title, () => item.value?.excerpt)
useJsonLd(() => {
  if (!item.value) return null
  const origin = window.location.origin
  const logo = `${origin}/og-cover.png`
  const words = (item.value.body || []).join(' ').trim().split(/\s+/).filter(Boolean).length
  return {
    '@type': 'Article',
    headline: item.value.title,
    description: item.value.excerpt || item.value.title,
    inLanguage: 'ar',
    image: logo,
    datePublished: item.value.date,
    articleSection: item.value.topic?.name || undefined,
    wordCount: words || undefined,
    author: {
      '@type': 'Person',
      name: site.site.speaker ? `الشيخ ${site.site.speaker}` : site.site.name,
      url: `${origin}/about`,
    },
    publisher: {
      '@type': 'Organization',
      name: site.site.name || 'بصائر',
      logo: { '@type': 'ImageObject', url: logo },
    },
    mainEntityOfPage: window.location.href,
  }
})
useBreadcrumbJsonLd(() => item.value && [
  { name: props.kind === 'lesson' ? 'الدروس والسلاسل' : 'المنشورات', url: props.kind === 'lesson' ? '/lessons' : '/posts' },
  { name: item.value.title },
])

watch(item, (v) => {
  if (props.kind === 'lesson' && v?.id) savedStore.markLessonRead(v.id)
  if (v?.id && v?.title) {
    const expected = slugPath(props.kind === 'lesson' ? 'lessons' : 'posts', v.id, v.title)
    if (decodeURIComponent(route.path) !== expected) router.replace(expected)
  }
})

const fontSize = ref(19)
const warmPaper = ref(false)
const focusMode = ref(false)
const copied = ref(false)
const cardBusy = ref(false)
const scrollPct = ref(0)
const noteOpen = ref(false)
const noteDraft = ref('')
const noteSaved = ref(false)

const noteKey = computed(() => `${props.kind}:${extractId(route.params.id)}`)
watch(noteKey, () => {
  noteDraft.value = savedStore.getNote(noteKey.value)?.text || ''
  noteSaved.value = false
}, { immediate: true })

function saveArticleNote() {
  if (!item.value) return
  savedStore.saveNote({
    key: noteKey.value,
    title: item.value.title,
    kind: props.kind,
    url: `/${props.kind === 'lesson' ? 'lessons' : 'posts'}/${item.value.id}`,
    text: noteDraft.value,
  })
  noteSaved.value = true
  setTimeout(() => (noteSaved.value = false), 1800)
}

function toggleFocusMode() {
  focusMode.value = !focusMode.value
  document.body.classList.toggle('focus-reading', focusMode.value)
}

function onScroll() {
  const doc = document.documentElement
  const total = doc.scrollHeight - doc.clientHeight
  scrollPct.value = total > 0 ? Math.min(100, Math.round((doc.scrollTop / total) * 100)) : 0
}
onMounted(() => window.addEventListener('scroll', onScroll, { passive: true }))
onBeforeUnmount(() => {
  window.removeEventListener('scroll', onScroll)
  document.body.classList.remove('focus-reading')
})

async function copyArticle() {
  if (!item.value) return
  const txt = `${item.value.title}\n\n${(item.value.body || []).join('\n\n')}`
  try {
    await navigator.clipboard.writeText(txt)
    copied.value = true
    setTimeout(() => (copied.value = false), 2000)
  } catch {}
}

async function share() {
  if (!item.value) return
  const url = shareUrl(props.kind === 'lesson' ? 'lessons' : 'posts', item.value.id)
  const payload = { title: item.value.title, url }
  try {
    if (navigator.share) await navigator.share(payload)
    else {
      await navigator.clipboard.writeText(url)
      copied.value = true
      setTimeout(() => (copied.value = false), 2000)
    }
  } catch {}
}

async function saveAsCard() {
  if (!item.value || cardBusy.value) return
  cardBusy.value = true
  try {
    const snippet = item.value.excerpt || (item.value.body || [])[0] || item.value.title
    await shareOrDownloadQuoteCard({
      eyebrow: item.value.topic?.name || (props.kind === 'lesson' ? 'درس علمي' : 'خاطرة ومنشور'),
      title: item.value.title,
      body: snippet,
      attribution: site.site.speaker ? `الشيخ ${site.site.speaker} · ${site.site.name}` : site.site.name,
      siteName: site.site.name || 'بصائر',
      theme: warmPaper.value ? 'parchment' : 'emerald',
    }, `basaer-${props.kind}-${item.value.id}.png`)
  } catch {} finally {
    cardBusy.value = false
  }
}
</script>

<template>
  <div class="read-progress" :style="{ transform: `scaleX(${scrollPct / 100})` }" aria-hidden="true"></div>

  <div class="page read">
    <StateView :loading="loading" :error="error" skeleton="page" @retry="reload">
      <template v-if="item">
        <div class="read-bar">
          <RouterLink :to="kind === 'lesson' ? '/lessons' : '/posts'" class="back-link">
            <i class="ti ti-arrow-right"></i> {{ kind === 'lesson' ? 'كل الدروس' : 'كل المنشورات' }}
          </RouterLink>
          <div class="r-ctls">
            <button type="button" class="r-btn" aria-label="تصغير الخط" @click="fontSize = Math.max(16, fontSize - 2)">أ-</button>
            <button type="button" class="r-btn" aria-label="تكبير الخط" @click="fontSize = Math.min(28, fontSize + 2)">أ+</button>
            <button type="button" class="r-btn" :class="{ on: warmPaper }" title="خلفية ورقية مريحة" aria-label="خلفية ورقية مريحة" @click="warmPaper = !warmPaper">
              <i class="ti ti-book-2"></i>
            </button>
            <button type="button" class="r-btn" :class="{ on: focusMode }" title="وضع القراءة المركّز" aria-label="وضع القراءة المركّز" @click="toggleFocusMode">
              <i class="ti" :class="focusMode ? 'ti-minimize' : 'ti-maximize'"></i>
            </button>
            <button type="button" class="r-btn" :class="{ on: noteOpen || !!savedStore.getNote(noteKey) }" title="دفتر الفوائد" aria-label="إضافة فائدة أو ملاحظة" @click="noteOpen = !noteOpen">
              <i class="ti ti-notebook"></i>
            </button>
          </div>
        </div>

        <article class="article-card" :class="{ warm: warmPaper }">
          <header class="ahead">
            <div class="ahead-tags">
              <TypeBadge :type="kind" />
              <RouterLink v-if="item.topic" :to="`/topics/${item.topic.slug}`" class="topic-tag">{{ item.topic.name }}</RouterLink>
            </div>
            <RouterLink v-if="item.series" :to="slugPath('series', item.series.id, item.series.title)" class="eyebrow">
              {{ item.series.title }}<template v-if="data.position"> · الدرس {{ toArDigits(data.position) }} من {{ toArDigits(data.total) }}</template>
            </RouterLink>
            <h1>{{ item.title }}</h1>
            <p class="meta">
              {{ date(item.date) }} · {{ toArDigits(item.readMinutes) }} دقائق قراءة
            </p>
          </header>

          <div class="prose" :style="{ fontSize: fontSize + 'px' }">
            <p v-for="(para, i) in item.body" :key="i">{{ para }}</p>
          </div>

          <section v-if="noteOpen" class="note-box" aria-label="فائدتك الشخصية">
            <strong><i class="ti ti-notebook"></i> فائدة / ملاحظة شخصية</strong>
            <textarea v-model="noteDraft" rows="3" placeholder="اكتب فائدة أو خلاصة من هذا النص لتحفظها في دفتر فوائدك..."></textarea>
            <div class="note-acts">
              <button type="button" class="btn btn-primary" @click="saveArticleNote">
                <i class="ti" :class="noteSaved ? 'ti-check' : 'ti-device-floppy'"></i>
                {{ noteSaved ? 'تم الحفظ' : 'حفظ الفائدة' }}
              </button>
            </div>
          </section>

          <footer class="tools">
            <button type="button" class="btn btn-primary" @click="share">
              <i class="ti ti-share" aria-hidden="true"></i> مشاركة
            </button>
            <button type="button" class="btn btn-soft" :disabled="cardBusy" @click="saveAsCard">
              <i class="ti ti-photo-share" aria-hidden="true"></i>
              {{ cardBusy ? 'جاري التجهيز...' : 'بطاقة صورة' }}
            </button>
            <button type="button" class="btn btn-soft" @click="copyArticle">
              <i class="ti" :class="copied ? 'ti-check' : 'ti-copy'" aria-hidden="true"></i>
              {{ copied ? 'تم النسخ' : 'نسخ النص' }}
            </button>
          </footer>
        </article>

        <nav v-if="data.prev || data.next" class="pager" aria-label="التنقل في السلسلة">
          <RouterLink v-if="data.prev" :to="slugPath('lessons', data.prev.id, data.prev.title)" class="pg">
            <span class="lbl">السابق</span>
            <span>{{ data.prev.title }}</span>
          </RouterLink>
          <span v-else></span>
          <RouterLink v-if="data.next" :to="slugPath('lessons', data.next.id, data.next.title)" class="pg nx">
            <span class="lbl">التالي</span>
            <span>{{ data.next.title }}</span>
          </RouterLink>
        </nav>
      </template>
    </StateView>
  </div>
</template>

<style scoped>
.read-progress {
  position: fixed; top: 0; inset-inline: 0; height: 3px;
  background: var(--primary); z-index: 40;
  transform-origin: right center;
  transition: transform 0.1s linear;
  will-change: transform;
}
.read { max-width: 800px; gap: 16px; }
.read-bar { display: flex; align-items: center; justify-content: space-between; gap: 10px; }
.back-link { display: inline-flex; align-items: center; gap: 6px; font-size: 14px; font-weight: 600; color: var(--text-2); }
.back-link:hover { color: var(--primary); }
.r-ctls { display: flex; gap: 6px; }
.r-btn {
  height: 34px; min-width: 34px; padding: 0 10px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  font-size: 13.5px; font-weight: 600; color: var(--text-2); display: grid; place-items: center;
}
.r-btn.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }

.article-card {
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  border-radius: 20px; padding: 30px 34px;
  display: flex; flex-direction: column; gap: 24px; transition: background .2s ease;
}
.article-card.warm {
  --card: #fbf6ea;
  --surface: #f2ead8;
  --border: #e9dec5;
  --text: #2b2113;
  --text-2: #524532;
  --text-3: #6c5d47;
  --primary: #26604f;
  --primary-soft: #e2efe9;
  --on-primary: #ffffff;
  background: var(--card); color: var(--text); border-color: var(--border);
}
.note-box {
  background: var(--surface); border: 1px solid var(--border); border-radius: 14px;
  padding: 14px 16px; display: flex; flex-direction: column; gap: 10px; font-size: 14px;
}
.note-box textarea {
  width: 100%; padding: 10px 12px; border-radius: 10px; border: 1px solid var(--border);
  background: var(--card); color: var(--text); font: inherit; font-size: 14px; line-height: 1.75; resize: vertical;
}
.note-acts { display: flex; justify-content: flex-end; }
.ahead { display: flex; flex-direction: column; gap: 10px; padding-bottom: 20px; border-bottom: 1px solid rgba(128, 128, 128, 0.2); }
.ahead-tags { display: flex; align-items: center; gap: 8px; }
.topic-tag { font-size: 12.5px; font-weight: 600; color: var(--primary); background: var(--primary-soft); padding: 2px 10px; border-radius: 999px; }
.eyebrow { font-size: 13px; color: var(--primary); font-weight: 500; }
h1 { font-size: 28px; line-height: 1.5; }
.meta { opacity: .65; font-size: 14px; }
.prose { display: flex; flex-direction: column; gap: 18px; line-height: 2.1; }
.tools { display: flex; gap: 8px; flex-wrap: wrap; padding-top: 16px; border-top: 1px solid rgba(128, 128, 128, 0.2); }

.pager { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }
.pg {
  display: flex; flex-direction: column; gap: 2px;
  background: var(--card); border: 1px solid var(--border); border-radius: var(--radius);
  padding: 12px 14px; font-size: 15px;
}
.pg:hover { border-color: var(--primary); }
.pg.nx { text-align: left; }
.lbl { font-size: 12px; color: var(--text-3); }

@media (max-width: 640px) {
  .article-card { padding: 20px 18px; border-radius: 16px; }
  h1 { font-size: 22px; }
}
</style>
