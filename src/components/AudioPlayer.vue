<script setup>
import { ref, computed, onMounted, onBeforeUnmount, watch } from 'vue'
import { usePlayerStore } from '@/stores/player'
import { useSavedStore } from '@/stores/saved'
import { clock, toArDigits } from '@/utils/format'
import { useSiteStore } from '@/stores/site'

const p = usePlayerStore()
const saved = useSavedStore()
const store = useSiteStore()

const pct = computed(() => (p.duration ? (p.position / p.duration) * 100 : 0))
const sub = computed(() => p.track?.series?.title || store.site.speaker || store.site.name)
const rateLabel = computed(() => `${toArDigits(p.rate)}×`)
const isSaved = computed(() => (p.track && !p.isLive ? saved.isAudioSaved(p.track.id) : false))

const sleepMenuOpen = ref(false)
const queueOpen = ref(false)

const SLEEP_OPTIONS = [
  { val: null, label: 'إيقاف المؤقت' },
  { val: 15, label: '١٥ دقيقة' },
  { val: 30, label: '٣٠ دقيقة' },
  { val: 45, label: '٤٥ دقيقة' },
  { val: 60, label: 'ساعة واحدة' },
  { val: 'end', label: 'نهاية المقطع الحالي' },
]

const sleepBadge = computed(() => {
  if (!p.sleepMode) return ''
  if (p.sleepMode === 'end') return 'نهاية المقطع'
  return clock(p.sleepRemaining)
})

function pickSleep(val) {
  p.setSleepTimer(val)
  sleepMenuOpen.value = false
}

function onSeek(e) {
  p.seek(Number(e.target.value))
}

function toggleSave() {
  if (!p.track || p.isLive) return
  saved.toggleAudio(p.track)
}

function close() {
  p.pause()
  p.expanded = false
  sleepMenuOpen.value = false
  queueOpen.value = false
  p.track = null
}

function onKey(e) {
  if (e.key === 'Escape') {
    if (sleepMenuOpen.value) sleepMenuOpen.value = false
    if (queueOpen.value) queueOpen.value = false
    return
  }
  if (!p.track) return
  const tag = e.target.tagName
  if (tag === 'INPUT' || tag === 'TEXTAREA' || e.target.isContentEditable) return
  if (e.code === 'Space' && tag !== 'BUTTON' && tag !== 'A') {
    e.preventDefault()
    p.toggle()
  }
}

function onDocClick(e) {
  if (sleepMenuOpen.value && !e.target.closest?.('.sleep-wrap')) sleepMenuOpen.value = false
  if (queueOpen.value && !e.target.closest?.('.queue-wrap')) queueOpen.value = false
}

onMounted(() => {
  window.addEventListener('keydown', onKey)
  document.addEventListener('click', onDocClick)
})
onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKey)
  document.removeEventListener('click', onDocClick)
})

