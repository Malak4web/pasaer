<script setup>
import { ref, computed, onMounted, onBeforeUnmount } from 'vue'
import { useRoute } from 'vue-router'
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
import SpotlightSearch from './SpotlightSearch.vue'

const route = useRoute()
const store = useSiteStore()
const player = usePlayerStore()
const saved = useSavedStore()
const reader = useReaderStore()
const studyNotes = useStudyNotesStore()
const vs = useVideoStore()
const quran = useQuranStore()
const theme = useThemeStore()

const spotlightOpen = ref(false)

const totalSaved = computed(
  () =>
    saved.posts.length +
    saved.audios.length +
    vs.saved.length +
    saved.books.length +
    (quran.bookmarks?.length || 0) +
    saved.notes.length
)

const pageTitle = computed(() => route.meta?.title || store.site.name || 'بصائر')

function toggleCairoRadio() {
  if (player.isLive && player.playing) player.pause()
  else player.play(RADIO_STATIONS[0])
}

function onGlobalKey(e) {
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
    e.preventDefault()
    spotlightOpen.value = !spotlightOpen.value
  }
}

onMounted(() => window.addEventListener('keydown', onGlobalKey))
onBeforeUnmount(() => window.removeEventListener('keydown', onGlobalKey))
</script>

<template>
  <header class="topbar">
    <button type="button" class="spotlight-trigger" @click="spotlightOpen = true">
      <i class="ti ti-search" aria-hidden="true"></i>
      <span class="st-placeholder">ابحث في {{ store.site.name || 'بصائر' }} عن درس، صوتية، كتاب، أو موضوع…</span>
      <kbd class="st-kbd">Ctrl K</kbd>
    </button>

    <div class="d-actions">
      <button
        type="button"
        class="radio-pill"
        :class="{ live: player.isLive && player.playing }"
        :aria-label="player.isLive && player.playing ? 'إيقاف إذاعة القرآن' : 'تشغيل إذاعة القرآن الكريم'"
        @click="toggleCairoRadio"
      >
        <span v-if="player.isLive && player.playing" class="live-dot"></span>
        <i v-else class="ti ti-radio" aria-hidden="true"></i>
        <span>{{ player.isLive && player.playing ? 'بث مباشر · إيقاف' : 'إذاعة القرآن' }}</span>
      </button>

      <button
        type="button"
        class="icon-btn"
        :class="{ active: studyNotes.isOpen }"
        title="دفتر طالب العلم"
        aria-label="دفتر طالب العلم"
        @click="studyNotes.toggle()"
      >
        <i class="ti ti-notebook" aria-hidden="true"></i>
        <span v-if="studyNotes.notes.length > 0" class="cnt-badge">{{ toArDigits(studyNotes.notes.length) }}</span>
      </button>

      <RouterLink to="/saved" class="icon-btn" title="محفوظاتي" aria-label="محفوظاتي">
        <i class="ti ti-bookmark" aria-hidden="true"></i>
        <span v-if="totalSaved > 0" class="cnt-badge">{{ toArDigits(totalSaved) }}</span>
      </RouterLink>

      <RouterLink to="/account" class="icon-btn" :title="reader.isLoggedIn ? 'حسابي الشخصي' : 'تسجيل الدخول'" aria-label="حسابي الشخصي">
        <i class="ti ti-user-circle" aria-hidden="true"></i>
        <span v-if="reader.unreadReplies > 0" class="cnt-badge alert">{{ toArDigits(reader.unreadReplies) }}</span>
      </RouterLink>

      <button
        type="button"
        class="icon-btn"
        :title="theme.isDark ? 'الوضع النهاري' : 'الوضع الليلي'"
        :aria-label="theme.isDark ? 'التبديل للوضع النهاري' : 'التبديل للوضع الليلي'"
        @click="theme.toggle()"
      >
        <i class="ti" :class="theme.isDark ? 'ti-sun' : 'ti-moon'" aria-hidden="true"></i>
      </button>
    </div>

    <SpotlightSearch :open="spotlightOpen" @close="spotlightOpen = false" />
  </header>
</template>

<style scoped>
.topbar {
  position: sticky;
  top: 0;
  z-index: 15;
  background: color-mix(in srgb, var(--bg) 82%, transparent);
  backdrop-filter: saturate(1.7) blur(18px);
  -webkit-backdrop-filter: saturate(1.7) blur(18px);
  border-bottom: 1px solid var(--border);
  padding: 12px 32px;
  display: flex;
  align-items: center;
  gap: 16px;
}

.spotlight-trigger {
  flex: 1;
  min-width: 0;
  max-width: 500px;
  height: 42px;
  padding: 0 14px;
  border-radius: 14px;
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
  display: flex;
  align-items: center;
  gap: 10px;
  color: var(--text-3);
  font-size: 14px;
  text-align: right;
  transition: border-color 0.16s var(--ease), box-shadow 0.16s var(--ease);
}
.spotlight-trigger:hover {
  border-color: var(--primary);
  box-shadow: var(--shadow-md);
}
.spotlight-trigger .ti-search { font-size: 18px; color: var(--primary); }
.st-placeholder {
  flex: 1;
  min-width: 0;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.st-kbd {
  font-family: system-ui, sans-serif;
  font-size: 11px;
  font-weight: 600;
  padding: 2px 7px;
  border-radius: 6px;
  background: var(--surface);
  border: 1px solid var(--border);
  color: var(--text-3);
  direction: ltr;
}

.d-actions {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-inline-start: auto;
}

.radio-pill {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  height: 38px;
  padding: 0 14px;
  border-radius: 999px;
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
  font-size: 13px;
  font-weight: 600;
  color: var(--text-2);
  transition: border-color 0.15s ease, color 0.15s ease, background 0.15s ease;
}
.radio-pill:hover {
  border-color: var(--primary);
  color: var(--primary);
}
.radio-pill.live {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}
.live-dot {
  width: 7px;
  height: 7px;
  border-radius: 50%;
  background: #dc2626;
  animation: tbPulse 1.3s infinite;
}
@keyframes tbPulse { 0%, 100% { opacity: 1; } 50% { opacity: 0.3; } }

.icon-btn {
  position: relative;
  width: 38px;
  height: 38px;
  border-radius: 12px;
  display: grid;
  place-items: center;
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
  color: var(--text-2);
  font-size: 19px;
  transition: background 0.15s var(--ease), color 0.15s var(--ease), border-color 0.15s var(--ease);
}
.icon-btn:hover {
  background: var(--primary-soft);
  color: var(--primary);
  border-color: var(--primary);
}
.cnt-badge {
  position: absolute;
  top: -4px;
  inset-inline-end: -4px;
  min-width: 17px;
  height: 17px;
  padding: 0 4px;
  border-radius: 999px;
  background: var(--primary);
  color: var(--on-primary);
  font-size: 10px;
  font-weight: 700;
  display: grid;
  place-items: center;
}

.cnt-badge.alert {
  background: #dc2626;
  color: #ffffff;
}

@media (max-width: 900px) {
  .topbar { display: none; }
}
</style>
