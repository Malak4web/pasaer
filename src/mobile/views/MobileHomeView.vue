<script setup>
import { ref, computed } from 'vue'
import { api } from '@/api'
import { useFetch } from '@/composables/useFetch'
import { usePlayerStore } from '@/stores/player'
import { useSiteStore } from '@/stores/site'
import { useQuranStore } from '@/stores/quran'
import { useSavedStore } from '@/stores/saved'
import { useThemeStore } from '@/stores/theme'
import { RADIO_STATIONS } from '@/data/muslimTools'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { date as formatDate, clock, toArDigits } from '@/utils/format'
import { slugPath } from '@/utils/slug'
import BrandMark from '@/components/BrandMark.vue'
import VideoThumb from '@/components/VideoThumb.vue'
import SeriesCard from '@/components/SeriesCard.vue'
import StateView from '@/components/StateView.vue'
import PostModal from '@/components/PostModal.vue'

const player = usePlayerStore()
const store = useSiteStore()
const quran = useQuranStore()
const savedStore = useSavedStore()
const theme = useThemeStore()

const isMorning = computed(() => {
  const h = new Date().getHours()
  return h >= 4 && h < 15
})
const greeting = computed(() => (isMorning.value ? 'صباح النور والبركة' : 'مساء السكينة والطمأنينة'))
const cardBusy = ref(false)

const home = useFetch(() => api.home())
const latestPosts = computed(() => home.data.value?.latestPosts || [])
const dailyQuote = computed(() => home.data.value?.dailyQuote || latestPosts.value[0] || null)
const latestAudios = computed(() => home.data.value?.latestAudios || [])
const latestVideos = computed(() => home.data.value?.latestVideos || [])
const featuredBooks = computed(() => home.data.value?.featuredBooks || [])
const series = computed(() => home.data.value?.series || [])
const resume = computed(() => player.continueListening[0] || null)

const resumePct = computed(() =>
  resume.value ? Math.min(100, (resume.value.position / (resume.value.duration || 1)) * 100) : 0
)

const SPINE_COLORS = [
  '#1b6b52',
  '#215a7a',
  '#6b4c2a',
  '#5c4b7d',
  '#7a3b44',
  '#2f6d5d',
]

function toggleRadio() {
  if (player.isLive && player.playing) player.pause()
  else player.play(RADIO_STATIONS[0])
}

async function resumeListening() {
  if (!resume.value) return
  const t = resume.value.track
  if (player.isCurrent(t.id)) return player.toggle()
  try {
    const res = await api.audio(t.id)
    player.play(res.item, res.queue)
  } catch {
    player.play(t)
  }
}

function playAudioItem(audio) {
  if (!audio) return
  if (player.track?.id === audio.id && !player.isLive) {
    player.toggle()
    return
  }
  player.play(audio, latestAudios.value)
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
    await shareOrDownloadQuoteCard(
      {
        eyebrow: 'فائدة اليوم',
        title: dailyQuote.value.title,
        body: dailyQuote.value.excerpt || dailyQuote.value.title,
        attribution: store.site.speaker ? `الشيخ ${store.site.speaker} · ${store.site.name}` : store.site.name,
        siteName: store.site.name || 'بصائر',
        theme: 'emerald',
      },
      `basaer-daily-${dailyQuote.value.id}.png`
    )
  } catch {} finally {
    cardBusy.value = false
  }
}
</script>

