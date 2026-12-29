<script setup>
import { ref, computed, watch } from 'vue'
import { usePlayerStore } from '@/stores/player'
import { useSavedStore } from '@/stores/saved'
import { useSiteStore } from '@/stores/site'
import { clock, toArDigits } from '@/utils/format'

const p = usePlayerStore()
const saved = useSavedStore()
const site = useSiteStore()

const pct = computed(() => (p.duration ? (p.position / p.duration) * 100 : 0))
const sub = computed(() => p.track?.series?.title || site.site.speaker || site.site.name)
const rateLabel = computed(() => `${toArDigits(p.rate)}×`)
const isSaved = computed(() => (p.track && !p.isLive ? saved.isAudioSaved(p.track.id) : false))

const showSleep = ref(false)
const showQueue = ref(false)

const SLEEP_OPTIONS = [
  { val: null, label: 'إيقاف' },
  { val: 15, label: '١٥ د' },
  { val: 30, label: '٣٠ د' },
  { val: 45, label: '٤٥ د' },
  { val: 60, label: 'ساعة' },
  { val: 'end', label: 'نهاية المقطع' },
]

const sleepBadge = computed(() => {
  if (!p.sleepMode) return ''
  if (p.sleepMode === 'end') return 'نهاية المقطع'
  return clock(p.sleepRemaining)
})

function onSeek(e) {
  p.seek(Number(e.target.value))
}

function closePlayer() {
  p.pause()
  p.expanded = false
  showSleep.value = false
  showQueue.value = false
  p.track = null
}

function toggleSaveCurrent() {
  if (!p.track || p.isLive) return
  saved.toggleAudio(p.track)
}

function playFromQueue(item) {
  p.play(item, p.queue)
  showQueue.value = false
}

// Media Session lock-screen controls
watch(
  () => p.track,
  (t) => {
    if (!t || !('mediaSession' in navigator)) return
    navigator.mediaSession.metadata = new MediaMetadata({
      title: t.title,
      artist: sub.value,
      album: site.site.name,
    })
    const ms = navigator.mediaSession
    ms.setActionHandler('play', p.resume)
    ms.setActionHandler('pause', p.pause)
    ms.setActionHandler('previoustrack', p.prev)
    ms.setActionHandler('nexttrack', p.next)
    ms.setActionHandler('seekbackward', () => p.skip(-15))
    ms.setActionHandler('seekforward', () => p.skip(15))
  }
)
</script>

