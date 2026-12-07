<script setup>
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import { api } from '@/api'
import { useFetch } from '@/composables/useFetch'
import { usePlayerStore } from '@/stores/player'
import { useSiteStore } from '@/stores/site'
import { useQuranStore } from '@/stores/quran'
import { useSavedStore } from '@/stores/saved'
import { RADIO_STATIONS } from '@/data/muslimTools'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { date as formatDate, clock, toArDigits } from '@/utils/format'
import ContinueCard from '@/components/ContinueCard.vue'
import VideoThumb from '@/components/VideoThumb.vue'
import SeriesCard from '@/components/SeriesCard.vue'
import StateView from '@/components/StateView.vue'
import PostModal from '@/components/PostModal.vue'

const router = useRouter()
const player = usePlayerStore()
const store = useSiteStore()
const quran = useQuranStore()
const savedStore = useSavedStore()

const isMorning = computed(() => {
  const h = new Date().getHours()
  return h >= 4 && h < 15
})
const dailyGreeting = computed(() => (isMorning.value ? 'أذكار الصباح' : 'أذكار المساء'))
const cardBusy = ref(false)

const q = ref('')
function submitSearch() {
  const term = q.value.trim()
  if (!term) return
  router.push({ path: '/search', query: { q: term } })
}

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

