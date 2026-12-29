<script setup>
import { ref, computed } from 'vue'
import { api } from '@/api'
import { useFetch } from '@/composables/useFetch'
import { usePlayerStore } from '@/stores/player'
import { useSiteStore } from '@/stores/site'
import { useQuranStore } from '@/stores/quran'
import { useSavedStore } from '@/stores/saved'
import { RADIO_STATIONS } from '@/data/muslimTools'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { useJsonLd } from '@/utils/usePageTitle'
import { slugPath } from '@/utils/slug'
import { date as formatDate, clock, toArDigits } from '@/utils/format'
import ContinueCard from '@/components/ContinueCard.vue'
import VideoThumb from '@/components/VideoThumb.vue'
import SeriesCard from '@/components/SeriesCard.vue'
import StateView from '@/components/StateView.vue'
import PostModal from '@/components/PostModal.vue'

const player = usePlayerStore()
const store = useSiteStore()
const quran = useQuranStore()
const savedStore = useSavedStore()

useJsonLd(() => {
  const origin = window.location.origin
  const siteName = store.site.name || 'بصائر'
  const speaker = store.site.speaker || 'محمود الأزهري'
  const logo = `${origin}/og-cover.png`
  const sameAs = store.site.youtubeChannelUrl ? [store.site.youtubeChannelUrl] : undefined
  return {
    '@graph': [
      {
        '@type': 'WebSite',
        name: siteName,
        description: store.site.tagline || `المنصة العلمية والدعوية للشيخ ${speaker}`,
        inLanguage: 'ar',
        url: origin,
        potentialAction: {
          '@type': 'SearchAction',
          target: `${origin}/search?q={search_term_string}`,
          'query-input': 'required name=search_term_string',
        },
      },
      {
        '@type': 'Organization',
        name: siteName,
        url: origin,
        logo: { '@type': 'ImageObject', url: logo },
        sameAs,
      },
      {
        '@type': 'Person',
        name: `الشيخ ${speaker}`,
        jobTitle: 'عالم وداعية أزهري',
        url: `${origin}/about`,
        sameAs,
      },
    ],
  }
}, 'basaer-ld-site')

const isMorning = computed(() => {
  const h = new Date().getHours()
  return h >= 4 && h < 15
})
const greeting = computed(() => (isMorning.value ? 'صباح النور والبركة' : 'مساء السكينة والطمأنينة'))
const dailyGreeting = computed(() => (isMorning.value ? 'أذكار الصباح' : 'أذكار المساء'))
const cardBusy = ref(false)

function toggleRadio() {
  if (player.isLive && player.playing) player.pause()
  else player.play(RADIO_STATIONS[0])
}

const home = useFetch(() => api.home())

const counts = computed(() => home.data.value?.counts || {})
const latestPosts = computed(() => home.data.value?.latestPosts || [])
const dailyQuote = computed(() => home.data.value?.dailyQuote || latestPosts.value[0] || null)
const latestAudios = computed(() => home.data.value?.latestAudios || [])
const latestVideos = computed(() => home.data.value?.latestVideos || [])
const featuredBooks = computed(() => home.data.value?.featuredBooks || [])
const series = computed(() => home.data.value?.series || [])
const resume = computed(() => player.continueListening[0])

const SPINE_COLORS = ['#1b6b52', '#215a7a', '#6b4c2a', '#5c4b7d', '#7a3b44', '#2f6d5d']

function playAudioItem(audio) {
  if (!audio) return
  if (player.track?.id === audio.id && !player.isLive) {
    player.toggle()
    return
  }
  player.play(audio, latestAudios.value)
}

async function playLatestAudio() {
  const a = home.data.value?.latestAudio
  if (!a) return
  const res = await api.audio(a.id).catch(() => null)
  player.play(res?.item || a, res?.queue || latestAudios.value)
}

const isSaved = (id) => savedStore.isPostSaved(id)
const toggleSave = (post) => savedStore.togglePost(post)

