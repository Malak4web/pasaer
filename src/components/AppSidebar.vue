<script setup>
import { computed } from 'vue'
import { useSiteStore } from '@/stores/site'
import { usePlayerStore } from '@/stores/player'
import { useQuranStore } from '@/stores/quran'
import { useSavedStore } from '@/stores/saved'
import { useReaderStore } from '@/stores/reader'
import { useStudyNotesStore } from '@/stores/studyNotes'
import { useVideoStore } from '@/stores/videos'
import { useThemeStore } from '@/stores/theme'
import { RADIO_STATIONS } from '@/data/muslimTools'
import { toArDigits } from '@/utils/format'
import { contentNav, dailyNav } from './nav'
import BrandMark from './BrandMark.vue'

const store = useSiteStore()
const player = usePlayerStore()
const quran = useQuranStore()
const saved = useSavedStore()
const reader = useReaderStore()
const studyNotes = useStudyNotesStore()
const vs = useVideoStore()
const theme = useThemeStore()

const site = computed(() => store.site)
const radioPlaying = computed(() => player.isLive && player.playing)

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
  if (radioPlaying.value) player.pause()
  else player.play(RADIO_STATIONS[0])
}
function logoutReader() {
  reader.logout(() => studyNotes.clearOnLogout())
}
</script>

<template>
  <aside class="sidebar" aria-label="القائمة الرئيسية">
    <RouterLink to="/" class="brand">
      <BrandMark class="brand-mark" />
      <div class="brand-txt">
        <strong>{{ site.name }}</strong>
        <small v-if="site.speaker">الشيخ {{ site.speaker }}</small>
      </div>
    </RouterLink>

    <!-- Live Radio Mini Card -->
    <button type="button" class="sb-radio" :class="{ live: radioPlaying }" @click="toggleRadio">
      <span class="sbr-ico">
        <span v-if="radioPlaying" class="sb-eq" aria-hidden="true"><i></i><i></i><i></i></span>
        <i v-else class="ti ti-radio" aria-hidden="true"></i>
      </span>
      <span class="sbr-txt">
        <strong>إذاعة القرآن</strong>
        <small>{{ radioPlaying ? 'بث مباشر الآن' : 'القاهرة · مباشر' }}</small>
      </span>
      <i class="ti sbr-act" :class="radioPlaying ? 'ti-player-pause' : 'ti-player-play'" aria-hidden="true"></i>
    </button>

    <div class="group">
      <span class="group-label">المكتبة</span>
      <nav class="nav">
        <RouterLink
          v-for="item in contentNav"
          :key="item.to"
          :to="item.to"
          class="nav-item"
          :exact-active-class="item.exact ? 'active' : ''"
          :active-class="item.exact ? '' : 'active'"
        >
          <i class="ti" :class="item.icon" aria-hidden="true"></i>
          <span class="ni-lbl">{{ item.label }}</span>
        </RouterLink>
      </nav>
    </div>

    <div class="group">
      <span class="group-label">زاد المسلم اليومي</span>
      <nav class="nav">
        <RouterLink
          v-for="item in dailyNav"
          :key="item.to"
          :to="item.to"
          class="nav-item"
          active-class="active"
        >
          <i class="ti" :class="item.icon" aria-hidden="true"></i>
          <span class="ni-lbl">{{ item.label }}</span>
          <span v-if="item.to === '/quran' && quran.lastRead?.page" class="ni-badge">
            ص {{ toArDigits(quran.lastRead.page) }}
          </span>
          <span v-else-if="item.to === '/notebook'" class="ni-badge">
            {{ reader.isLoggedIn ? toArDigits(studyNotes.notes.length) : 'دخول' }}
          </span>
          <span v-else-if="item.to === '/saved' && totalSaved > 0" class="ni-badge">
            {{ toArDigits(totalSaved) }}
          </span>
          <span v-else-if="item.to === '/ask' && reader.unreadReplies > 0" class="ni-badge alert">
            {{ toArDigits(reader.unreadReplies) }} رد
          </span>
        </RouterLink>
      </nav>
    </div>

    <!-- حساب طالب العلم (تسجيل / تسجيل دخول) -->
    <div class="group">
      <span class="group-label">حسابي الشخصي</span>

      <div v-if="reader.isLoggedIn" class="sb-account">
        <RouterLink to="/account" class="sba-user">
          <span class="sba-avatar">
            {{ (reader.user.name || 'ق').slice(0, 1) }}
            <i v-if="reader.unreadReplies > 0" class="sba-dot" aria-hidden="true"></i>
          </span>
          <span class="sba-info">
            <strong>{{ reader.user.name }}</strong>
            <small v-if="reader.unreadReplies > 0" class="sba-reply-hint">لديك {{ toArDigits(reader.unreadReplies) }} رد جديد من الشيخ</small>
            <small v-else dir="ltr">{{ reader.user.phone }}</small>
          </span>
        </RouterLink>
        <button type="button" class="sba-logout" title="تسجيل الخروج" aria-label="تسجيل الخروج" @click="logoutReader">
          <i class="ti ti-logout"></i>
        </button>
      </div>

      <div v-else class="sb-auth-box">
        <button type="button" class="sba-btn primary" @click="reader.promptAuth(null, 'register')">
          <i class="ti ti-user-plus" aria-hidden="true"></i>
          <span>إنشاء حساب جديد</span>
        </button>
        <button type="button" class="sba-btn" @click="reader.promptAuth(null, 'login')">
          <i class="ti ti-login" aria-hidden="true"></i>
          <span>تسجيل الدخول</span>
        </button>
      </div>
    </div>

    <div class="foot">
      <div class="theme-seg" role="group" aria-label="اختيار المظهر">
        <button type="button" :class="{ on: theme.mode === 'system' }" title="تلقائي" @click="theme.setMode('system')">
          <i class="ti ti-device-desktop"></i>
        </button>
        <button type="button" :class="{ on: theme.mode === 'light' }" title="الوضع النهاري" @click="theme.setMode('light')">
          <i class="ti ti-sun"></i>
        </button>
        <button type="button" :class="{ on: theme.mode === 'dark' }" title="الوضع الليلي" @click="theme.setMode('dark')">
          <i class="ti ti-moon"></i>
        </button>
      </div>

      <p v-if="site.verse?.text" class="verse">﴿{{ site.verse.text }}﴾</p>

      <a v-if="site.youtubeChannelUrl" :href="site.youtubeChannelUrl" target="_blank" rel="noopener" class="yt">
        <i class="ti ti-brand-youtube" aria-hidden="true"></i>
        <span>القناة على يوتيوب</span>
        <i class="ti ti-external-link yt-ext" aria-hidden="true"></i>
      </a>
    </div>
  </aside>