async function playAudioItem(audio) {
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

// فتح المنشور في البوب أب مباشرة من الرئيسية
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
  <div class="page home-page">
    <ContinueCard v-if="resume" :entry="resume" />

    <!-- ١. البطاقة الترحيبية التعريفية -->
    <section class="welcome-hero" aria-labelledby="welcome-title">
      <div class="wh-top">
        <span class="wh-badge">
          <i class="ti ti-sparkles" aria-hidden="true"></i>
          المنصة العلمية والدعوية للشيخ {{ store.site.speaker || 'محمود الأزهري' }}
        </span>
        <h1 id="welcome-title">{{ store.site.name || 'بصائر' }} — علمٌ نافع، وقلبٌ مطمئن</h1>
        <p class="wh-lead">
          مساحتك الهادئة لمتابعة خطب ودروس وخواطر الشيخ، مع مصحف كامل بـ ٨ روايات، ومكتبة أزهرية وتراثية للبحث والقراءة الفورية.
        </p>

        <form class="wh-search" @submit.prevent="submitSearch">
          <i class="ti ti-search" aria-hidden="true"></i>
          <input v-model="q" type="search" placeholder="ابحث في الدروس، المنشورات، المرئيات، أو السلاسل..." aria-label="ابحث في الموقع" />
          <button type="submit">بحث</button>
        </form>

        <div class="wh-acts">
          <button v-if="home.data.value?.latestAudio" type="button" class="btn btn-primary" @click="playLatestAudio">
            <i class="ti ti-headphones" aria-hidden="true"></i> استمع لأحدث درس
          </button>
          <button type="button" class="btn btn-soft" :class="{ 'is-live': player.isLive && player.playing }" @click="toggleRadio">
            <i class="ti" :class="player.isLive && player.playing ? 'ti-player-pause' : 'ti-radio'" aria-hidden="true"></i>
            {{ player.isLive && player.playing ? 'إيقاف إذاعة القرآن' : 'إذاعة القرآن مباشر' }}
          </button>
        </div>
      </div>

      <div v-if="counts.audios || counts.posts || counts.books" class="wh-stats">
        <RouterLink to="/audio" class="stat-pill">
          <strong>{{ toArDigits(counts.audios || 0) }}</strong>
          <span>صوتية وخطبة</span>
        </RouterLink>
        <RouterLink to="/videos" class="stat-pill">
          <strong>{{ toArDigits(counts.videos || 0) }}</strong>
          <span>درس مرئي</span>
        </RouterLink>
        <RouterLink to="/posts" class="stat-pill">
          <strong>{{ toArDigits(counts.posts || 0) }}</strong>
          <span>منشور وخاطرة</span>
        </RouterLink>
        <RouterLink to="/books" class="stat-pill">
          <strong>{{ toArDigits(counts.books || 0) }}</strong>
          <span>كتاب تراثي</span>
        </RouterLink>
      </div>
    </section>

    <!-- ١.٥ بطاقة «يومك في بصائر» (العادة اليومية) -->
    <section class="daily-card" aria-labelledby="daily-title">
      <div class="dc-head">
        <h2 id="daily-title"><i class="ti ti-sun-high" aria-hidden="true"></i> يومك في {{ store.site.name || 'بصائر' }}</h2>
        <div class="dc-links">
          <RouterLink to="/quran" class="dc-pill">
            <i class="ti ti-book-2" aria-hidden="true"></i>
            {{ quran.lastRead ? `وردك: صفحة ${toArDigits(quran.lastRead.page || 1)}` : 'ابدأ ورد المصحف' }}
          </RouterLink>
          <RouterLink to="/tools?tab=azkar" class="dc-pill">
            <i class="ti" :class="isMorning ? 'ti-sunrise' : 'ti-moon-stars'" aria-hidden="true"></i>
            {{ dailyGreeting }}
          </RouterLink>
          <RouterLink to="/tools?tab=prayer" class="dc-pill">
            <i class="ti ti-clock" aria-hidden="true"></i>
            مواقيت الصلاة
          </RouterLink>
          <RouterLink to="/ask" class="dc-pill accent">
            <i class="ti ti-message-question" aria-hidden="true"></i>
            اسأل الشيخ / اقترح موضوعًا
          </RouterLink>
        </div>
      </div>

      <div v-if="dailyQuote" class="dc-quote">
        <div class="dc-q-body">
          <span class="dc-q-lbl">فائدة اليوم</span>
          <h3>{{ dailyQuote.title }}</h3>
          <p v-if="dailyQuote.excerpt">{{ dailyQuote.excerpt }}</p>
        </div>
        <div class="dc-q-acts">
          <button type="button" class="btn btn-primary" @click="activePostId = dailyQuote.id">
            اقرأ كاملة
          </button>
          <button type="button" class="btn btn-soft" :disabled="cardBusy" @click="shareDailyQuoteCard">
            <i class="ti ti-photo-share" aria-hidden="true"></i>
            {{ cardBusy ? 'جاري...' : 'بطاقة صورة' }}
          </button>
        </div>
      </div>
    </section>

    <!-- ٢. خريطة الموقع السريعة (٦ بوابات واضحة) -->
    <section class="section" aria-labelledby="portals-title">
      <div class="section-head">
        <h2 id="portals-title">ابدأ من هنا</h2>
      </div>
      <div class="portal-grid">
        <RouterLink to="/quran" class="portal-card">
          <span class="p-ico"><i class="ti ti-book-2"></i></span>
          <div class="p-txt">
            <strong>المصحف الشريف</strong>
            <small>{{ quran.lastRead ? `متابعة صفحة ${toArDigits(quran.lastRead.page || 1)}` : '٦٠٤ صفحة · ٨ روايات وتلاوات' }}</small>
          </div>
        </RouterLink>

        <RouterLink to="/books" class="portal-card">
          <span class="p-ico"><i class="ti ti-books"></i></span>
          <div class="p-txt">
            <strong>المكتبة التراثية</strong>
            <small>{{ counts.books ? `${toArDigits(counts.books)} كتاباً أزهرياً وتراثياً` : 'قراءة وبحث فوري داخل الكتب' }}</small>
          </div>
        </RouterLink>

        <RouterLink to="/posts" class="portal-card">
          <span class="p-ico"><i class="ti ti-notes"></i></span>
          <div class="p-txt">
            <strong>المنشورات والخواطر</strong>
            <small>{{ counts.posts ? `${toArDigits(counts.posts)} مقالة ووقفة دعوية` : 'كتابات وخواطر تُقرأ في دقائق' }}</small>
          </div>
        </RouterLink>

        <RouterLink to="/audio" class="portal-card">
          <span class="p-ico"><i class="ti ti-headphones"></i></span>
          <div class="p-txt">
            <strong>المكتبة الصوتية</strong>
            <small>{{ counts.audios ? `${toArDigits(counts.audios)} خطبة ودرساً صوتياً` : 'خطب ودروس وتلاوات' }}</small>
          </div>
        </RouterLink>

        <RouterLink to="/videos" class="portal-card">
          <span class="p-ico"><i class="ti ti-player-play"></i></span>
          <div class="p-txt">
            <strong>المرئيات والسلاسل</strong>
            <small>{{ counts.videos ? `${toArDigits(counts.videos)} مقطعاً ودرساً مرئياً` : 'دروس وخطب مرئية' }}</small>
          </div>
        </RouterLink>

        <RouterLink to="/tools?tab=prayer" class="portal-card">
          <span class="p-ico"><i class="ti ti-compass"></i></span>
          <div class="p-txt">
            <strong>أدوات المسلم</strong>
            <small>مواقيت الصلاة · الأذكار · الزكاة</small>
          </div>
        </RouterLink>
      </div>
    </section>

    <StateView :loading="home.loading.value" :error="home.error.value" skeleton="page" @retry="home.reload">
      <!-- ٣. أحدث المنشورات والخواطر (تفتح في البوب أب مباشرة) -->
      <section v-if="latestPosts.length" class="section" aria-labelledby="posts-title">
        <div class="section-head">
          <h2 id="posts-title">أحدث الخواطر والمنشورات</h2>
          <RouterLink to="/posts">كل المنشورات ←</RouterLink>
        </div>
        <div class="posts-row">
          <a
            v-for="p in latestPosts"
            :key="p.id"
            :href="`/posts/${p.id}`"
            class="mini-post"
            @click.prevent="activePostId = p.id"
          >
            <div class="mp-meta">
              <span v-if="p.topic" class="pill">{{ p.topic.name }}</span>
              <span class="mp-date"><i class="ti ti-calendar"></i> {{ formatDate(p.date) }}</span>
            </div>
            <h3>{{ p.title }}</h3>
            <p v-if="p.excerpt">{{ p.excerpt }}</p>
            <span class="mp-more">اقرأ الآن <i class="ti ti-arrow-left"></i></span>
          </a>
        </div>
      </section>

      <!-- ٤. أحدث الصوتيات (تشغيل بضغطة واحدة) -->
      <section v-if="latestAudios.length" class="section" aria-labelledby="audios-title">
        <div class="section-head">
          <h2 id="audios-title">أحدث الصوتيات</h2>
          <RouterLink to="/audio">كل الصوتيات ←</RouterLink>
        </div>
        <div class="audio-list">
          <div v-for="a in latestAudios" :key="a.id" class="audio-row">
            <button
              type="button"
              class="play-dot"
              :class="{ on: player.track?.id === a.id && player.playing && !player.isLive }"
              :aria-label="`تشغيل ${a.title}`"
              @click="playAudioItem(a)"
            >
              <i class="ti" :class="player.track?.id === a.id && player.playing && !player.isLive ? 'ti-player-pause-filled' : 'ti-player-play-filled'"></i>
            </button>
            <RouterLink :to="`/audio/${a.id}`" class="ar-info">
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

      <!-- ٥. أحدث المرئيات -->
      <section v-if="latestVideos.length" class="section" aria-labelledby="videos-title">
        <div class="section-head">
          <h2 id="videos-title">أحدث المرئيات</h2>
          <RouterLink to="/videos">كل المرئيات ←</RouterLink>
        </div>
        <div class="videos-row">
          <RouterLink v-for="v in latestVideos" :key="v.id" :to="`/videos/${v.id}`" class="v-card">
            <VideoThumb :video="v" />
            <div class="v-body">
              <h3>{{ v.title }}</h3>
              <span>{{ formatDate(v.date) }}</span>
            </div>
          </RouterLink>
        </div>
      </section>

      <!-- ٦. مختارات من المكتبة الأزهرية والتراثية -->
      <section v-if="featuredBooks.length" class="section" aria-labelledby="books-title">
        <div class="section-head">
          <h2 id="books-title">من المكتبة الأزهرية والتراثية</h2>
          <RouterLink to="/books">تصفح المكتبة ←</RouterLink>
        </div>
        <div class="books-row">
          <RouterLink v-for="b in featuredBooks" :key="b.id" :to="`/books/${b.id}`" class="mini-book">
            <span class="pill">{{ b.category_name }}</span>
            <h3>{{ b.title }}</h3>
            <p>{{ b.author }} <span v-if="b.author_death">(ت {{ toArDigits(b.author_death) }} هـ)</span></p>
            <span class="mp-more">افتح الكتاب <i class="ti ti-arrow-left"></i></span>
          </RouterLink>
        </div>
      </section>

      <!-- ٧. السلاسل العلمية المختارة -->
      <section v-if="series.length" class="section" aria-labelledby="series-title">
        <div class="section-head">
          <h2 id="series-title">سلاسل علمية مختارة</h2>
          <RouterLink to="/lessons">كل السلاسل ←</RouterLink>
        </div>
        <div class="grid-cards series-row">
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
.home-page { gap: 28px; }

/* ١. البطاقة الترحيبية */
.welcome-hero {
  background: linear-gradient(135deg, var(--primary-soft), var(--card) 68%);
  border: 1px solid var(--border);
  border-radius: 24px;
  padding: 28px 30px;
  box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 22px;
}
.wh-top { display: flex; flex-direction: column; gap: 12px; max-width: 720px; }
.wh-badge {
  display: inline-flex; align-items: center; gap: 6px; align-self: flex-start;
  font-size: 13px; font-weight: 600; color: var(--primary);
  background: var(--card); border: 1px solid var(--border);
  padding: 4px 12px; border-radius: 999px;
}
.welcome-hero h1 { font-size: clamp(22px, 3vw, 30px); line-height: 1.4; margin: 0; color: var(--text); }
.wh-lead { font-size: 15.5px; line-height: 1.8; color: var(--text-2); margin: 0; }

.wh-search {
  display: flex; align-items: center; gap: 8px;
  height: 46px; padding: 0 6px 0 14px; border-radius: 999px;
  background: var(--card); border: 1px solid var(--border);
  max-width: 540px; margin-top: 4px;
}
.wh-search:focus-within { border-color: var(--primary); }
.wh-search .ti { color: var(--text-3); font-size: 19px; margin-inline-start: 6px; }
.wh-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14.5px; color: var(--text); }
.wh-search button {
  height: 34px; padding: 0 18px; border-radius: 999px;
  background: var(--primary); color: var(--on-primary); font-size: 13.5px; font-weight: 600;
}