<template>
  <!-- 1. Floating Mini-Player Pill (above bottom tab bar) -->
  <Transition name="m-sheet-up">
    <section
      v-if="p.track && !p.expanded"
      class="m-mini-player"
      aria-label="المشغّل المصغّر"
    >
      <div v-if="!p.isLive" class="mmp-progress">
        <span :style="{ width: pct + '%' }"></span>
      </div>

      <div class="mmp-row">
        <button type="button" class="mmp-info" @click="p.expanded = true">
          <span class="mmp-art" :class="{ on: p.playing }">
            <span v-if="p.playing" class="m-eq" aria-hidden="true"><i></i><i></i><i></i></span>
            <i v-else class="ti" :class="p.isLive ? 'ti-radio' : 'ti-headphones'"></i>
          </span>
          <span class="mmp-txt">
            <strong>{{ p.track.title }}</strong>
            <small>
              <span v-if="p.loading" class="mmp-loading">جاري التحميل…</span>
              <span v-else-if="p.isLive" class="mmp-live"><i class="dot"></i> مباشر</span>
              {{ p.isLive ? (p.track.subtitle || 'إذاعة القرآن الكريم') : sub }}
            </small>
          </span>
        </button>

        <div class="mmp-btns">
          <button
            type="button"
            class="mmp-play"
            :aria-label="p.loading ? 'جاري التحميل' : (p.playing ? 'إيقاف مؤقت' : 'تشغيل')"
            @click="p.toggle"
          >
            <span v-if="p.loading" class="m-play-spinner sm" aria-hidden="true"></span>
            <i v-else class="ti" :class="p.playing ? 'ti-player-pause' : 'ti-player-play'"></i>
          </button>
          <button type="button" class="mmp-close" aria-label="إغلاق المشغّل" @click="closePlayer">
            <i class="ti ti-x"></i>
          </button>
        </div>
      </div>
    </section>
  </Transition>

  <!-- 2. Full-Screen Native Now-Playing Sheet -->
  <Transition name="m-sheet-up">
    <section v-if="p.track && p.expanded" class="m-full-player" aria-label="المشغّل الكامل">
      <div class="mfp-glow" :class="{ on: p.playing }" aria-hidden="true"></div>

      <header class="mfp-top">
        <button type="button" class="mfp-icon" aria-label="تصغير" @click="p.expanded = false">
          <i class="ti ti-chevron-down"></i>
        </button>
        <div class="mfp-eyebrow">
          <span v-if="p.loading" class="mmp-loading">جاري تحميل الصوت…</span>
          <span v-else-if="p.isLive" class="mmp-live"><i class="dot"></i> بث مباشر</span>
          <span v-else>جاري التشغيل</span>
        </div>
        <button type="button" class="mfp-icon" aria-label="إغلاق" @click="closePlayer">
          <i class="ti ti-x"></i>
        </button>
      </header>

      <!-- Queue View OR Main Player View -->
      <div v-if="showQueue && p.queue.length > 1" class="mfp-queue">
        <div class="mfp-q-head">
          <h3>قائمة التشغيل ({{ toArDigits(p.queue.length) }})</h3>
          <button type="button" class="mfp-q-back" @click="showQueue = false">رجوع للمشغّل</button>
        </div>
        <div class="mfp-q-list">
          <button
            v-for="item in p.queue"
            :key="item.id"
            type="button"
            class="mfp-q-item"
            :class="{ active: p.track?.id === item.id }"
            @click="playFromQueue(item)"
          >
            <span class="mfp-q-ico">
              <span v-if="p.track?.id === item.id && p.playing" class="m-eq"><i></i><i></i><i></i></span>
              <i v-else class="ti ti-headphones"></i>
            </span>
            <span class="mfp-q-txt">
              <strong>{{ item.title }}</strong>
              <small v-if="item.duration">{{ clock(item.duration) }}</small>
            </span>
          </button>
        </div>
      </div>

      <div v-else class="mfp-body">
        <div class="mfp-artwork" :class="{ playing: p.playing }" aria-hidden="true">
          <i class="ti" :class="p.isLive ? 'ti-radio' : 'ti-headphones'"></i>
          <div v-if="p.playing" class="mfp-rings"></div>
        </div>

        <div class="mfp-meta">
          <div class="mfp-titles">
            <h2>{{ p.track.title }}</h2>
            <p>{{ p.isLive ? (p.track.subtitle || 'إذاعة القرآن الكريم') : sub }}</p>
          </div>
          <button
            v-if="!p.isLive"
            type="button"
            class="mfp-save"
            :class="{ on: isSaved }"
            :aria-label="isSaved ? 'إزالة من المحفوظات' : 'حفظ'"
            @click="toggleSaveCurrent"
          >
            <i class="ti" :class="isSaved ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
          </button>
        </div>

        <div v-if="!p.isLive" class="mfp-scrubber">
          <input
            type="range"
            min="0"
            :max="p.duration || 0"
            step="1"
            :value="p.position"
            :style="{ '--pct': pct + '%' }"
            aria-label="موضع التشغيل"
            @input="onSeek"
          />
          <div class="mfp-times">
            <span>{{ clock(p.position) }}</span>
            <span>-{{ clock(Math.max(0, (p.duration || 0) - p.position)) }}</span>
          </div>
        </div>

        <div class="mfp-controls">
          <button v-if="!p.isLive" type="button" class="mfp-ctl" aria-label="السابق" @click="p.prev">
            <i class="ti ti-player-skip-forward"></i>
          </button>
          <button v-if="!p.isLive" type="button" class="mfp-ctl" aria-label="ترجيع ١٥ ثانية" @click="p.skip(-15)">
            <i class="ti ti-rewind-backward-15"></i>
          </button>
          <button type="button" class="mfp-play-main" :aria-label="p.loading ? 'جاري التحميل' : (p.playing ? 'إيقاف مؤقت' : 'تشغيل')" @click="p.toggle">
            <span v-if="p.loading" class="m-play-spinner" aria-hidden="true"></span>
            <i v-else class="ti" :class="p.playing ? 'ti-player-pause' : 'ti-player-play'"></i>
          </button>
          <button v-if="!p.isLive" type="button" class="mfp-ctl" aria-label="تقديم ١٥ ثانية" @click="p.skip(15)">
            <i class="ti ti-rewind-forward-15"></i>
          </button>
          <button v-if="!p.isLive" type="button" class="mfp-ctl" aria-label="التالي" @click="p.next">
            <i class="ti ti-player-skip-back"></i>
          </button>
        </div>

        <!-- Inline Sleep Timer Pills -->
        <div v-if="showSleep" class="mfp-sleep-bar">
          <button
            v-for="opt in SLEEP_OPTIONS.filter((o) => !(p.isLive && o.val === 'end'))"
            :key="String(opt.val)"
            type="button"
            class="mfp-sleep-chip"
            :class="{ on: p.sleepMode === opt.val }"
            @click="p.setSleepTimer(opt.val); showSleep = false"
          >
            {{ opt.label }}
          </button>
        </div>

        <!-- Bottom Action Dock -->
        <div class="mfp-dock">
          <button v-if="!p.isLive" type="button" class="mfp-dock-btn" @click="p.cycleRate">
            <i class="ti ti-gauge"></i>
            <span>{{ rateLabel }}</span>
          </button>

          <button
            type="button"
            class="mfp-dock-btn"
            :class="{ on: !!p.sleepMode || showSleep }"
            @click="showSleep = !showSleep"
          >
            <i class="ti ti-moon-stars"></i>
            <span>{{ p.sleepMode ? sleepBadge : 'مؤقت' }}</span>
          </button>

          <button
            v-if="!p.isLive && p.queue.length > 1"
            type="button"
            class="mfp-dock-btn"
            @click="showQueue = true"
          >
            <i class="ti ti-playlist"></i>
            <span>القائمة</span>
          </button>

          <RouterLink
            :to="p.isLive ? '/tools?tab=radio' : `/audio/${p.track.id}`"
            class="mfp-dock-btn"
            @click="p.expanded = false"
          >
            <i class="ti ti-list-details"></i>
            <span>{{ p.isLive ? 'المحطات' : 'التفاصيل' }}</span>
          </RouterLink>
        </div>
      </div>
    </section>
  </Transition>
