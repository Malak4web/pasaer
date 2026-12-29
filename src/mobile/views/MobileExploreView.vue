<script setup>
import { computed } from 'vue'
import { useSiteStore } from '@/stores/site'
import { usePlayerStore } from '@/stores/player'
import { useSavedStore } from '@/stores/saved'
import { useReaderStore } from '@/stores/reader'
import { useStudyNotesStore } from '@/stores/studyNotes'
import { useVideoStore } from '@/stores/videos'
import { useQuranStore } from '@/stores/quran'
import { useThemeStore } from '@/stores/theme'
import { RADIO_STATIONS } from '@/data/muslimTools'
import { toArDigits } from '@/utils/format'
import BrandMark from '@/components/BrandMark.vue'

const store = useSiteStore()
const player = usePlayerStore()
const saved = useSavedStore()
const reader = useReaderStore()
const studyNotes = useStudyNotesStore()
const vs = useVideoStore()
const quran = useQuranStore()
const theme = useThemeStore()

const totalSaved = computed(
  () =>
    saved.posts.length +
    saved.audios.length +
    vs.saved.length +
    saved.books.length +
    (quran.bookmarks?.length || 0) +
    saved.notes.length
)

function toggleRadio() {
  if (player.isLive && player.playing) player.pause()
  else player.play(RADIO_STATIONS[0])
}
</script>