.wh-acts { display: flex; flex-wrap: wrap; gap: 10px; margin-top: 2px; }
.btn {
  display: inline-flex; align-items: center; gap: 7px;
  height: 40px; padding: 0 18px; border-radius: 999px;
  font-size: 14px; font-weight: 600;
  transition: transform .12s ease, background .15s ease;
}
.btn:active { transform: scale(0.98); }
.btn-primary { background: var(--primary); color: var(--on-primary); }
.btn-soft { background: var(--card); color: var(--primary); border: 1px solid var(--border); }
.btn-soft.is-live { background: var(--primary-soft); border-color: var(--primary); }

.wh-stats {
  display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 10px;
  padding-top: 16px; border-top: 1px solid var(--border);
}
.stat-pill {
  display: flex; flex-direction: column; gap: 2px;
  padding: 10px 14px; border-radius: 14px;
  background: color-mix(in srgb, var(--card) 82%, transparent);
  border: 1px solid var(--border);
  transition: border-color .15s ease;
}
.stat-pill:hover { border-color: var(--primary); }
.stat-pill strong { font-size: 20px; font-weight: 700; color: var(--primary); }
.stat-pill span { font-size: 12.5px; color: var(--text-3); }

/* ١.٥ بطاقة يومك في بصائر */
.daily-card {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 20px;
  padding: 20px 22px;
  box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 16px;
}
.dc-head { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px; }
.dc-head h2 { font-size: 17px; display: inline-flex; align-items: center; gap: 7px; color: var(--text); margin: 0; }
.dc-head h2 .ti { color: var(--primary); font-size: 20px; }
.dc-links { display: flex; flex-wrap: wrap; gap: 8px; }
.dc-pill {
  display: inline-flex; align-items: center; gap: 6px;
  padding: 6px 12px; border-radius: 999px;
  background: var(--surface); border: 1px solid var(--border);
  font-size: 13px; font-weight: 500; color: var(--text-2);
  transition: border-color .15s ease, color .15s ease;
}
.dc-pill:hover { border-color: var(--primary); color: var(--primary); }
.dc-pill.accent { background: var(--primary-soft); border-color: transparent; color: var(--primary); }
.dc-quote {
  display: flex; align-items: center; justify-content: space-between; gap: 16px; flex-wrap: wrap;
  padding: 16px 18px; border-radius: 15px;
  background: var(--surface); border-inline-start: 4px solid var(--primary);
}
.dc-q-body { flex: 1; min-width: 220px; display: flex; flex-direction: column; gap: 4px; }
.dc-q-lbl { font-size: 11.5px; font-weight: 700; color: var(--primary); }
.dc-q-body h3 { font-size: 16px; margin: 0; color: var(--text); }
.dc-q-body p {
  font-size: 13.5px; color: var(--text-2); margin: 0; line-height: 1.75;
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.dc-q-acts { display: flex; flex-wrap: wrap; gap: 8px; flex-shrink: 0; }

/* ٢. خريطة الموقع (٦ بوابات) */
.portal-grid { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px; }
.portal-card {
  display: flex; align-items: center; gap: 12px;
  padding: 15px 16px; border-radius: 16px;
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  transition: transform .14s ease, border-color .15s ease, box-shadow .15s ease;
}
.portal-card:hover { transform: translateY(-2px); border-color: var(--primary); box-shadow: var(--shadow-md); }
.p-ico {
  width: 44px; height: 44px; border-radius: 13px; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-size: 21px;
}
.p-txt { display: flex; flex-direction: column; gap: 2px; min-width: 0; }
.p-txt strong { font-size: 15px; font-weight: 700; color: var(--text); }
.p-txt small { font-size: 12.5px; color: var(--text-3); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }

/* الأقسام المشتركة */
.section { display: flex; flex-direction: column; gap: 14px; }
.section-head { display: flex; align-items: center; justify-content: space-between; gap: 10px; }
.section-head h2 { font-size: 19px; margin: 0; color: var(--text); }
.section-head a { font-size: 13.5px; font-weight: 600; color: var(--primary); }
.pill {
  font-size: 11.5px; font-weight: 600; color: var(--primary);
  background: var(--primary-soft); padding: 2px 10px; border-radius: 999px; align-self: flex-start;
}

/* ٣. المنشورات */
.posts-row { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 14px; }
.mini-post {
  display: flex; flex-direction: column; gap: 10px;
  padding: 18px 20px; border-radius: 18px;
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  transition: transform .15s ease, border-color .15s ease;
}
.mini-post:hover { transform: translateY(-2px); border-color: var(--primary); }
.mp-meta { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.mp-date { font-size: 12px; color: var(--text-3); display: inline-flex; align-items: center; gap: 4px; }
.mini-post h3 {
  font-size: 16.5px; line-height: 1.5; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.mini-post p {
  font-size: 13.5px; line-height: 1.8; color: var(--text-2); margin: 0; flex: 1;
  display: -webkit-box; -webkit-line-clamp: 3; -webkit-box-orient: vertical; overflow: hidden;
}
.mp-more { display: inline-flex; align-items: center; gap: 4px; font-size: 13px; font-weight: 600; color: var(--primary); margin-top: auto; }

/* ٤. الصوتيات */
.audio-list {
  display: flex; flex-direction: column;
  background: var(--card); border: 1px solid var(--border); border-radius: 18px; overflow: hidden;
}
.audio-row {
  display: flex; align-items: center; gap: 12px;
  padding: 12px 16px; border-bottom: 1px solid var(--border);
  transition: background .15s ease;
}
.audio-row:last-child { border-bottom: 0; }
.audio-row:hover { background: var(--surface); }
.play-dot {
  width: 38px; height: 38px; border-radius: 50%; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-size: 16px;
  transition: background .15s ease, color .15s ease;
}
.play-dot.on, .play-dot:hover { background: var(--primary); color: var(--on-primary); }
.ar-info { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.ar-info strong { font-size: 14.5px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ar-info span { font-size: 12.5px; color: var(--text-3); }
.ar-dur { font-size: 12.5px; color: var(--text-3); flex-shrink: 0; }

/* ٥. المرئيات */
.videos-row { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 14px; }
.v-card {
  display: flex; flex-direction: column; gap: 10px;
  background: var(--card); border: 1px solid var(--border); border-radius: 16px;
  overflow: hidden; box-shadow: var(--shadow-sm);
  transition: transform .15s ease, border-color .15s ease;
}
.v-card:hover { transform: translateY(-2px); border-color: var(--primary); }
.v-body { padding: 0 14px 14px; display: flex; flex-direction: column; gap: 4px; }
.v-body h3 {
  font-size: 14.5px; line-height: 1.5; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.v-body span { font-size: 12px; color: var(--text-3); }

/* ٦. المكتبة التراثية */
.books-row { display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 14px; }
.mini-book {
  display: flex; flex-direction: column; gap: 8px;
  padding: 16px 18px; border-radius: 16px;
  background: var(--card); border: 1px solid var(--border);
  border-inline-start: 4px solid var(--primary);
  transition: transform .15s ease, border-color .15s ease;
}
.mini-book:hover { transform: translateY(-2px); border-color: var(--primary); }
.mini-book h3 {
  font-size: 15px; line-height: 1.5; margin: 0; color: var(--text);
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.mini-book p { font-size: 12.5px; color: var(--text-3); margin: 0; flex: 1; }

@media (max-width: 1024px) {
  .portal-grid { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .posts-row { grid-template-columns: 1fr; }
  .videos-row, .books-row { grid-template-columns: repeat(2, minmax(0, 1fr)); }
}
@media (max-width: 640px) {
  .welcome-hero { padding: 20px 18px; border-radius: 18px; }
  .wh-stats { grid-template-columns: repeat(2, minmax(0, 1fr)); }
  .portal-card { padding: 12px; }
  .videos-row, .books-row { grid-template-columns: 1fr; }
}
</style>