</template>

<style scoped>
/* Mini-player floating pill */
.m-mini-player {
  position: fixed;
  inset-inline: 12px;
  bottom: calc(var(--m-nav-h) + var(--m-nav-gap) + env(safe-area-inset-bottom) + 8px);
  z-index: 38;
  height: var(--m-player-h);
  border-radius: 18px;
  background: var(--m-glass-strong);
  backdrop-filter: saturate(1.8) blur(18px);
  -webkit-backdrop-filter: saturate(1.8) blur(18px);
  border: 1px solid var(--m-border);
  box-shadow: var(--m-shadow-float);
  overflow: hidden;
  display: flex;
  flex-direction: column;
}

.mmp-progress {
  height: 3px;
  background: var(--m-surface);
  width: 100%;
}
.mmp-progress span {
  display: block;
  height: 100%;
  background: var(--primary);
  transition: width 0.25s linear;
}

.mmp-row {
  flex: 1;
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 0 10px;
  min-width: 0;
}

.mmp-info {
  flex: 1;
  min-width: 0;
  display: flex;
  align-items: center;
  gap: 10px;
  text-align: right;
}

.mmp-art {
  width: 40px;
  height: 40px;
  border-radius: 12px;
  flex-shrink: 0;
  display: grid;
  place-items: center;
  background: var(--primary-soft);
  color: var(--primary);
  font-size: 19px;
}
.mmp-art.on {
  background: var(--primary);
  color: var(--on-primary);
}

