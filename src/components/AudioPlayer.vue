<script setup>
import { ref, computed, onMounted, onBeforeUnmount, watch } from 'vue'
import { usePlayerStore } from '@/stores/player'
import { clock, toArDigits } from '@/utils/format'
import { useSiteStore } from '@/stores/site'

const p = usePlayerStore()
const pct = computed(() => (p.duration ? (p.position / p.duration) * 100 : 0))
const store = useSiteStore()
const sub = computed(() => p.track?.series?.title || store.site.speaker || store.site.name)
const rateLabel = computed(() => `${toArDigits(p.rate)}×`)

const sleepMenuOpen = ref(false)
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

function close() {
  p.pause()
  p.expanded = false
  p.track = null
}

function openExpanded(e) {
  if (window.innerWidth <= 900) {
    e.preventDefault()
    p.expanded = true
  }
}

// مسافة = تشغيل/إيقاف (خارج حقول الكتابة) + Escape لإغلاق قائمة المؤقت
function onKey(e) {
  if (e.key === 'Escape' && sleepMenuOpen.value) {
    sleepMenuOpen.value = false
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
  if (sleepMenuOpen.value && !e.target.closest?.('.sleep-wrap')) {
    sleepMenuOpen.value = false
  }
}

onMounted(() => {
  window.addEventListener('keydown', onKey)
  document.addEventListener('click', onDocClick)
})
onBeforeUnmount(() => {
  window.removeEventListener('keydown', onKey)
  document.removeEventListener('click', onDocClick)
})

// Media Session: التحكم من شاشة القفل وأزرار الوسائط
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
  <!-- شاشة المشغّل الكاملة على الموبايل -->
  <Transition name="sheet-up">
    <section v-if="p.track && p.expanded" class="full-player" aria-label="المشغّل الكامل">
      <div class="fp-top">
        <button type="button" class="ctl" aria-label="تصغير المشغّل" @click="p.expanded = false">
          <i class="ti ti-chevron-down"></i>
        </button>
        <span class="fp-eyebrow">{{ p.isLive ? 'إذاعة مباشرة' : 'جاري التشغيل' }}</span>
        <button type="button" class="ctl" aria-label="إغلاق المشغّل" @click="close">
          <i class="ti ti-x"></i>
        </button>
      </div>

      <div class="fp-body">
        <div class="fp-art" :class="{ on: p.playing }" aria-hidden="true">
          <i class="ti" :class="p.isLive ? 'ti-radio' : 'ti-headphones'"></i>
        </div>

        <div class="fp-info">
          <span v-if="p.isLive" class="live-badge"><span class="live-dot"></span> بث مباشر</span>
          <h2>{{ p.track.title }}</h2>
          <p>{{ p.isLive ? (p.track.subtitle || 'إذاعة القرآن الكريم') : sub }}</p>
        </div>

        <div v-if="!p.isLive" class="fp-seek">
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
          <div class="fp-times">
            <span>{{ clock(p.position) }}</span>
            <span>{{ clock(p.duration) }}</span>
          </div>
        </div>

        <div class="fp-controls">
          <button v-if="!p.isLive" class="ctl lg" aria-label="السابق" @click="p.prev"><i class="ti ti-player-skip-forward"></i></button>
          <button v-if="!p.isLive" class="ctl lg" aria-label="ترجيع ١٥ ثانية" @click="p.skip(-15)"><i class="ti ti-rewind-backward-15"></i></button>
          <button class="main lg" :aria-label="p.playing ? 'إيقاف مؤقت' : 'تشغيل'" @click="p.toggle">
            <i class="ti" :class="p.playing ? 'ti-player-pause' : 'ti-player-play'"></i>
          </button>
          <button v-if="!p.isLive" class="ctl lg" aria-label="تقديم ١٥ ثانية" @click="p.skip(15)"><i class="ti ti-rewind-forward-15"></i></button>
          <button v-if="!p.isLive" class="ctl lg" aria-label="التالي" @click="p.next"><i class="ti ti-player-skip-back"></i></button>
        </div>

        <div class="fp-foot">
          <button v-if="!p.isLive" class="rate lg" @click="p.cycleRate">السرعة: {{ rateLabel }}</button>
          <div class="sleep-wrap">
            <button
              type="button"
              class="rate lg"
              :class="{ 'sleep-on': !!p.sleepMode }"
              aria-label="مؤقت النوم"
              @click="sleepMenuOpen = !sleepMenuOpen"
            >
              <i class="ti ti-moon-stars" aria-hidden="true"></i>
              {{ p.sleepMode ? sleepBadge : 'مؤقت النوم' }}
            </button>
            <div v-if="sleepMenuOpen" class="sleep-menu" role="menu">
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
          <RouterLink
            :to="p.isLive ? '/tools?tab=radio' : `/audio/${p.track.id}`"
            class="fp-link"
            @click="p.expanded = false"
          >
            <i class="ti ti-list-details"></i>
            {{ p.isLive ? 'كل المحطات' : 'تفاصيل الصوتية' }}
          </RouterLink>
        </div>
      </div>
    </section>
  </Transition>

  <!-- الشريط السفلي (Desktop) / البطاقة الطافية (Mobile Mini-Player) -->
  <Transition name="slide">
    <section v-if="p.track && !p.expanded" class="player" aria-label="مشغّل الصوتيات">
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
        <RouterLink :to="p.isLive ? '/tools?tab=radio' : `/audio/${p.track.id}`" class="now" @click="openExpanded">
          <span class="art" :class="{ on: p.playing }" aria-hidden="true">
            <i class="ti" :class="p.isLive ? 'ti-radio' : 'ti-headphones'"></i>
          </span>
          <span class="txt">
            <span class="title">{{ p.track.title }}</span>
            <span class="sub">
              <span v-if="p.isLive" class="live-badge"><span class="live-dot"></span> بث مباشر</span>
              {{ p.isLive ? (p.track.subtitle || 'إذاعة القرآن الكريم') : sub }}
              <span v-if="p.isDemo" class="demo" title="لم يُضف ملف صوتي بعد، التشغيل محاكاة">تجريبي</span>
            </span>
          </span>
        </RouterLink>

        <div class="controls">
          <button v-if="!p.isLive" class="ctl hide-sm" aria-label="السابق" @click="p.prev"><i class="ti ti-player-skip-forward" aria-hidden="true"></i></button>
          <button v-if="!p.isLive" class="ctl hide-sm" aria-label="ترجيع ١٥ ثانية" @click="p.skip(-15)"><i class="ti ti-rewind-backward-15" aria-hidden="true"></i></button>
          <button class="main" :aria-label="p.playing ? 'إيقاف مؤقت' : 'تشغيل'" @click="p.toggle">
            <i class="ti" :class="p.playing ? 'ti-player-pause' : 'ti-player-play'" aria-hidden="true"></i>
          </button>
          <button v-if="!p.isLive" class="ctl hide-sm" aria-label="تقديم ١٥ ثانية" @click="p.skip(15)"><i class="ti ti-rewind-forward-15" aria-hidden="true"></i></button>
          <button v-if="!p.isLive" class="ctl hide-sm" aria-label="التالي" @click="p.next"><i class="ti ti-player-skip-back" aria-hidden="true"></i></button>
        </div>

        <div class="extra">
          <span v-if="!p.isLive" class="time">{{ clock(p.position) }} / {{ clock(p.duration) }}</span>
          <div class="sleep-wrap hide-sm">
            <button
              type="button"
              class="rate sleep-btn"
              :class="{ 'sleep-on': !!p.sleepMode }"
              :title="p.sleepMode ? `مؤقت النوم: ${sleepBadge}` : 'مؤقت النوم'"
              aria-label="مؤقت النوم"
              @click="sleepMenuOpen = !sleepMenuOpen"
            >
              <i class="ti ti-moon-stars" aria-hidden="true"></i>
              <span v-if="p.sleepMode">{{ sleepBadge }}</span>
            </button>
            <div v-if="sleepMenuOpen" class="sleep-menu" role="menu">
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
          <button class="ctl close-ctl" aria-label="إغلاق المشغّل" @click="close"><i class="ti ti-x" aria-hidden="true"></i></button>
        </div>
      </div>
    </section>
  </Transition>
</template>

<style scoped>
.player {
  position: fixed;
  bottom: 0;
  inset-inline-start: var(--sidebar-w);
  inset-inline-end: 0;
  height: var(--player-h);
  background: var(--bg);
  border-top: 1px solid var(--border);
  z-index: 25;
  display: flex;
  flex-direction: column;
}
.seek { height: 0; position: relative; }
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
  height: 3px;
  background: linear-gradient(to left, var(--primary) var(--pct), var(--border) var(--pct));
}
.seek input::-moz-range-track {
  height: 3px;
  background: linear-gradient(to left, var(--primary) var(--pct), var(--border) var(--pct));
}
.seek input::-webkit-slider-thumb {
  -webkit-appearance: none;
  width: 12px; height: 12px; margin-top: -4.5px;
  border-radius: 50%;
  background: var(--primary);
  opacity: 0;
  transition: opacity 0.15s;
}
.seek input::-moz-range-thumb { width: 12px; height: 12px; border: 0; border-radius: 50%; background: var(--primary); }
.seek input:hover::-webkit-slider-thumb, .seek input:focus-visible::-webkit-slider-thumb { opacity: 1; }