const activePostId = ref(null)
const modalPool = computed(() => {
  const list = [...latestPosts.value]
  if (dailyQuote.value && !list.some((p) => p.id === dailyQuote.value.id)) list.unshift(dailyQuote.value)
  return list
})
const activePostIndex = computed(() => modalPool.value.findIndex((p) => p.id === activePostId.value))
const activePost = computed(() => (activePostIndex.value >= 0 ? modalPool.value[activePostIndex.value] : null))

async function shareDailyQuoteCard() {
  if (!dailyQuote.value || cardBusy.value) return
  cardBusy.value = true
  try {
    await shareOrDownloadQuoteCard({
      eyebrow: 'فائدة اليوم',
      title: dailyQuote.value.title,
      body: dailyQuote.value.excerpt || dailyQuote.value.title,
      attribution: store.site.speaker ? `الشيخ ${store.site.speaker} · ${store.site.name}` : store.site.name,
      siteName: store.site.name || 'بصائر',
      theme: 'emerald',
    }, `basaer-daily-${dailyQuote.value.id}.png`)
  } catch {} finally {
    cardBusy.value = false
  }
}
</script>

<template>
  <div class="page home-bento">
    <ContinueCard v-if="resume" :entry="resume" />

    <!-- ١. شبكة Bento الرئيسية: البطاقة الزمردية + بوابة يومك في بصائر -->
    <section class="bento-hero" aria-labelledby="welcome-title">
      <!-- البطاقة الزمردية الرئيسية (الترحيب + فائدة اليوم) -->
      <div class="bento-main">
        <div class="bm-top">
          <h1 id="welcome-title" class="bm-pill bm-h1">
            <i class="ti ti-sparkles" aria-hidden="true"></i>
            {{ store.site.name || 'بصائر' }} · الشيخ {{ store.site.speaker || 'محمود الأزهري' }}
          </h1>
          <span v-if="dailyQuote?.topic" class="bm-topic">{{ dailyQuote.topic.name }}</span>
        </div>

        <template v-if="dailyQuote">
          <span class="bm-kicker">{{ greeting }} · فائدة اليوم</span>
          <h2 class="bm-quote-title">{{ dailyQuote.title }}</h2>
          <p v-if="dailyQuote.excerpt" class="bm-lead">{{ dailyQuote.excerpt }}</p>
        </template>
        <template v-else>
          <h2 class="bm-quote-title">{{ store.site.name || 'بصائر' }} — علمٌ نافع، وقلبٌ مطمئن</h2>
          <p class="bm-lead">
            مساحتك الهادئة لمتابعة خطب ودروس وخواطر الشيخ، مع مصحف كامل بـ ٨ روايات، ومكتبة أزهرية وتراثية للبحث والقراءة الفورية.
          </p>
        </template>

        <div class="bm-acts">
          <button v-if="dailyQuote" type="button" class="bm-btn solid" @click="activePostId = dailyQuote.id">
            <i class="ti ti-book-2"></i> اقرأ الفائدة كاملة
          </button>
          <button v-if="dailyQuote" type="button" class="bm-btn glass" :disabled="cardBusy" @click="shareDailyQuoteCard">
            <i class="ti ti-photo-share"></i> {{ cardBusy ? 'جاري...' : 'بطاقة صورة' }}
          </button>
          <button v-if="home.data.value?.latestAudio" type="button" class="bm-btn glass" @click="playLatestAudio">
            <i class="ti ti-headphones"></i> أحدث درس صوتي
          </button>
        </div>
      </div>

      <!-- العمود الجانبي: اختصارات يومك + إحصائيات المنصة -->
      <div class="bento-side">
        <div class="bs-tiles">
          <RouterLink to="/quran" class="bs-tile emerald">
            <span class="bst-ico"><i class="ti ti-book-2"></i></span>
            <div class="bst-txt">
              <strong>المصحف الشريف</strong>
              <small>{{ quran.lastRead ? `وردك: ص ${toArDigits(quran.lastRead.page || 1)}` : '٨ روايات وتفسير' }}</small>
            </div>
          </RouterLink>

          <RouterLink to="/tools?tab=azkar" class="bs-tile amber">
            <span class="bst-ico"><i class="ti" :class="isMorning ? 'ti-sunrise' : 'ti-moon-stars'"></i></span>
            <div class="bst-txt">
              <strong>{{ dailyGreeting }}</strong>
              <small>حصن المسلم اليومي</small>
            </div>
          </RouterLink>

          <RouterLink to="/tools?tab=prayer" class="bs-tile teal">
            <span class="bst-ico"><i class="ti ti-clock"></i></span>
            <div class="bst-txt">
              <strong>مواقيت الصلاة</strong>
              <small>والسبحة وحاسبة الزكاة</small>
            </div>
          </RouterLink>

          <RouterLink to="/ask" class="bs-tile gold">
            <span class="bst-ico"><i class="ti ti-message-question"></i></span>
            <div class="bst-txt">
              <strong>اسأل الشيخ</strong>
              <small>أو اقترح موضوعًا</small>
            </div>
          </RouterLink>
        </div>

        <div v-if="counts.audios || counts.posts || counts.books" class="bs-stats">
          <RouterLink to="/audio" class="bs-stat">
            <strong>{{ toArDigits(counts.audios || 0) }}</strong>
            <span>صوتية</span>
          </RouterLink>
          <RouterLink to="/videos" class="bs-stat">
            <strong>{{ toArDigits(counts.videos || 0) }}</strong>
            <span>مرئية</span>
          </RouterLink>
          <RouterLink to="/posts" class="bs-stat">
            <strong>{{ toArDigits(counts.posts || 0) }}</strong>
            <span>منشور</span>
          </RouterLink>
          <RouterLink to="/books" class="bs-stat">
            <strong>{{ toArDigits(counts.books || 0) }}</strong>
            <span>كتاب</span>
          </RouterLink>
        </div>
      </div>
    </section>

    <StateView :loading="home.loading.value" :error="home.error.value" skeleton="page" @retry="home.reload">
      <!-- ٢. صف ذكي: أحدث الصوتيات + أحدث الخواطر -->
      <div class="split-2">
        <section v-if="latestAudios.length" class="section" aria-labelledby="audios-title">
          <div class="section-head">
            <h2 id="audios-title">أحدث الصوتيات</h2>
            <RouterLink to="/audio">كل الصوتيات ←</RouterLink>
          </div>
          <div class="audio-list">
            <div
              v-for="a in latestAudios.slice(0, 6)"
              :key="a.id"
              class="audio-row"
              :class="{ playing: player.track?.id === a.id && !player.isLive }"
            >
              <button
                type="button"
                class="play-dot"
                :class="{ on: player.track?.id === a.id && player.playing && !player.isLive }"
                :aria-label="`تشغيل ${a.title}`"
                @click="playAudioItem(a)"
              >
                <span v-if="player.track?.id === a.id && player.playing && !player.isLive" class="h-eq" aria-hidden="true">
                  <i></i><i></i><i></i>
                </span>
                <i v-else class="ti ti-player-play"></i>
              </button>
              <RouterLink :to="slugPath('audio', a.id, a.title)" class="ar-info">
                <strong>{{ a.title }}</strong>
                <span>
                  <template v-if="a.topic">{{ a.topic.name }} · </template>
                  {{ formatDate(a.date) }}
                </span>
              </RouterLink>
              <span v-if="a.duration" class="ar-dur">{{ clock(a.duration) }}</span>
            </div>
          </div>
        </section>

        <section v-if="latestPosts.length" class="section" aria-labelledby="posts-title">
          <div class="section-head">
            <h2 id="posts-title">أحدث الخواطر والمنشورات</h2>
            <RouterLink to="/posts">كل المنشورات ←</RouterLink>
          </div>
          <div class="posts-stack">
            <a
              v-for="p in latestPosts.slice(0, 3)"
              :key="p.id"
              :href="slugPath('posts', p.id, p.title)"
              class="mini-post"
              @click.prevent="activePostId = p.id"
            >
              <div class="mp-meta">
                <span v-if="p.topic" class="pill">{{ p.topic.name }}</span>
                <span class="mp-date">{{ formatDate(p.date) }}</span>
              </div>
              <h3>{{ p.title }}</h3>
              <p v-if="p.excerpt">{{ p.excerpt }}</p>
            </a>
          </div>
        </section>
      </div>

      <!-- ٣. أحدث المرئيات -->
      <section v-if="latestVideos.length" class="section" aria-labelledby="videos-title">
        <div class="section-head">
          <h2 id="videos-title">أحدث المرئيات</h2>
          <RouterLink to="/videos">كل المرئيات ←</RouterLink>
        </div>
        <div class="videos-row">
          <RouterLink v-for="v in latestVideos" :key="v.id" :to="slugPath('videos', v.id, v.title)" class="v-card">
            <VideoThumb :video="v" />
            <div class="v-body">
              <h3>{{ v.title }}</h3>
              <span>{{ formatDate(v.date) }}</span>
            </div>
          </RouterLink>
        </div>
      </section>

      <!-- ٤. مختارات من المكتبة الأزهرية والتراثية (بأغلفة الكتب ذات الكعب الملوّن) -->
      <section v-if="featuredBooks.length" class="section" aria-labelledby="books-title">
        <div class="section-head">
          <h2 id="books-title">من المكتبة الأزهرية والتراثية</h2>
          <RouterLink to="/books">تصفح المكتبة ←</RouterLink>
        </div>
        <div class="books-row">
          <RouterLink
            v-for="(b, idx) in featuredBooks"
            :key="b.id"
            :to="slugPath('books', b.id, b.title)"
            class="book-cover"
            :style="{ '--spine': SPINE_COLORS[idx % SPINE_COLORS.length] }"
          >
            <span class="bc-spine" aria-hidden="true"></span>
            <div class="bc-inner">
              <span class="pill">{{ b.category_name }}</span>
              <h3>{{ b.title }}</h3>
              <p>{{ b.author }} <span v-if="b.author_death">(ت {{ toArDigits(b.author_death) }} هـ)</span></p>
              <span class="mp-more">افتح الكتاب <i class="ti ti-arrow-left"></i></span>
            </div>
          </RouterLink>
        </div>
      </section>

      <!-- ٥. السلاسل العلمية المختارة -->
      <section v-if="series.length" class="section" aria-labelledby="series-title">
        <div class="section-head">
          <h2 id="series-title">سلاسل علمية مختارة</h2>
          <RouterLink to="/lessons">كل السلاسل ←</RouterLink>
        </div>
        <div class="grid-cards">
          <SeriesCard v-for="s in series" :key="s.id" :series="s" />
        </div>
      </section>
    </StateView>

    <PostModal
      :post="activePost"
      :has-prev="activePostIndex > 0"
      :has-next="activePostIndex >= 0 && activePostIndex < modalPool.length - 1"
      :saved="activePost ? isSaved(activePost.id) : false"
      @close="activePostId = null"
      @prev="activePostIndex > 0 && (activePostId = modalPool[activePostIndex - 1].id)"
      @next="activePostIndex < modalPool.length - 1 && (activePostId = modalPool[activePostIndex + 1].id)"
      @toggle-save="toggleSave"
    />
  </div>