<template>
  <div class="m-screen m-explore">
    <!-- 1. App Companion Card -->
    <section class="me-hero">
      <div class="me-brand">
        <BrandMark class="me-mark" />
        <div class="me-info">
          <strong>{{ store.site.name || 'بصائر' }}</strong>
          <span>{{ store.site.speaker ? `الشيخ ${store.site.speaker}` : 'المنصة العلمية والدعوية' }}</span>
        </div>
      </div>

      <div class="me-stats">
        <RouterLink to="/saved" class="me-stat">
          <strong>{{ toArDigits(totalSaved) }}</strong>
          <span>في محفوظاتي</span>
        </RouterLink>
        <RouterLink to="/quran" class="me-stat">
          <strong>{{ quran.lastRead?.page ? `ص ${toArDigits(quran.lastRead.page)}` : 'ابدأ' }}</strong>
          <span>ورد المصحف</span>
        </RouterLink>
      </div>
    </section>

    <!-- 2. Live Quran Radio Quick Card -->
    <button type="button" class="me-radio" :class="{ live: player.isLive && player.playing }" @click="toggleRadio">
      <span class="mr-ico"><i class="ti ti-radio"></i></span>
      <span class="mr-txt">
        <strong>إذاعة القرآن الكريم من القاهرة</strong>
        <small>{{ player.isLive && player.playing ? 'بث مباشر يعمل الآن — اضغط للإيقاف' : 'بث مباشر على مدار الساعة' }}</small>
      </span>
      <span class="mr-play">
        <i class="ti" :class="player.isLive && player.playing ? 'ti-player-pause-filled' : 'ti-player-play-filled'"></i>
      </span>
    </button>

    <!-- 3. Bento Grid of App Modules -->
    <section class="me-sec">
      <div class="m-sec-head">
        <h2>أقسام التطبيق</h2>
      </div>
      <div class="me-bento">
        <RouterLink to="/books" class="bento-card indigo">
          <i class="ti ti-books"></i>
          <strong>المكتبة التراثية</strong>
          <small>كتب التراث والأزهر</small>
        </RouterLink>

        <RouterLink to="/notebook" class="bento-card emerald">
          <i class="ti ti-notebook"></i>
          <strong>دفتر طالب العلم</strong>
          <small>تدوين وربط بالكتب</small>
        </RouterLink>

        <RouterLink to="/lessons" class="bento-card slate">
          <i class="ti ti-stack-2"></i>
          <strong>الدروس والسلاسل</strong>
          <small>مسارات علمية مرتّبة</small>
        </RouterLink>

        <RouterLink to="/posts" class="bento-card clay">
          <i class="ti ti-notes"></i>
          <strong>المنشورات والخواطر</strong>
          <small>مقالات ووقفات دعوية</small>
        </RouterLink>

        <RouterLink to="/tools" class="bento-card teal">
          <i class="ti ti-compass"></i>
          <strong>أدوات المسلم</strong>
          <small>الصلاة، الأذكار، السبحة</small>
        </RouterLink>

        <RouterLink to="/saved" class="bento-card emerald">
          <i class="ti ti-bookmark"></i>
          <strong>محفوظاتي</strong>
          <small>{{ toArDigits(totalSaved) }} عنصر محفوظ</small>
        </RouterLink>

        <RouterLink to="/ask" class="bento-card gold">
          <i class="ti ti-message-question"></i>
          <strong>اسأل الشيخ</strong>
          <small>سؤال أو اقتراح موضوع</small>
        </RouterLink>
      </div>
    </section>

    <!-- 4. Reader Account (Register / Login) -->
    <section class="me-sec">
      <div class="m-sec-head">
        <h2>حسابي الشخصي</h2>
      </div>

      <div v-if="reader.isLoggedIn" class="me-acc-card">
        <RouterLink to="/account" class="mea-user">
          <span class="mea-avatar">{{ (reader.user.name || 'ق').slice(0, 1) }}</span>
          <div class="mea-txt">
            <strong>{{ reader.user.name }}</strong>
            <small v-if="reader.unreadReplies > 0" style="color:var(--primary);font-weight:700">
              لديك {{ toArDigits(reader.unreadReplies) }} رد جديد من الشيخ · اضغط لفتح حسابك
            </small>
            <small v-else dir="ltr" style="text-align:right">{{ reader.user.phone }} · {{ toArDigits(studyNotes.notes.length) }} ملاحظة</small>
          </div>
        </RouterLink>
        <button type="button" class="mea-logout" aria-label="تسجيل الخروج" @click="reader.logout(() => studyNotes.clearOnLogout())">
          <i class="ti ti-logout"></i>
        </button>
      </div>

      <div v-else class="me-auth-row">
        <button type="button" class="me-auth-btn primary" @click="reader.promptAuth(null, 'register')">
          <i class="ti ti-user-plus"></i>
          <span>إنشاء حساب</span>
        </button>
        <button type="button" class="me-auth-btn" @click="reader.promptAuth(null, 'login')">
          <i class="ti ti-login"></i>
          <span>تسجيل الدخول</span>
        </button>
      </div>
    </section>

    <!-- 5. Appearance Switcher -->
    <section class="me-sec">
      <div class="m-sec-head">
        <h2>المظهر</h2>
      </div>
      <div class="m-segmented" role="group" aria-label="اختيار المظهر">
        <button type="button" :class="{ on: theme.mode === 'system' }" @click="theme.setMode('system')">
          <i class="ti ti-device-mobile"></i> تلقائي
        </button>
        <button type="button" :class="{ on: theme.mode === 'light' }" @click="theme.setMode('light')">
          <i class="ti ti-sun"></i> نهاري
        </button>
        <button type="button" :class="{ on: theme.mode === 'dark' }" @click="theme.setMode('dark')">
          <i class="ti ti-moon"></i> ليلي
        </button>
      </div>
    </section>

    <!-- 6. External YouTube Channel -->
    <a
      v-if="store.site.youtubeChannelUrl"
      :href="store.site.youtubeChannelUrl"
      target="_blank"
      rel="noopener"
      class="me-yt"
    >
      <i class="ti ti-brand-youtube"></i>
      <span>القناة الرسمية على يوتيوب</span>
      <i class="ti ti-external-link" style="margin-inline-start: auto; opacity: 0.6"></i>
    </a>
  </div>
</template>

<style scoped>
.m-explore { gap: 18px; }