</template>

<style scoped>
.sidebar {
  position: fixed;
  inset-block: 0;
  inset-inline-start: 0;
  width: var(--sidebar-w);
  background: var(--card);
  border-inline-end: 1px solid var(--border);
  padding: 18px 14px 16px;
  display: flex;
  flex-direction: column;
  gap: 16px;
  overflow-y: auto;
  scrollbar-width: thin;
  z-index: 20;
}

.brand {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 4px 6px;
}
.brand-mark { width: 38px; height: 38px; flex-shrink: 0; }
.brand-txt {
  display: flex;
  flex-direction: column;
  line-height: 1.25;
  min-width: 0;
}
.brand-txt strong {
  font-size: 20px;
  font-weight: 700;
  color: var(--primary);
}
.brand-txt small {
  font-size: 11.5px;
  color: var(--text-3);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

/* Live Radio Mini Card */
.sb-radio {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 10px 11px;
  border-radius: 14px;
  background: linear-gradient(135deg, var(--primary-soft), var(--surface));
  border: 1px solid var(--border);
  text-align: right;
  transition: transform 0.14s var(--ease), border-color 0.16s ease, background 0.16s ease;
}
.sb-radio:hover {
  border-color: var(--primary);
  transform: translateY(-1px);
}
.sb-radio.live {
  background: linear-gradient(135deg, #1d5443, #26604f);
  border-color: transparent;
  color: #ffffff;
  box-shadow: 0 8px 20px rgba(38, 96, 79, 0.25);
}
.sbr-ico {
  width: 34px;
  height: 34px;
  border-radius: 10px;
  flex-shrink: 0;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 17px;
}
.sb-radio.live .sbr-ico {
  background: rgba(255, 255, 255, 0.18);
  color: #ffffff;
}
.sbr-txt {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  line-height: 1.3;
}
.sbr-txt strong { font-size: 13px; font-weight: 700; }
.sbr-txt small { font-size: 11px; opacity: 0.78; }
.sbr-act { font-size: 15px; opacity: 0.85; }

.sb-eq { display: inline-flex; align-items: flex-end; gap: 2px; height: 12px; }
.sb-eq i {
  display: block; width: 2.5px; border-radius: 2px; background: currentColor;
  animation: sbEq 0.75s ease-in-out infinite alternate;
}
.sb-eq i:nth-child(1) { height: 5px; animation-delay: 0s; }
.sb-eq i:nth-child(2) { height: 12px; animation-delay: 0.18s; }
.sb-eq i:nth-child(3) { height: 8px; animation-delay: 0.36s; }
@keyframes sbEq { from { transform: scaleY(0.32); } to { transform: scaleY(1); } }

.nav, .group { display: flex; flex-direction: column; gap: 2px; }
.nav-item {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 9px 11px;
  border-radius: 12px;
  font-size: 14px;
  font-weight: 500;
  color: var(--text-2);
  transition: background 0.15s var(--ease), color 0.15s var(--ease), transform 0.12s var(--ease);
}
.nav-item .ti { font-size: 19px; flex-shrink: 0; }
.ni-lbl { flex: 1; min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ni-badge {
  font-size: 11px;
  font-weight: 700;
  padding: 1px 7px;
  border-radius: 999px;
  background: var(--primary-soft);
  color: var(--primary);
  flex-shrink: 0;
}
.nav-item:hover { background: var(--surface); color: var(--text); }
.nav-item.active {
  background: var(--primary);
  color: var(--on-primary);
  font-weight: 600;
  box-shadow: 0 4px 14px rgba(38, 96, 79, 0.22);
}
.nav-item.active .ni-badge {
  background: rgba(255, 255, 255, 0.22);
  color: #ffffff;
}
.nav-item.small { font-size: 13px; font-weight: 400; padding: 7px 11px; }
.nav-item.small .ti { font-size: 16px; opacity: 0.85; }

.group-label {
  font-size: 11px;
  font-weight: 700;
  letter-spacing: 0.02em;
  color: var(--text-3);
  padding: 0 11px 5px;
}

.sb-auth-box {
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 2px 4px;
}
.sba-btn {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  height: 38px;
  padding: 0 12px;
  border-radius: 12px;
  background: var(--surface);
  border: 1px solid var(--border);
  color: var(--text);
  font-size: 13.5px;
  font-weight: 600;
  transition: background 0.15s ease, border-color 0.15s ease, color 0.15s ease;
}
.sba-btn:hover { border-color: var(--primary); color: var(--primary); background: var(--primary-soft); }
.sba-btn.primary {
  background: var(--primary);
  border-color: var(--primary);
  color: var(--on-primary);
  box-shadow: 0 4px 12px rgba(38, 96, 79, 0.2);
}
.sba-btn.primary:hover { background: var(--primary-hover); color: var(--on-primary); }

.sb-account {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 9px 10px;
  border-radius: 14px;
  background: var(--surface);
  border: 1px solid var(--border);
}
.sba-user {
  flex: 1;
  min-width: 0;
  display: flex;
  align-items: center;
  gap: 9px;
}
.ni-badge.alert {
  background: #dc2626;
  color: #ffffff;
}
.sba-avatar {
  position: relative;
  width: 34px;
  height: 34px;
  border-radius: 10px;
  flex-shrink: 0;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 15px;
  font-weight: 700;
}
.sba-info {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  line-height: 1.3;
}
.sba-info strong { font-size: 13px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.sba-info small { font-size: 11px; color: var(--text-3); text-align: right; }
.sba-info small.sba-reply-hint { color: var(--primary); font-weight: 700; }
.sba-dot {
  position: absolute;
  top: -3px;
  inset-inline-end: -3px;
  width: 10px;
  height: 10px;
  border-radius: 50%;
  background: #dc2626;
  border: 2px solid var(--surface);
}
.sba-logout {
  width: 32px;
  height: 32px;
  border-radius: 10px;
  flex-shrink: 0;
  color: var(--text-3);
  display: grid;
  place-items: center;
  font-size: 17px;
}
.sba-logout:hover { background: var(--danger-bg); color: var(--danger-text); }

.foot {
  margin-top: auto;
  padding: 14px 4px 0;
  border-top: 1px solid var(--border);
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.theme-seg {
  display: grid;
  grid-template-columns: repeat(3, 1fr);
  padding: 3px;
  border-radius: 11px;
  background: var(--surface);
  border: 1px solid var(--border);
  gap: 2px;
}
.theme-seg button {
  height: 30px;
  border-radius: 8px;
  display: grid;
  place-items: center;
  font-size: 16px;
  color: var(--text-3);
  transition: background 0.16s ease, color 0.16s ease, box-shadow 0.16s ease;
}
.theme-seg button.on {
  background: var(--card);
  color: var(--primary);
  box-shadow: var(--shadow-sm);
}

.verse {
  font-family: var(--font-quote);
  font-size: 16px;
  color: var(--text-2);
  line-height: 1.75;
  padding: 0 6px;
}
.yt {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 10px;
  border-radius: 11px;
  background: var(--surface);
  font-size: 12.5px;
  font-weight: 600;
  color: var(--text-2);
  transition: background 0.15s ease, color 0.15s ease;
}
.yt:hover { background: var(--surface-2); color: var(--text); }
.yt .ti-brand-youtube { font-size: 18px; color: #dc2626; }
.yt-ext { margin-inline-start: auto; font-size: 14px; opacity: 0.6; }

@media (max-width: 900px) {
  .sidebar { display: none; }
}
</style>