<template>
  <div class="m-home">
    <!-- 1. Native App Greeting Header -->
    <header class="mh-bar">
      <div class="mh-brand">
        <BrandMark class="mh-mark" />
        <div class="mh-greet">
          <span class="mh-hi">{{ greeting }}</span>
          <strong>{{ store.site.name || 'بصائر' }}</strong>
        </div>
      </div>

      <div class="mh-acts">
        <button
          type="button"
          class="mh-ico"
          :class="{ live: player.isLive && player.playing }"
          aria-label="إذاعة القرآن الكريم"
          @click="toggleRadio"
        >
          <i class="ti ti-radio"></i>
          <span v-if="player.isLive && player.playing" class="mh-dot"></span>
        </button>
        <button
          type="button"
          class="mh-ico"
          :aria-label="theme.isDark ? 'الوضع النهاري' : 'الوضع الليلي'"
          @click="theme.toggle()"
        >
          <i class="ti" :class="theme.isDark ? 'ti-sun' : 'ti-moon'"></i>
        </button>
      </div>
    </header>

    <div class="m-screen">
      <!-- 2. Spotlight Search Bar -->
      <RouterLink to="/search" class="mh-search">
        <i class="ti ti-search" aria-hidden="true"></i>
        <span>ابحث عن درس، صوتية، كتاب، أو خاطرة...</span>
      </RouterLink>

      <!-- 3. Quick-Access App Shortcuts Rail -->
      <section class="mh-rail" aria-label="وصول سريع">
        <RouterLink to="/quran" class="mh-app-ico">
          <span class="ico-box emerald"><i class="ti ti-book-2"></i></span>
          <span>المصحف</span>
          <em v-if="quran.lastRead?.page" class="ico-badge">ص {{ toArDigits(quran.lastRead.page) }}</em>
        </RouterLink>

        <RouterLink to="/tools?tab=azkar" class="mh-app-ico">
          <span class="ico-box amber"><i class="ti" :class="isMorning ? 'ti-sunrise' : 'ti-moon-stars'"></i></span>
          <span>الأذكار</span>
        </RouterLink>

        <RouterLink to="/tools?tab=prayer" class="mh-app-ico">
          <span class="ico-box teal"><i class="ti ti-clock"></i></span>
          <span>الصلاة</span>
        </RouterLink>

        <button type="button" class="mh-app-ico" @click="toggleRadio">
          <span class="ico-box rose" :class="{ pulsing: player.isLive && player.playing }">
            <i class="ti ti-radio"></i>
          </span>
          <span>الإذاعة</span>
        </button>

        <RouterLink to="/books" class="mh-app-ico">
          <span class="ico-box indigo"><i class="ti ti-books"></i></span>
          <span>المكتبة</span>
        </RouterLink>

        <RouterLink to="/notebook" class="mh-app-ico">
          <span class="ico-box emerald"><i class="ti ti-notebook"></i></span>
          <span>دفتري</span>
        </RouterLink>

        <RouterLink to="/posts" class="mh-app-ico">
          <span class="ico-box clay"><i class="ti ti-notes"></i></span>
          <span>المنشورات</span>
        </RouterLink>

        <RouterLink to="/lessons" class="mh-app-ico">
          <span class="ico-box slate"><i class="ti ti-stack-2"></i></span>
          <span>السلاسل</span>
        </RouterLink>

        <RouterLink to="/ask" class="mh-app-ico">
          <span class="ico-box gold"><i class="ti ti-message-question"></i></span>
          <span>اسأل الشيخ</span>
        </RouterLink>
      </section>

      <!-- 4. Continue Listening Banner -->
      <section v-if="resume" class="mh-resume" @click="resumeListening">
        <div class="mr-play">
          <i class="ti" :class="player.isCurrent(resume.track.id) && player.playing ? 'ti-player-pause-filled' : 'ti-player-play-filled'"></i>
        </div>
        <div class="mr-body">
          <span class="mr-lbl">أكمل الاستماع · متبقٍّ {{ clock(resume.duration - resume.position) }}</span>
          <strong>{{ resume.track.title }}</strong>
          <div class="mr-bar"><span :style="{ width: resumePct + '%' }"></span></div>
        </div>
      </section>

      <!-- 5. Daily Wisdom Hero Card ("فائدة اليوم") -->
      <section v-if="dailyQuote" class="mh-daily">
        <div class="md-top">
          <span class="md-pill"><i class="ti ti-sparkles"></i> فائدة اليوم</span>
          <span v-if="dailyQuote.topic" class="md-topic">{{ dailyQuote.topic.name }}</span>
        </div>
        <h2>{{ dailyQuote.title }}</h2>
        <p v-if="dailyQuote.excerpt">{{ dailyQuote.excerpt }}</p>
        <div class="md-acts">
          <button type="button" class="md-btn primary" @click="activePostId = dailyQuote.id">
            اقرأ كاملة
          </button>
          <button type="button" class="md-btn ghost" :disabled="cardBusy" @click="shareDailyQuoteCard">
            <i class="ti ti-photo-share"></i>
            {{ cardBusy ? 'جاري...' : 'بطاقة صورة' }}
          </button>
        </div>
      </section>

      <StateView :loading="home.loading.value" :error="home.error.value" skeleton="page" @retry="home.reload">
        <!-- 6. Latest Audios (Inset Native List) -->
        <section v-if="latestAudios.length" class="mh-sec">
          <div class="m-sec-head">
            <h2>أحدث الصوتيات</h2>
            <RouterLink to="/audio">الكل <i class="ti ti-chevron-left"></i></RouterLink>
          </div>
          <div class="m-group-card">
            <div v-for="a in latestAudios.slice(0, 5)" :key="a.id" class="mh-audio-row">
              <button
                type="button"
                class="ma-play"
                :class="{ on: player.track?.id === a.id && player.playing && !player.isLive }"
                :aria-label="`تشغيل ${a.title}`"
                @click="playAudioItem(a)"
              >
                <span v-if="player.track?.id === a.id && player.playing && !player.isLive" class="m-eq">
                  <i></i><i></i><i></i>
                </span>
                <i v-else class="ti ti-player-play-filled"></i>
              </button>
              <RouterLink :to="slugPath('audio', a.id, a.title)" class="ma-info">
                <strong>{{ a.title }}</strong>
                <span>
                  <template v-if="a.topic">{{ a.topic.name }} · </template>
                  {{ formatDate(a.date) }}
                </span>
              </RouterLink>
              <span v-if="a.duration" class="ma-dur">{{ clock(a.duration) }}</span>
            </div>
          </div>
        </section>

        <!-- 7. Latest Videos Horizontal Carousel -->
        <section v-if="latestVideos.length" class="mh-sec">
          <div class="m-sec-head">
            <h2>أحدث المرئيات</h2>
            <RouterLink to="/videos">الكل <i class="ti ti-chevron-left"></i></RouterLink>
          </div>
          <div class="m-hscroll">
            <RouterLink v-for="v in latestVideos" :key="v.id" :to="slugPath('videos', v.id, v.title)" class="mh-vid-card">
              <VideoThumb :video="v" />
              <div class="mv-body">
                <h3>{{ v.title }}</h3>
                <span>{{ formatDate(v.date) }}</span>
              </div>
            </RouterLink>
          </div>
        </section>

        <!-- 8. Latest Posts Swipeable Cards -->
        <section v-if="latestPosts.length" class="mh-sec">
          <div class="m-sec-head">
            <h2>خواطر ومنشورات</h2>
            <RouterLink to="/posts">الكل <i class="ti ti-chevron-left"></i></RouterLink>
          </div>
          <div class="m-hscroll">
            <a
              v-for="p in latestPosts"
              :key="p.id"
              :href="slugPath('posts', p.id, p.title)"
              class="mh-post-card"
              @click.prevent="activePostId = p.id"
            >
              <div class="mp-head">
                <span v-if="p.topic" class="mp-tag">{{ p.topic.name }}</span>
                <span class="mp-date">{{ formatDate(p.date) }}</span>
              </div>
              <h3>{{ p.title }}</h3>
              <p v-if="p.excerpt">{{ p.excerpt }}</p>
              <span class="mp-read">اقرأ الآن <i class="ti ti-arrow-left"></i></span>
            </a>
          </div>
        </section>

        <!-- 9. Heritage Library Shelf (Book Covers Carousel) -->
        <section v-if="featuredBooks.length" class="mh-sec">
          <div class="m-sec-head">
            <h2>المكتبة التراثية</h2>
            <RouterLink to="/books">المكتبة <i class="ti ti-chevron-left"></i></RouterLink>
          </div>
          <div class="m-hscroll">
            <RouterLink
              v-for="(b, idx) in featuredBooks"
              :key="b.id"
              :to="slugPath('books', b.id, b.title)"
              class="mh-book-card"
              :style="{ '--spine': SPINE_COLORS[idx % SPINE_COLORS.length] }"
            >
              <span class="mb-spine"></span>
              <div class="mb-inner">
                <span class="mb-cat">{{ b.category_name }}</span>
                <h3>{{ b.title }}</h3>
                <p>{{ b.author }}</p>
              </div>
            </RouterLink>
          </div>
        </section>

        <!-- 10. Scientific Series Carousel -->
        <section v-if="series.length" class="mh-sec">
          <div class="m-sec-head">
            <h2>سلاسل علمية مختارة</h2>
            <RouterLink to="/lessons">كل السلاسل <i class="ti ti-chevron-left"></i></RouterLink>
          </div>
          <div class="m-hscroll">
            <div v-for="s in series" :key="s.id" class="mh-series-item">
              <SeriesCard :series="s" />
            </div>
          </div>
        </section>
      </StateView>
    </div>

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
.m-home {
  display: flex;
  flex-direction: column;
}

