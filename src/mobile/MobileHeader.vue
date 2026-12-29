<script setup>
import { computed } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { usePlayerStore } from '@/stores/player'
import { useThemeStore } from '@/stores/theme'
import { RADIO_STATIONS } from '@/data/muslimTools'

const route = useRoute()
const router = useRouter()
const player = usePlayerStore()
const theme = useThemeStore()

// Screens with their own custom native header or full-screen reader chrome
const HIDE_ON = new Set(['home', 'search', 'quran', 'quran-surah', 'book-reader'])
const visible = computed(() => !HIDE_ON.has(route.name))

// Root tab screens don't show a back button; inner/detail screens do
const ROOT_TABS = new Set(['audio', 'videos', 'explore'])
const showBack = computed(() => !ROOT_TABS.has(route.name))

const TITLE_MAP = {
  audio: 'الصوتيات',
  videos: 'المرئيات',
  explore: 'استكشف بصائر',
  posts: 'المنشورات والخواطر',
  lessons: 'الدروس والسلاسل',
  books: 'المكتبة التراثية',
  tools: 'أدوات المسلم',
  saved: 'محفوظاتي',
  notebook: 'دفتر طالب العلم',
  account: 'حسابي الشخصي',
  ask: 'اسأل الشيخ',
  about: 'عن الشيخ والمنصة',
  video: 'مشاهدة المقطع',
  'audio-item': 'تفاصيل الصوتية',
  lesson: 'قراءة الدرس',
  post: 'قراءة المنشور',
  series: 'السلسلة العلمية',
  topic: 'الموضوع',
  'not-found': 'الصفحة غير موجودة',
}

const title = computed(() => TITLE_MAP[route.name] || route.meta?.title || 'بصائر')

function goBack() {
  if (window.history.length > 1) router.back()
  else router.push('/')
}

function toggleRadio() {
  if (player.isLive && player.playing) player.pause()
  else player.play(RADIO_STATIONS[0])
}
</script>

<template>
  <header v-if="visible" class="m-topbar">
    <div class="mt-start">
      <button v-if="showBack" type="button" class="mt-btn back" aria-label="رجوع" @click="goBack">
        <i class="ti ti-arrow-right" aria-hidden="true"></i>
      </button>
      <span class="mt-title">{{ title }}</span>
    </div>

    <div class="mt-actions">
      <button
        type="button"
        class="mt-btn"
        :class="{ live: player.isLive && player.playing }"
        :aria-label="player.isLive && player.playing ? 'إيقاف إذاعة القرآن' : 'إذاعة القرآن مباشر'"
        @click="toggleRadio"
      >
        <i class="ti ti-radio" aria-hidden="true"></i>
        <span v-if="player.isLive && player.playing" class="mt-dot"></span>
      </button>

      <RouterLink to="/search" class="mt-btn" aria-label="بحث">
        <i class="ti ti-search" aria-hidden="true"></i>
      </RouterLink>

      <button
        type="button"
        class="mt-btn"
        :aria-label="theme.isDark ? 'الوضع النهاري' : 'الوضع الليلي'"
        @click="theme.toggle()"
      >
        <i class="ti" :class="theme.isDark ? 'ti-sun' : 'ti-moon'" aria-hidden="true"></i>
      </button>
    </div>
  </header>
</template>

<style scoped>
.m-topbar {
  position: sticky;
  top: 0;
  z-index: 30;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  min-height: calc(56px + env(safe-area-inset-top));
  padding: calc(8px + env(safe-area-inset-top)) 14px 8px;
  background: var(--m-glass);
  backdrop-filter: saturate(1.7) blur(18px);
  -webkit-backdrop-filter: saturate(1.7) blur(18px);
  border-bottom: 1px solid var(--m-border);
}

.mt-start {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
}

.mt-title {
  font-size: 19px;
  font-weight: 700;
  color: var(--text);
  margin: 0;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.mt-actions {
  display: flex;
  align-items: center;
  gap: 6px;
  flex-shrink: 0;
}

.mt-btn {
  position: relative;
  width: 38px;
  height: 38px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  color: var(--text);
  font-size: 19px;
  transition: transform 0.12s var(--m-ease-spring), background 0.15s ease;
}
.mt-btn:active {
  transform: scale(0.9);
}
.mt-btn.back {
  background: var(--m-surface);
  border-color: transparent;
}
.mt-btn.live {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}
.mt-dot {
  position: absolute;
  top: 7px;
  inset-inline-end: 7px;
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: #dc2626;
  box-shadow: 0 0 0 2px var(--m-card);
}
</style>
