<script setup>
import { ref, computed, watch, onMounted, onBeforeUnmount } from 'vue'
import { useRoute } from 'vue-router'
import { api, shareUrl } from '@/api'
import { useFetch } from '@/composables/useFetch'
import { useSiteStore } from '@/stores/site'
import { useSavedStore } from '@/stores/saved'
import { usePageTitle } from '@/utils/usePageTitle'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { date, toArDigits } from '@/utils/format'
import TypeBadge from '@/components/TypeBadge.vue'
import StateView from '@/components/StateView.vue'

const props = defineProps({ kind: { type: String, required: true } })
const route = useRoute()
const site = useSiteStore()
const savedStore = useSavedStore()
const { data, loading, error, reload } = useFetch(
  () => (props.kind === 'lesson' ? api.lesson(route.params.id) : api.post(route.params.id)),
  [() => route.params.id]
)
const item = computed(() => data.value?.item)
usePageTitle(() => item.value?.title, () => item.value?.excerpt)

watch(item, (v) => {
  if (props.kind === 'lesson' && v?.id) savedStore.markLessonRead(v.id)
})

const fontSize = ref(19)
const warmPaper = ref(false)
const copied = ref(false)
const cardBusy = ref(false)
const scrollPct = ref(0)

function onScroll() {
  const doc = document.documentElement
  const total = doc.scrollHeight - doc.clientHeight
  scrollPct.value = total > 0 ? Math.min(100, Math.round((doc.scrollTop / total) * 100)) : 0
}
onMounted(() => window.addEventListener('scroll', onScroll, { passive: true }))
onBeforeUnmount(() => window.removeEventListener('scroll', onScroll))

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
  <div class="read-progress" :style="{ width: scrollPct + '%' }" aria-hidden="true"></div>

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
            <button type="button" class="r-btn" :class="{ on: warmPaper }" title="خلفية ورقية مريحة" @click="warmPaper = !warmPaper">
              <i class="ti ti-book-2"></i>
            </button>
          </div>
        </div>

        <article class="article-card" :class="{ warm: warmPaper }">
          <header class="ahead">
            <div class="ahead-tags">
              <TypeBadge :type="kind" />
              <RouterLink v-if="item.topic" :to="`/topics/${item.topic.slug}`" class="topic-tag">{{ item.topic.name }}</RouterLink>
            </div>
            <RouterLink v-if="item.series" :to="`/series/${item.series.id}`" class="eyebrow">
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
          <RouterLink v-if="data.prev" :to="`/lessons/${data.prev.id}`" class="pg">
            <span class="lbl">السابق</span>
            <span>{{ data.prev.title }}</span>
          </RouterLink>
          <span v-else></span>
          <RouterLink v-if="data.next" :to="`/lessons/${data.next.id}`" class="pg nx">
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
  position: fixed; top: 0; inset-inline-start: 0; height: 3px;
  background: var(--primary); z-index: 40; transition: width 0.1s linear;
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
.article-card.warm { background: #fbf6ea; color: #2b2113; border-color: #e9dec5; }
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