.row {
  flex: 1;
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto minmax(0, 1fr);
  align-items: center;
  gap: 16px;
  padding: 0 20px;
}
.now { display: flex; align-items: center; gap: 12px; min-width: 0; }
.art {
  width: 44px; height: 44px; border-radius: 10px;
  display: grid; place-items: center;
  background: var(--audio); color: var(--audio-text);
  font-size: 22px; flex-shrink: 0;
  transition: background 0.2s var(--ease), color 0.2s var(--ease);
}
.art.on { background: var(--primary); color: var(--on-primary); }
.txt { display: flex; flex-direction: column; min-width: 0; line-height: 1.4; }
.title { font-size: 14px; font-weight: 500; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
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
  font-size: 20px; color: var(--text-2);
}
.ctl:hover { background: var(--surface); color: var(--text); }
.ctl.lg { width: 46px; height: 46px; font-size: 24px; }
.main {
  width: 44px; height: 44px; border-radius: 50%;
  display: grid; place-items: center;
  background: var(--primary); color: var(--on-primary);
  font-size: 22px; margin: 0 4px;
  transition: background 0.15s var(--ease), transform 0.15s var(--ease);
}
.main:hover { background: var(--primary-hover); }
.main:active { transform: scale(0.94); }
.main.lg { width: 66px; height: 66px; font-size: 30px; box-shadow: 0 10px 26px rgba(47, 107, 90, 0.28); }