.mh-bar {
  position: sticky;
  top: 0;
  z-index: 30;
  display: flex;
  align-items: center;
  justify-content: space-between;
  padding: calc(10px + env(safe-area-inset-top)) 16px 10px;
  background: var(--m-glass);
  backdrop-filter: saturate(1.7) blur(18px);
  -webkit-backdrop-filter: saturate(1.7) blur(18px);
  border-bottom: 1px solid var(--m-border);
}
.mh-brand {
  display: flex;
  align-items: center;
  gap: 10px;
}
.mh-mark {
  width: 36px;
  height: 36px;
}
.mh-greet {
  display: flex;
  flex-direction: column;
  line-height: 1.25;
}
.mh-hi {
  font-size: 11.5px;
  color: var(--text-3);
  font-weight: 500;
}
.mh-greet strong {
  font-size: 17px;
  font-weight: 700;
  color: var(--text);
}
.mh-acts {
  display: flex;
  align-items: center;
  gap: 8px;
}
.mh-ico {
  position: relative;
  width: 40px;
  height: 40px;
  border-radius: 50%;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  display: grid;
  place-items: center;
  font-size: 19px;
  color: var(--text);
  box-shadow: var(--m-shadow-sm);
}
.mh-ico:active { transform: scale(0.92); }
.mh-ico.live {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}
.mh-dot {
  position: absolute;
  top: 8px;
  inset-inline-end: 8px;
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: #dc2626;
  box-shadow: 0 0 0 2px var(--m-card);
}