.mmp-txt {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 1px;
}
.mmp-txt strong {
  font-size: 13.5px;
  font-weight: 700;
  color: var(--text);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.mmp-txt small {
  font-size: 11.5px;
  color: var(--text-3);
  display: flex;
  align-items: center;
  gap: 5px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

.mmp-live {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  padding: 1px 7px;
  border-radius: 999px;
  background: var(--danger-bg);
  color: var(--danger-text);
  font-size: 10.5px;
  font-weight: 700;
}
.mmp-live .dot {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: #dc2626;
  animation: mmpPulse 1.3s infinite;
}
@keyframes mmpPulse { 0%, 100% { opacity: 1; } 50% { opacity: 0.3; } }

.mmp-btns {
  display: flex;
  align-items: center;
  gap: 4px;
}
.mmp-play {
  width: 40px;
  height: 40px;
  border-radius: 50%;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 18px;
}
.mmp-play:active { transform: scale(0.92); }
.mmp-close {
  width: 34px;
  height: 34px;
  border-radius: 50%;
  color: var(--text-3);
  display: grid;
  place-items: center;
  font-size: 18px;
}

/* Full-screen Now-Playing Sheet */
.m-full-player {
  position: fixed;
  inset: 0;
  z-index: 100;
  background: var(--m-bg);
  display: flex;
  flex-direction: column;
  padding: calc(12px + env(safe-area-inset-top)) 20px calc(22px + env(safe-area-inset-bottom));
  overflow: hidden;
}

.mfp-glow {
  position: absolute;
  top: -120px;
  inset-inline: -60px;
  height: 380px;
  background: radial-gradient(circle at 50% 35%, color-mix(in srgb, var(--primary) 28%, transparent), transparent 70%);
  pointer-events: none;
  opacity: 0.7;
  transition: opacity 0.4s ease;
}
.mfp-glow.on { opacity: 1; }

.mfp-top {
  position: relative;
  display: flex;
  align-items: center;
  justify-content: space-between;
  z-index: 1;
}
.mfp-icon {
  width: 42px;
  height: 42px;
  border-radius: 50%;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  display: grid;
  place-items: center;
  font-size: 21px;
  color: var(--text);
}
.mfp-eyebrow {
  font-size: 13px;
  font-weight: 700;
  color: var(--text-2);
}

.mfp-body {
  position: relative;
  z-index: 1;
  flex: 1;
  display: flex;
  flex-direction: column;
  justify-content: space-evenly;
  align-items: center;
  gap: 18px;
  max-width: 400px;
  width: 100%;
  margin: 0 auto;
}

.mfp-artwork {
  position: relative;
  width: 180px;
  height: 180px;
  border-radius: 36px;
  background: linear-gradient(145deg, var(--primary), var(--primary-hover));
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 74px;
  box-shadow: 0 22px 48px rgba(38, 96, 79, 0.3);
  transition: transform 0.35s var(--m-ease-spring);
}
.mfp-artwork.playing {
  transform: scale(1.04);
}

.mfp-meta {
  width: 100%;
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 12px;
}
.mfp-titles {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.mfp-titles h2 {
  font-size: 20px;
  font-weight: 700;
  line-height: 1.4;
  margin: 0;
  color: var(--text);
}
.mfp-titles p {
  font-size: 14px;
  color: var(--text-2);
  margin: 0;
}
.mfp-save {
  width: 42px;
  height: 42px;
  border-radius: 50%;
  flex-shrink: 0;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  color: var(--text-2);
  display: grid;
  place-items: center;
  font-size: 20px;
}
.mfp-save.on {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}

.mfp-scrubber {
  width: 100%;
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.mfp-scrubber input {
  width: 100%;
  height: 26px;
  margin: 0;
  background: transparent;
  -webkit-appearance: none;
  appearance: none;
}
.mfp-scrubber input::-webkit-slider-runnable-track {
  height: 6px;
  border-radius: 999px;
  background: linear-gradient(to left, var(--primary) var(--pct), var(--m-surface) var(--pct));
}
.mfp-scrubber input::-webkit-slider-thumb {
  -webkit-appearance: none;
  width: 18px;
  height: 18px;
  margin-top: -6px;
  border-radius: 50%;
  background: var(--primary);
  box-shadow: 0 2px 8px rgba(0, 0, 0, 0.2);
}
.mfp-times {
  display: flex;
  justify-content: space-between;
  font-size: 12.5px;
  color: var(--text-3);
  font-variant-numeric: tabular-nums;
}

.mfp-controls {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 12px;
  width: 100%;
}
.mfp-ctl {
  width: 48px;
  height: 48px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  font-size: 25px;
  color: var(--text);
}
.mfp-ctl:active { background: var(--m-surface); transform: scale(0.92); }
.mfp-play-main {
  width: 72px;
  height: 72px;
  border-radius: 50%;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 30px;
  box-shadow: 0 12px 28px rgba(38, 96, 79, 0.34);
  transition: transform 0.14s var(--m-ease-spring);
}
.mfp-play-main:active { transform: scale(0.92); }

.mfp-sleep-bar {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 6px;
  width: 100%;
}
.mfp-sleep-chip {
  height: 32px;
  padding: 0 12px;
  border-radius: 999px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  font-size: 12.5px;
  color: var(--text-2);
}
.mfp-sleep-chip.on {
  background: var(--primary);
  border-color: var(--primary);
  color: var(--on-primary);
  font-weight: 600;
}

.mfp-dock {
  width: 100%;
  display: flex;
  align-items: center;
  justify-content: space-around;
  padding: 10px 8px;
  border-radius: 20px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
}
.mfp-dock-btn {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 3px;
  padding: 4px 10px;
  border-radius: 12px;
  color: var(--text-2);
  font-size: 11.5px;
  font-weight: 600;
}
.mfp-dock-btn .ti { font-size: 20px; }
.mfp-dock-btn.on { color: var(--primary); }

/* Queue Drawer inside Full Player */
.mfp-queue {
  position: relative;
  z-index: 1;
  flex: 1;
  display: flex;
  flex-direction: column;
  gap: 12px;
  margin-top: 14px;
  min-height: 0;
}
.mfp-q-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
}
.mfp-q-head h3 { font-size: 16px; margin: 0; }
.mfp-q-back {
  padding: 6px 12px;
  border-radius: 999px;
  background: var(--primary-soft);
  color: var(--primary);
  font-size: 13px;
  font-weight: 600;
}
.mfp-q-list {
  flex: 1;
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.mfp-q-item {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px;
  border-radius: 14px;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  text-align: right;
}
.mfp-q-item.active {
  border-color: var(--primary);
  background: var(--primary-soft);
}
.mfp-q-ico {
  width: 36px;
  height: 36px;
  border-radius: 10px;
  background: var(--m-surface);
  color: var(--primary);
  display: grid;
  place-items: center;
  flex-shrink: 0;
}
.mfp-q-txt {
  flex: 1;
  min-width: 0;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.mfp-q-txt strong {
  font-size: 14px;
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}
.mfp-q-txt small {
  font-size: 12px;
  color: var(--text-3);
}

.m-play-spinner {
  width: 24px;
  height: 24px;
  border-radius: 50%;
  border: 2.5px solid rgba(255, 255, 255, 0.32);
  border-top-color: #ffffff;
  animation: mPlaySpin 0.75s linear infinite;
}
.m-play-spinner.sm {
  width: 17px;
  height: 17px;
  border-width: 2px;
}
@keyframes mPlaySpin { to { transform: rotate(360deg); } }

.mmp-loading {
  display: inline-flex;
  align-items: center;
  padding: 1px 8px;
  border-radius: 999px;
  background: var(--primary-soft);
  color: var(--primary);
  font-size: 11px;
  font-weight: 700;
}
</style>