.me-hero {
  background: var(--m-card);
  border: 1px solid var(--m-border);
  border-radius: var(--m-radius-xl);
  padding: 18px;
  box-shadow: var(--m-shadow-sm);
  display: flex;
  flex-direction: column;
  gap: 14px;
}
.me-brand {
  display: flex;
  align-items: center;
  gap: 12px;
}
.me-mark { width: 44px; height: 44px; }
.me-info {
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.me-info strong { font-size: 18px; font-weight: 700; }
.me-info span { font-size: 13px; color: var(--text-3); }

.me-stats {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 10px;
}
.me-stat {
  display: flex;
  flex-direction: column;
  gap: 2px;
  padding: 12px 14px;
  border-radius: 14px;
  background: var(--m-surface);
}
.me-stat strong { font-size: 18px; color: var(--primary); }
.me-stat span { font-size: 12px; color: var(--text-2); }

.me-radio {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 14px;
  border-radius: var(--m-radius-lg);
  background: linear-gradient(135deg, var(--primary-soft), var(--m-card));
  border: 1px solid var(--primary);
  text-align: right;
}
.me-radio.live {
  background: var(--primary);
  color: var(--on-primary);
}
.mr-ico {
  width: 44px;
  height: 44px;
  border-radius: 14px;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 22px;
  flex-shrink: 0;
}
.me-radio.live .mr-ico {
  background: rgba(255, 255, 255, 0.2);
  color: #fff;
}
.mr-txt {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.mr-txt strong { font-size: 14.5px; }
.mr-txt small { font-size: 12px; opacity: 0.8; }
.mr-play {
  width: 38px;
  height: 38px;
  border-radius: 50%;
  background: var(--m-card);
  color: var(--primary);
  display: grid;
  place-items: center;
  font-size: 17px;
  flex-shrink: 0;
}

.me-sec {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.me-bento {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 10px;
}
.bento-card {
  display: flex;
  flex-direction: column;
  gap: 4px;
  padding: 16px 14px;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-sm);
  transition: transform 0.12s var(--m-ease-spring);
}
.bento-card:active { transform: scale(0.96); }
.bento-card .ti {
  width: 40px;
  height: 40px;
  border-radius: 12px;
  display: grid;
  place-items: center;
  font-size: 21px;
  margin-bottom: 6px;
}
.bento-card strong { font-size: 14.5px; font-weight: 700; color: var(--text); }
.bento-card small { font-size: 11.5px; color: var(--text-3); }

.bento-card.indigo .ti { background: #e4e7f7; color: #394989; }
.bento-card.slate .ti { background: #e6ecea; color: #365047; }
.bento-card.clay .ti { background: #f5e6e0; color: #8c4836; }
.bento-card.teal .ti { background: #dcf1f3; color: #0f6b78; }
.bento-card.emerald .ti { background: #dff2eb; color: #1f6450; }
.bento-card.gold .ti { background: #f3ecd9; color: #7d5f27; }

:root[data-theme="dark"] .bento-card.indigo .ti { background: #222742; color: #a7b4eb; }
:root[data-theme="dark"] .bento-card.slate .ti { background: #1f2e29; color: #9db8af; }
:root[data-theme="dark"] .bento-card.clay .ti { background: #36221c; color: #e2aa98; }
:root[data-theme="dark"] .bento-card.teal .ti { background: #143238; color: #7bd2de; }
:root[data-theme="dark"] .bento-card.emerald .ti { background: #19362c; color: #82cbb3; }
:root[data-theme="dark"] .bento-card.gold .ti { background: #332b19; color: #dfc282; }

.me-auth-row { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
.me-auth-btn {
  height: 44px;
  border-radius: 14px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  color: var(--text);
  font-size: 14px;
  font-weight: 700;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  box-shadow: var(--m-shadow-sm);
}
.me-auth-btn.primary {
  background: var(--primary);
  border-color: var(--primary);
  color: var(--on-primary);
}
.me-acc-card {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 12px 14px;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-sm);
}
.mea-user { flex: 1; min-width: 0; display: flex; align-items: center; gap: 10px; }
.mea-avatar {
  width: 40px; height: 40px; border-radius: 12px; flex-shrink: 0;
  background: var(--primary); color: var(--on-primary);
  display: grid; place-items: center; font-size: 17px; font-weight: 700;
}
.mea-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.mea-txt strong { font-size: 14.5px; color: var(--text); }
.mea-txt small { font-size: 12px; color: var(--text-3); }
.mea-logout {
  width: 38px; height: 38px; border-radius: 12px;
  background: var(--m-surface); color: var(--text-2);
  display: grid; place-items: center; font-size: 18px;
}

.me-yt {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 14px 16px;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
  font-size: 14px;
  font-weight: 600;
  color: var(--text);
}
.me-yt .ti-brand-youtube {
  font-size: 22px;
  color: #dc2626;
}
</style>