/* Search Trigger */
.mh-search {
  display: flex;
  align-items: center;
  gap: 10px;
  height: 46px;
  padding: 0 16px;
  border-radius: 16px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  color: var(--text-3);
  font-size: 14px;
  box-shadow: var(--m-shadow-sm);
}
.mh-search .ti { font-size: 19px; color: var(--primary); }
.mh-search:active { transform: scale(0.985); }

/* Quick Shortcuts Rail */
.mh-rail {
  display: flex;
  gap: 14px;
  overflow-x: auto;
  scrollbar-width: none;
  margin-inline: -16px;
  padding: 2px 16px;
}
.mh-rail::-webkit-scrollbar { display: none; }
.mh-app-ico {
  position: relative;
  flex-shrink: 0;
  width: 62px;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 6px;
  font-size: 12px;
  font-weight: 600;
  color: var(--text-2);
}
.mh-app-ico:active .ico-box { transform: scale(0.9); }
.ico-box {
  width: 54px;
  height: 54px;
  border-radius: 18px;
  display: grid;
  place-items: center;
  font-size: 24px;
  box-shadow: var(--m-shadow-sm);
  transition: transform 0.14s var(--m-ease-spring);
}
.ico-box.emerald { background: #dff2eb; color: #1f6450; }
.ico-box.amber { background: #fdf1d6; color: #9a6700; }
.ico-box.teal { background: #dcf1f3; color: #0f6b78; }
.ico-box.rose { background: #fce2e2; color: #b91c1c; }
.ico-box.indigo { background: #e4e7f7; color: #394989; }
.ico-box.clay { background: #f5e6e0; color: #8c4836; }
.ico-box.slate { background: #e6ecea; color: #365047; }
.ico-box.gold { background: #f3ecd9; color: #7d5f27; }

:root[data-theme="dark"] .ico-box.emerald { background: #19362c; color: #82cbb3; }
:root[data-theme="dark"] .ico-box.amber { background: #362a14; color: #f0c975; }
:root[data-theme="dark"] .ico-box.teal { background: #143238; color: #7bd2de; }
:root[data-theme="dark"] .ico-box.rose { background: #3b1c1c; color: #fca5a5; }
:root[data-theme="dark"] .ico-box.indigo { background: #222742; color: #a7b4eb; }
:root[data-theme="dark"] .ico-box.clay { background: #36221c; color: #e2aa98; }
:root[data-theme="dark"] .ico-box.slate { background: #1f2e29; color: #9db8af; }
:root[data-theme="dark"] .ico-box.gold { background: #332b19; color: #dfc282; }

.ico-badge {
  position: absolute;
  top: -4px;
  inset-inline-end: 0;
  font-style: normal;
  font-size: 10px;
  font-weight: 700;
  padding: 1px 6px;
  border-radius: 999px;
  background: var(--primary);
  color: var(--on-primary);
  box-shadow: 0 2px 6px rgba(0, 0, 0, 0.2);
}

/* Continue Listening Card */
.mh-resume {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-card);
  cursor: pointer;
}
.mr-play {
  width: 44px;
  height: 44px;
  border-radius: 14px;
  flex-shrink: 0;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 19px;
}
.mr-body {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.mr-lbl { font-size: 11.5px; color: var(--primary); font-weight: 600; }
.mr-body strong {
  font-size: 14.5px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.mr-bar {
  height: 4px;
  border-radius: 999px;
  background: var(--m-surface);
  overflow: hidden;
}
.mr-bar span { display: block; height: 100%; background: var(--primary); }

/* Daily Wisdom Hero Card */
.mh-daily {
  position: relative;
  padding: 20px 18px;
  border-radius: var(--m-radius-xl);
  background: linear-gradient(140deg, #1d5443 0%, #26604f 55%, #184235 100%);
  color: #f4faf7;
  box-shadow: 0 12px 30px rgba(24, 66, 53, 0.28);
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.md-top {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}
.md-pill {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  font-size: 12px;
  font-weight: 700;
  padding: 3px 10px;
  border-radius: 999px;
  background: rgba(255, 255, 255, 0.16);
  color: #fff;
}
.md-topic {
  font-size: 12px;
  opacity: 0.82;
}
.mh-daily h2 {
  font-size: 18.5px;
  line-height: 1.45;
  margin: 0;
  color: #fff;
}
.mh-daily p {
  font-size: 13.5px;
  line-height: 1.75;
  color: rgba(244, 250, 247, 0.88);
  display: -webkit-box;
  -webkit-line-clamp: 3;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.md-acts {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-top: 4px;
}
.md-btn {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 38px;
  padding: 0 16px;
  border-radius: 999px;
  font-size: 13.5px;
  font-weight: 600;
}
.md-btn.primary {
  background: #ffffff;
  color: #1c5241;
}
.md-btn.ghost {
  background: rgba(255, 255, 255, 0.14);
  color: #ffffff;
  border: 1px solid rgba(255, 255, 255, 0.22);
}

/* Sections */
.mh-sec {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

/* Audio inset rows */
.mh-audio-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  border-bottom: 1px solid var(--m-border);
}
.mh-audio-row:last-child { border-bottom: 0; }
.ma-play {
  width: 40px;
  height: 40px;
  border-radius: 13px;
  flex-shrink: 0;
  background: var(--primary-soft);
  color: var(--primary);
  display: grid;
  place-items: center;
  font-size: 16px;
}
.ma-play.on {
  background: var(--primary);
  color: var(--on-primary);
}
.ma-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.ma-info strong {
  font-size: 14px;
  font-weight: 600;
  color: var(--text);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.ma-info span {
  font-size: 12px;
  color: var(--text-3);
}
.ma-dur {
  font-size: 12px;
  color: var(--text-3);
  font-variant-numeric: tabular-nums;
}

/* Video Horizontal Cards */
.mh-vid-card {
  flex: 0 0 248px;
  scroll-snap-align: start;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  overflow: hidden;
  box-shadow: var(--m-shadow-sm);
  display: flex;
  flex-direction: column;
}
.mv-body {
  padding: 10px 12px 12px;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.mv-body h3 {
  font-size: 14px;
  font-weight: 600;
  line-height: 1.45;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mv-body span { font-size: 11.5px; color: var(--text-3); }

/* Post Horizontal Cards */
.mh-post-card {
  flex: 0 0 272px;
  scroll-snap-align: start;
  padding: 16px;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-sm);
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.mp-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}
.mp-tag {
  font-size: 11px;
  font-weight: 700;
  color: var(--primary);
  background: var(--primary-soft);
  padding: 2px 9px;
  border-radius: 999px;
}
.mp-date { font-size: 11.5px; color: var(--text-3); }
.mh-post-card h3 {
  font-size: 15.5px;
  line-height: 1.45;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mh-post-card p {
  font-size: 13px;
  line-height: 1.7;
  color: var(--text-2);
  flex: 1;
  display: -webkit-box;
  -webkit-line-clamp: 3;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mp-read {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  font-size: 12.5px;
  font-weight: 700;
  color: var(--primary);
}

/* Book Spine Cover Cards */
.mh-book-card {
  flex: 0 0 156px;
  scroll-snap-align: start;
  position: relative;
  display: flex;
  border-radius: 14px 6px 6px 14px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-card);
  overflow: hidden;
  min-height: 176px;
}
.mb-spine {
  width: 11px;
  flex-shrink: 0;
  background: var(--spine, var(--primary));
}
.mb-inner {
  flex: 1;
  padding: 12px 11px;
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.mb-cat {
  font-size: 10.5px;
  font-weight: 700;
  color: var(--primary);
}
.mb-inner h3 {
  font-size: 14px;
  font-weight: 700;
  line-height: 1.45;
  display: -webkit-box;
  -webkit-line-clamp: 3;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.mb-inner p {
  margin-top: auto;
  font-size: 11.5px;
  color: var(--text-3);
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}

.mh-series-item {
  flex: 0 0 250px;
  scroll-snap-align: start;
}
</style>