watch(
  () => p.track,
  (t) => {
    if (!t || !('mediaSession' in navigator)) return
    navigator.mediaSession.metadata = new MediaMetadata({ title: t.title, artist: sub.value, album: store.site.name })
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
  <Transition name="slide">
    <section v-if="p.track" class="player-dock" aria-label="مشغّل الصوتيات">
      <div v-if="!p.isLive" class="seek">
        <label for="seek" class="sr-only">موضع التشغيل</label>
        <input
          id="seek"
          type="range"
          min="0"
          :max="p.duration || 0"
          step="1"
          :value="p.position"
          :style="{ '--pct': pct + '%' }"
          :aria-valuetext="`${clock(p.position)} من ${clock(p.duration)}`"
          @input="onSeek"
        />
      </div>

      <div class="row">
        <RouterLink :to="p.isLive ? '/tools?tab=radio' : `/audio/${p.track.id}`" class="now">
          <span class="art" :class="{ on: p.playing }" aria-hidden="true">
            <span v-if="p.playing" class="eq" aria-hidden="true"><i></i><i></i><i></i></span>
            <i v-else class="ti" :class="p.isLive ? 'ti-radio' : 'ti-headphones'"></i>
          </span>
          <span class="txt">
            <span class="title">{{ p.track.title }}</span>
            <span class="sub">
              <span v-if="p.loading" class="loading-badge">جاري تحميل الصوت…</span>
              <span v-else-if="p.isLive" class="live-badge"><span class="live-dot"></span> بث مباشر</span>
              {{ p.isLive ? (p.track.subtitle || 'إذاعة القرآن الكريم') : sub }}
              <span v-if="p.isDemo" class="demo" title="لم يُضف ملف صوتي بعد، التشغيل محاكاة">تجريبي</span>
            </span>
          </span>
        </RouterLink>

        <div class="controls">
          <button v-if="!p.isLive" class="ctl" aria-label="السابق" @click="p.prev"><i class="ti ti-player-skip-forward"></i></button>
          <button v-if="!p.isLive" class="ctl" aria-label="ترجيع ١٥ ثانية" @click="p.skip(-15)"><i class="ti ti-rewind-backward-15"></i></button>
          <button class="main" :class="{ loading: p.loading }" :aria-label="p.loading ? 'جاري التحميل' : (p.playing ? 'إيقاف مؤقت' : 'تشغيل')" @click="p.toggle">
            <span v-if="p.loading" class="play-spinner" aria-hidden="true"></span>
            <i v-else class="ti" :class="p.playing ? 'ti-player-pause' : 'ti-player-play'"></i>
          </button>
          <button v-if="!p.isLive" class="ctl" aria-label="تقديم ١٥ ثانية" @click="p.skip(15)"><i class="ti ti-rewind-forward-15"></i></button>
          <button v-if="!p.isLive" class="ctl" aria-label="التالي" @click="p.next"><i class="ti ti-player-skip-back"></i></button>
        </div>

        <div class="extra">
          <span v-if="!p.isLive" class="time">{{ clock(p.position) }} / {{ clock(p.duration) }}</span>

          <button
            v-if="!p.isLive"
            type="button"
            class="ctl"
            :class="{ saved: isSaved }"
            :title="isSaved ? 'إزالة من المحفوظات' : 'حفظ'"
            @click="toggleSave"
          >
            <i class="ti" :class="isSaved ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
          </button>

          <div v-if="!p.isLive && p.queue.length > 1" class="queue-wrap">
            <button
              type="button"
              class="ctl"
              :class="{ active: queueOpen }"
              title="قائمة التشغيل"
              @click="queueOpen = !queueOpen; sleepMenuOpen = false"
            >
              <i class="ti ti-playlist"></i>
            </button>
            <div v-if="queueOpen" class="pop-menu queue-menu">
              <div class="qm-head">
                <strong>قائمة التشغيل</strong>
                <span>{{ toArDigits(p.queue.length) }}</span>
              </div>
              <div class="qm-list">
                <button
                  v-for="item in p.queue"
                  :key="item.id"
                  type="button"
                  class="qm-item"
                  :class="{ on: p.track?.id === item.id }"
                  @click="p.play(item, p.queue); queueOpen = false"
                >
                  <i class="ti" :class="p.track?.id === item.id && p.playing ? 'ti-volume' : 'ti-headphones'"></i>
                  <span class="qm-title">{{ item.title }}</span>
                  <small v-if="item.duration">{{ clock(item.duration) }}</small>
                </button>
              </div>
            </div>
          </div>

          <div class="sleep-wrap">
            <button
              type="button"
              class="rate sleep-btn"
              :class="{ 'sleep-on': !!p.sleepMode }"
              :title="p.sleepMode ? `مؤقت النوم: ${sleepBadge}` : 'مؤقت النوم'"
              aria-label="مؤقت النوم"
              @click="sleepMenuOpen = !sleepMenuOpen; queueOpen = false"
            >
              <i class="ti ti-moon-stars" aria-hidden="true"></i>
              <span v-if="p.sleepMode">{{ sleepBadge }}</span>
            </button>
            <div v-if="sleepMenuOpen" class="pop-menu sleep-menu" role="menu">
              <button
                v-for="opt in SLEEP_OPTIONS.filter((o) => !(p.isLive && o.val === 'end'))"
                :key="String(opt.val)"
                type="button"
                class="sleep-opt"
                :class="{ on: p.sleepMode === opt.val }"
                @click="pickSleep(opt.val)"
              >
                {{ opt.label }}
              </button>
            </div>
          </div>

          <button v-if="!p.isLive" class="rate" :aria-label="`سرعة التشغيل ${rateLabel}`" @click="p.cycleRate">{{ rateLabel }}</button>
          <button class="ctl" aria-label="إغلاق المشغّل" @click="close"><i class="ti ti-x"></i></button>
        </div>
      </div>
    </section>
  </Transition>
</template>

<style scoped>
.player-dock {
  position: fixed;
  bottom: 14px;
  inset-inline-start: calc(var(--sidebar-w) + 20px);
  inset-inline-end: 20px;
  height: var(--player-h);
  border-radius: 20px;
  background: color-mix(in srgb, var(--card) 92%, transparent);
  backdrop-filter: saturate(1.7) blur(20px);
  -webkit-backdrop-filter: saturate(1.7) blur(20px);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-float);
  z-index: 25;
  display: flex;
  flex-direction: column;
}

.seek { height: 0; position: relative; margin: 0 18px; }
.seek input {
  position: absolute;
  top: -7px;
  inset-inline: 0;
  width: 100%;
  height: 14px;
  margin: 0;
  background: transparent;
  -webkit-appearance: none;
  appearance: none;
  cursor: pointer;
}
.seek input::-webkit-slider-runnable-track {
  height: 3.5px;
  border-radius: 999px;
  background: linear-gradient(to left, var(--primary) var(--pct), var(--border) var(--pct));
}
.seek input::-moz-range-track {
  height: 3.5px;
  border-radius: 999px;
  background: linear-gradient(to left, var(--primary) var(--pct), var(--border) var(--pct));
}
.seek input::-webkit-slider-thumb {
  -webkit-appearance: none;
  width: 13px; height: 13px; margin-top: -4.75px;
  border-radius: 50%;
  background: var(--primary);
  opacity: 0;
  transition: opacity 0.15s;
}
.seek input:hover::-webkit-slider-thumb, .seek input:focus-visible::-webkit-slider-thumb { opacity: 1; }

.row {
  flex: 1;
  display: grid;
  grid-template-columns: minmax(0, 1.1fr) auto minmax(0, 1fr);
  align-items: center;
  gap: 16px;
  padding: 0 18px;
}

.now { display: flex; align-items: center; gap: 12px; min-width: 0; }
.art {
  width: 44px; height: 44px; border-radius: 13px;
  display: grid; place-items: center;
  background: var(--primary-soft); color: var(--primary);
  font-size: 21px; flex-shrink: 0;
  transition: background 0.2s var(--ease), color 0.2s var(--ease);
}
.art.on { background: var(--primary); color: var(--on-primary); }

.eq { display: inline-flex; align-items: flex-end; gap: 2.5px; height: 14px; }
.eq i {
  display: block; width: 3px; border-radius: 2px; background: currentColor;
  animation: eqBar 0.75s ease-in-out infinite alternate;
}
.eq i:nth-child(1) { height: 5px; animation-delay: 0s; }
.eq i:nth-child(2) { height: 14px; animation-delay: 0.18s; }
.eq i:nth-child(3) { height: 9px; animation-delay: 0.36s; }
@keyframes eqBar { from { transform: scaleY(0.32); } to { transform: scaleY(1); } }

.txt { display: flex; flex-direction: column; min-width: 0; line-height: 1.4; }
.title { font-size: 14px; font-weight: 700; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.now:hover .title { color: var(--primary); }
.sub { font-size: 12px; color: var(--text-3); display: flex; align-items: center; gap: 6px; white-space: nowrap; overflow: hidden; }
.demo { background: var(--sand); color: var(--sand-text); font-size: 11px; padding: 0 6px; border-radius: 4px; }
.live-badge { display: inline-flex; align-items: center; gap: 5px; background: var(--danger-bg); color: var(--danger-text); font-size: 11px; font-weight: 600; padding: 1px 8px; border-radius: 999px; }
.live-dot { width: 6px; height: 6px; border-radius: 50%; background: #dc2626; animation: livePulse 1.4s infinite; }
@keyframes livePulse { 0%, 100% { opacity: 1; } 50% { opacity: .35; } }

.controls { display: flex; align-items: center; gap: 4px; }
.ctl {
  width: 36px; height: 36px; border-radius: 50%;
  display: grid; place-items: center;
  font-size: 19px; color: var(--text-2);
  transition: background 0.14s ease, color 0.14s ease;
}
.ctl:hover { background: var(--surface); color: var(--text); }
.ctl.saved, .ctl.active { background: var(--primary-soft); color: var(--primary); }

.main {
  width: 44px; height: 44px; border-radius: 50%;
  display: grid; place-items: center;
  background: var(--primary); color: var(--on-primary);
  font-size: 19px; margin: 0 4px;
  box-shadow: 0 6px 18px rgba(38, 96, 79, 0.28);
  transition: background 0.15s var(--ease), transform 0.15s var(--ease);
}
.main:hover { background: var(--primary-hover); }
.main:active { transform: scale(0.93); }
.play-spinner {
  width: 20px;
  height: 20px;
  border-radius: 50%;
  border: 2.5px solid rgba(255, 255, 255, 0.32);
  border-top-color: #ffffff;
  animation: playerSpin 0.75s linear infinite;
}
@keyframes playerSpin { to { transform: rotate(360deg); } }
.loading-badge {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  background: var(--primary-soft);
  color: var(--primary);
  font-size: 11px;
  font-weight: 600;
  padding: 1px 8px;
  border-radius: 999px;
}

.extra { display: flex; align-items: center; justify-content: flex-end; gap: 6px; }
.time { font-size: 12px; color: var(--text-3); font-variant-numeric: tabular-nums; white-space: nowrap; }
.rate {
  height: 30px; min-width: 42px; padding: 0 10px;
  border-radius: 999px; font-size: 12px; font-weight: 600;
  background: var(--surface); color: var(--text-2);
}
.rate:hover { background: var(--surface-2); color: var(--text); }

.sleep-wrap, .queue-wrap { position: relative; }
.sleep-btn { display: inline-flex; align-items: center; gap: 4px; min-width: 34px; justify-content: center; }
.sleep-on { background: var(--primary-soft) !important; color: var(--primary) !important; }

.pop-menu {
  position: absolute;
  bottom: calc(100% + 14px);
  inset-inline-end: 0;
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 16px;
  box-shadow: var(--shadow-float);
  padding: 8px;
  z-index: 80;
}
.sleep-menu {
  min-width: 175px;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.sleep-opt {
  text-align: right;
  padding: 8px 12px;
  border-radius: 10px;
  font-size: 13.5px;
  color: var(--text-2);
}
.sleep-opt:hover { background: var(--surface); color: var(--text); }
.sleep-opt.on { background: var(--primary-soft); color: var(--primary); font-weight: 600; }

.queue-menu {
  width: 310px;
  max-height: 340px;
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.qm-head {
  display: flex; align-items: center; justify-content: space-between;
  padding: 4px 8px; font-size: 13px; color: var(--text-2);
}
.qm-head span {
  font-size: 11.5px; font-weight: 700;
  padding: 1px 8px; border-radius: 999px;
  background: var(--primary-soft); color: var(--primary);
}
.qm-list {
  overflow-y: auto;
  display: flex;
  flex-direction: column;
  gap: 2px;
}
.qm-item {
  display: flex; align-items: center; gap: 8px;
  padding: 8px 10px; border-radius: 10px;
  text-align: right; font-size: 13px; color: var(--text-2);
}
.qm-item:hover { background: var(--surface); color: var(--text); }
.qm-item.on { background: var(--primary-soft); color: var(--primary); font-weight: 600; }
.qm-title { flex: 1; min-width: 0; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.qm-item small { font-size: 11.5px; opacity: 0.75; }

.slide-enter-active, .slide-leave-active { transition: transform 0.26s cubic-bezier(0.22, 1, 0.36, 1), opacity 0.2s ease; }
.slide-enter-from, .slide-leave-to { transform: translateY(24px); opacity: 0; }

@media (max-width: 900px) {
  .player-dock { display: none; }
}
</style>