.extra { display: flex; align-items: center; justify-content: flex-end; gap: 6px; }
.time { font-size: 12px; color: var(--text-3); font-variant-numeric: tabular-nums; white-space: nowrap; }
.rate {
  height: 28px; min-width: 44px; padding: 0 8px;
  border-radius: 999px; font-size: 12px; font-weight: 500;
  background: var(--surface); color: var(--text-2);
}
.rate:hover { background: var(--surface-2); color: var(--text); }
.rate.lg { height: 38px; padding: 0 16px; font-size: 14px; display: inline-flex; align-items: center; gap: 6px; }
.sleep-wrap { position: relative; }
.sleep-btn { display: inline-flex; align-items: center; gap: 4px; min-width: 32px; justify-content: center; }
.sleep-on { background: var(--primary-soft) !important; color: var(--primary) !important; font-weight: 600; }
.sleep-menu {
  position: absolute;
  bottom: calc(100% + 10px);
  inset-inline-end: 0;
  min-width: 170px;
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 14px;
  box-shadow: var(--shadow-md);
  padding: 6px;
  display: flex;
  flex-direction: column;
  gap: 2px;
  z-index: 80;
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
.show-sm { display: none; }

/* Full-screen Mobile Now-Playing Sheet */
.full-player {
  position: fixed;
  inset: 0;
  z-index: 60;
  background: var(--bg);
  display: flex;
  flex-direction: column;
  padding: calc(14px + env(safe-area-inset-top)) 22px calc(28px + env(safe-area-inset-bottom));
}
.fp-top { display: flex; align-items: center; justify-content: space-between; }
.fp-eyebrow { font-size: 13px; font-weight: 600; color: var(--text-3); }
.fp-body {
  flex: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 24px;
  max-width: 420px;
  width: 100%;
  margin: 0 auto;
}
.fp-art {
  width: 132px; height: 132px; border-radius: 28px;
  background: var(--audio); color: var(--audio-text);
  display: grid; place-items: center; font-size: 58px;
  transition: transform 0.25s var(--ease), background 0.25s var(--ease), box-shadow 0.25s var(--ease);
}
.fp-art.on {
  background: var(--primary); color: var(--on-primary);
  box-shadow: 0 18px 42px rgba(47, 107, 90, 0.28);
  transform: scale(1.03);
}
.fp-info { text-align: center; display: flex; flex-direction: column; align-items: center; gap: 8px; }
.fp-info h2 { font-size: 21px; line-height: 1.45; margin: 0; }
.fp-info p { font-size: 14.5px; color: var(--text-2); margin: 0; }
.fp-seek { width: 100%; display: flex; flex-direction: column; gap: 8px; }
.fp-seek input {
  width: 100%; height: 22px; margin: 0; background: transparent;
  -webkit-appearance: none; appearance: none; cursor: pointer;
}
.fp-seek input::-webkit-slider-runnable-track {
  height: 5px; border-radius: 999px;
  background: linear-gradient(to left, var(--primary) var(--pct), var(--border) var(--pct));
}
.fp-seek input::-webkit-slider-thumb {
  -webkit-appearance: none; width: 16px; height: 16px; margin-top: -5.5px;
  border-radius: 50%; background: var(--primary);
}
.fp-times { display: flex; justify-content: space-between; font-size: 13px; color: var(--text-3); font-variant-numeric: tabular-nums; }
.fp-controls { display: flex; align-items: center; justify-content: center; gap: 10px; }
.fp-foot { display: flex; align-items: center; justify-content: center; gap: 12px; flex-wrap: wrap; }
.fp-link {
  display: inline-flex; align-items: center; gap: 6px;
  height: 38px; padding: 0 16px; border-radius: 999px;
  background: var(--primary-soft); color: var(--primary);
  font-size: 14px; font-weight: 500;
}

.slide-enter-active, .slide-leave-active { transition: transform 0.25s var(--ease); }
.slide-enter-from, .slide-leave-to { transform: translateY(100%); }
.sheet-up-enter-active, .sheet-up-leave-active { transition: transform 0.28s var(--ease); }
.sheet-up-enter-from, .sheet-up-leave-to { transform: translateY(100%); }

@media (max-width: 900px) {
  .player {
    inset-inline: 10px;
    bottom: calc(var(--mobile-nav-h) + env(safe-area-inset-bottom) + 8px);
    height: 62px;
    border-radius: 16px;
    border: 1px solid var(--border);
    background: color-mix(in srgb, var(--bg) 94%, transparent);
    backdrop-filter: saturate(1.5) blur(14px);
    -webkit-backdrop-filter: saturate(1.5) blur(14px);
    box-shadow: 0 8px 26px rgba(0, 0, 0, 0.12);
    overflow: hidden;
  }
  .seek input { top: 0; height: 4px; pointer-events: none; }
  .row { grid-template-columns: minmax(0, 1fr) auto auto; gap: 8px; padding: 0 10px; }
  .art { width: 42px; height: 42px; border-radius: 10px; font-size: 20px; }
  .hide-sm, .time, .rate { display: none; }
  .main { width: 44px; height: 44px; font-size: 21px; margin: 0; }
  .close-ctl { width: 44px; height: 44px; }
}
</style>