</template>

<style scoped>
.home-bento { gap: 28px; }

/* ١. Bento Hero */
.bento-hero {
  display: grid;
  grid-template-columns: minmax(0, 1.35fr) minmax(0, 1fr);
  gap: 16px;
}

.bento-main {
  padding: 26px 28px;
  border-radius: 24px;
  background: linear-gradient(140deg, #1b5241 0%, #26604f 58%, #163d31 100%);
  color: #f4faf7;
  box-shadow: 0 14px 36px rgba(24, 66, 53, 0.24);
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.bm-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  flex-wrap: wrap;
}
.bm-pill {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12.5px;
  font-weight: 600;
  padding: 4px 12px;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.14);
  color: #ffffff;
}
.bm-topic { font-size: 12.5px; opacity: 0.82; }
.bm-kicker {
  font-size: 12px;
  font-weight: 700;
  color: #b7e6d6;
  margin-top: 6px;
}
.bm-h1 {
  margin: 0;
  line-height: 1.4;
}
.bento-main .bm-quote-title {
  font-size: clamp(22px, 2.4vw, 27px);
  line-height: 1.4;
  color: #ffffff;
  margin: 0;
}
.bm-lead {
  font-size: 14.5px;
  line-height: 1.8;
  color: rgba(244, 250, 247, 0.88);
  display: -webkit-box;
  -webkit-line-clamp: 3;
  -webkit-box-orient: vertical;
  overflow: hidden;
  margin: 0;
}
.bm-acts {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
  margin-top: auto;
  padding-top: 10px;
}
.bm-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 39px;
  padding: 0 16px;
  border-radius: 999px;
  font-size: 13.5px;
  font-weight: 600;
  transition: transform 0.14s var(--ease), background 0.15s ease;
}
.bm-btn:active { transform: scale(0.97); }
.bm-btn.solid { background: #ffffff; color: #1b5241; }
.bm-btn.solid:hover { background: #edf7f3; }
.bm-btn.glass {
  background: rgba(255, 255, 255, 0.14);
  color: #ffffff;
  border: 1px solid rgba(255, 255, 255, 0.22);
}
.bm-btn.glass:hover { background: rgba(255, 255, 255, 0.22); }

/* Bento Side Column */
.bento-side {
  display: flex;
  flex-direction: column;
  gap: 12px;
}
.bs-tiles {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 10px;
  flex: 1;
}
.bs-tile {
  display: flex;
  align-items: center;
  gap: 11px;
  padding: 14px;
  border-radius: 18px;
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
  transition: transform 0.15s var(--ease), border-color 0.15s ease, box-shadow 0.15s ease;
}
.bs-tile:hover {
  transform: translateY(-2px);
  border-color: var(--primary);
  box-shadow: var(--shadow-md);
}
.bst-ico {
  width: 42px; height: 42px; border-radius: 13px; flex-shrink: 0;
  display: grid; place-items: center; font-size: 21px;
}
.bs-tile.emerald .bst-ico { background: #dff2eb; color: #1f6450; }
.bs-tile.amber .bst-ico { background: #fdf1d6; color: #9a6700; }
.bs-tile.teal .bst-ico { background: #dcf1f3; color: #0f6b78; }
.bs-tile.gold .bst-ico { background: #f3ecd9; color: #7d5f27; }

:root[data-theme="dark"] .bs-tile.emerald .bst-ico { background: #19362c; color: #82cbb3; }
:root[data-theme="dark"] .bs-tile.amber .bst-ico { background: #362a14; color: #f0c975; }
:root[data-theme="dark"] .bs-tile.teal .bst-ico { background: #143238; color: #7bd2de; }
:root[data-theme="dark"] .bs-tile.gold .bst-ico { background: #332b19; color: #dfc282; }

.bst-txt { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
.bst-txt strong { font-size: 14px; font-weight: 700; color: var(--text); }
.bst-txt small { font-size: 11.5px; color: var(--text-3); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }

.bs-stats {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 8px;
  padding: 12px 14px;
  border-radius: 16px;
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
}
.bs-stat {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 1px;
  padding: 4px;
  border-radius: 10px;
  transition: background 0.14s ease;
}
.bs-stat:hover { background: var(--surface); }
.bs-stat strong { font-size: 18px; font-weight: 700; color: var(--primary); }
.bs-stat span { font-size: 11.5px; color: var(--text-3); }

/* ٢. Split Audios + Posts */
.split-2 {
  display: grid;
  grid-template-columns: minmax(0, 1.15fr) minmax(0, 1fr);
  gap: 20px;
  align-items: start;
}

.section { display: flex; flex-direction: column; gap: 14px; }
.section-head { display: flex; align-items: center; justify-content: space-between; gap: 10px; }
.section-head h2 { font-size: 19px; font-weight: 700; margin: 0; color: var(--text); }
.section-head a { font-size: 13.5px; font-weight: 600; color: var(--primary); }
.pill {
  font-size: 11.5px; font-weight: 600; color: var(--primary);
  background: var(--primary-soft); padding: 2px 10px; border-radius: 999px; align-self: flex-start;
}

.audio-list {
  display: flex; flex-direction: column;
  background: var(--card); border: 1px solid var(--border);
  border-radius: 20px; box-shadow: var(--shadow-sm); overflow: hidden;
}
.audio-row {
  display: flex; align-items: center; gap: 12px;
  padding: 12px 16px; border-bottom: 1px solid var(--border);
  transition: background .15s ease;
}
.audio-row:last-child { border-bottom: 0; }
.audio-row:hover { background: var(--surface); }
.audio-row.playing { background: color-mix(in srgb, var(--primary-soft) 55%, transparent); }
.play-dot {
  width: 40px; height: 40px; border-radius: 13px; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-size: 16px;
  transition: background .15s ease, color .15s ease;
}
.play-dot.on, .play-dot:hover { background: var(--primary); color: var(--on-primary); }
.ar-info { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.ar-info strong { font-size: 14px; font-weight: 600; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ar-info span { font-size: 12px; color: var(--text-3); }
.ar-dur { font-size: 12px; color: var(--text-3); font-variant-numeric: tabular-nums; flex-shrink: 0; }

.h-eq { display: inline-flex; align-items: flex-end; gap: 2px; height: 13px; }
.h-eq i { display: block; width: 2.5px; border-radius: 2px; background: currentColor; animation: hEq 0.75s ease-in-out infinite alternate; }
.h-eq i:nth-child(1) { height: 5px; animation-delay: 0s; }
.h-eq i:nth-child(2) { height: 13px; animation-delay: 0.18s; }
.h-eq i:nth-child(3) { height: 8px; animation-delay: 0.36s; }
@keyframes hEq { from { transform: scaleY(0.32); } to { transform: scaleY(1); } }

.posts-stack { display: flex; flex-direction: column; gap: 12px; }
.mini-post {
  display: flex; flex-direction: column; gap: 7px;
  padding: 16px 18px; border-radius: 18px;
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  transition: transform .15s var(--ease), border-color .15s ease, box-shadow .15s ease;
}
.mini-post:hover { transform: translateY(-2px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.mp-meta { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.mp-date { font-size: 12px; color: var(--text-3); }
.mini-post h3 {
  font-size: 15.5px; font-weight: 700; line-height: 1.45; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.mini-post p {
  font-size: 13px; line-height: 1.7; color: var(--text-2); margin: 0;
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}

/* ٣. المرئيات */
.videos-row { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 14px; }
.v-card {
  display: flex; flex-direction: column; gap: 10px;
  background: var(--card); border: 1px solid var(--border); border-radius: 18px;
  overflow: hidden; box-shadow: var(--shadow-sm);
  transition: transform .15s var(--ease), border-color .15s ease, box-shadow .15s ease;
}
.v-card:hover { transform: translateY(-2px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.v-body { padding: 0 14px 14px; display: flex; flex-direction: column; gap: 4px; }
.v-body h3 {
  font-size: 14.5px; font-weight: 600; line-height: 1.5; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.v-body span { font-size: 12px; color: var(--text-3); }

/* ٤. أغلفة الكتب ذات الكعب الملوّن */
.books-row { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 14px; }
.book-cover {
  display: flex;
  border-radius: 18px 6px 6px 18px;
  background: var(--card); border: 1px solid var(--border);
  box-shadow: var(--shadow-sm); overflow: hidden;
  transition: transform .16s var(--ease), border-color .16s ease, box-shadow .16s ease;
}
.book-cover:hover { transform: translateY(-3px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.bc-spine { width: 11px; flex-shrink: 0; background: var(--spine, var(--primary)); }
.bc-inner { flex: 1; padding: 16px; display: flex; flex-direction: column; gap: 8px; min-width: 0; }
.bc-inner h3 {
  font-size: 15px; font-weight: 700; line-height: 1.48; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.bc-inner p { font-size: 12.5px; color: var(--text-3); margin: 0; flex: 1; }
.mp-more { display: inline-flex; align-items: center; gap: 4px; font-size: 13px; font-weight: 600; color: var(--primary); margin-top: auto; }

@media (max-width: 1140px) {
  .bento-hero, .split-2 { grid-template-columns: 1fr; }
  .videos-row, .books-row { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
</style>
