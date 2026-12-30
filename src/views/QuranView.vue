<script setup>
import { ref, computed, watch, nextTick, onMounted, onBeforeUnmount } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useQuranStore } from '@/stores/quran'
import { usePlayerStore } from '@/stores/player'
import { useSiteStore } from '@/stores/site'
import { shareOrDownloadQuoteCard } from '@/utils/quoteCard'
import { usePageTitle, useBreadcrumbJsonLd } from '@/utils/usePageTitle'
import { extractId, slugPath } from '@/utils/slug'
import { toArDigits } from '@/utils/format'
import { useTarteelRecitation } from '@/composables/useTarteelRecitation'
import { normalizeQuranText, isWordMatch } from '@/utils/quranMatcher'
import TarteelDock from '@/components/TarteelDock.vue'
import {
  QURAN_CDN,
  READING_RIWAYAT,
  QURAN_RECITERS,
  QURAN_TAFSIRS,
  QURAN_JUZS,
  JUZ_START_PAGES,
  EXCLUDED_RECITER_KEYWORDS,
  surahMp3Url,
  normalizeAr
} from '@/data/quran'

// ميزة التسميع بالذكاء الاصطناعي والبحث الصوتي مفعّلة لحساب المدير فقط حاليًا
const canUseTarteel = ref(false)

async function checkAdminTarteelAccess() {
  try {
    const res = await fetch(`${API_BASE}/admin-session`, {
      credentials: 'include',
      headers: { Accept: 'application/json' },
    })
    if (!res.ok) return
    const data = await res.json()
    canUseTarteel.value = Boolean(data?.is_admin)
  } catch {
    canUseTarteel.value = false
  }
}

// كاش دائم في الذاكرة لتقليب كل الـ ٦٠٤ صفحة والروايات في ٠ مللي ثانية
let cachedInfo = null
const riwayahCache = new Map()
const tafsirCache = new Map()

const route = useRoute()
const router = useRouter()
const qs = useQuranStore()
const globalPlayer = usePlayerStore()
const siteStore = useSiteStore()
const API_BASE = (import.meta.env.VITE_API_URL || '/api').replace(/\/$/, '')

async function shareAyahCard(a) {
  if (!a) return
  try {
    await shareOrDownloadQuoteCard({
      eyebrow: 'القرآن الكريم',
      body: `﴿${a.text}﴾`,
      attribution: `${a.surahName} — الآية ${toArDigits(a.numberInSurah)} · ${siteStore.site.name}`,
      siteName: siteStore.site.name || 'بصائر',
      theme: qs.prefs.theme === 'dark' ? 'night' : qs.prefs.theme === 'sepia' ? 'parchment' : 'emerald',
    }, `basaer-ayah-${a.surahNumber}-${a.numberInSurah}.png`)
  } catch {}
}

// الدرج النشط: null (صفحة المصحف الهادئة) | 'index' | 'settings' | 'downloads'
const drawer = ref(null)
const indexTab = ref('surahs') // 'surahs' | 'juzs' | 'search' | 'bookmarks'
const dlTab = ref('range') // 'range' | 'juz' | 'qiraat'

function openDrawer(name) {
  drawer.value = drawer.value === name ? null : name
  if (name === 'downloads' && dlTab.value === 'qiraat' && !riwayatAudio.value.length) {
    loadRiwayatAudio()
  }
}

/* ==================== 1. تحميل المصحف والرواية مرة واحدة ==================== */
const surahs = ref([])
const pagesMeta = ref({})
const activeRiwayahMap = ref(new Map())
const initLoading = ref(false)
const riwayahSwitching = ref(false)
const initError = ref('')

const surahSearch = ref('')
const revFilter = ref('all')

function buildMetadata(info) {
  const chList = []
  const pMap = {}
  let globalIdx = 0

  for (const ch of info.chapters || []) {
    const startPage = ch.verses?.[0]?.page || 1
    const globalStart = globalIdx + 1
    const revType = ch.revelation === 'Mecca' ? 'Meccan' : 'Medinan'
    chList.push({
      number: ch.chapter,
      name: ch.arabicname,
      englishName: ch.name,
      revelationType: revType,
      numberOfAyahs: (ch.verses || []).length,
      startPage,
      globalStart
    })
    for (const v of ch.verses || []) {
      globalIdx += 1
      const p = v.page || 1
      if (!pMap[p]) pMap[p] = []
      pMap[p].push({
        key: `${ch.chapter}:${v.verse}`,
        number: globalIdx,
        numberInSurah: v.verse,
        surahNumber: ch.chapter,
        surahName: ch.arabicname,
        revelationType: revType,
        juz: v.juz || 1
      })
    }
  }
  surahs.value = chList
  pagesMeta.value = pMap
}

const activeRiwayahFont = computed(() => {
  const found = READING_RIWAYAT.find((r) => r.id === qs.prefs.riwayahId)
  return found?.font || 'UthmanicHafs'
})

async function ensureRiwayahLoaded(riwayahId) {
  if (riwayahCache.has(riwayahId)) {
    activeRiwayahMap.value = riwayahCache.get(riwayahId)
    return
  }
  riwayahSwitching.value = true
  try {
    const map = new Map()
    if (riwayahId === 'ara-quranuthmanihaf') {
      // البيانات الرسمية لمجمع الملك فهد (hafsData_v18.json) المطابقة لخط UthmanicHafs1Ver18
      const res = await fetch('https://cdn.jsdelivr.net/gh/thetruetruth/quran-data-kfgqpc@main/hafs/data/hafsData_v18.json')
      if (!res.ok) throw new Error('HTTP ' + res.status)
      const list = await res.json()
      const trailingNum = /[\u00A0\s]*[٠-٩0-9]+$/
      for (const v of list || []) {
        const s = Number(v.sora || v.sura_no || 0)
        const a = Number(v.aya_no || 0)
        const t = String(v.aya_text || '').replace(trailingNum, '').trim()
        if (s > 0 && a > 0 && t) map.set(`${s}:${a}`, t)
      }
    } else {
      const res = await fetch(`${QURAN_CDN}/editions/${riwayahId}.min.json`)
      if (!res.ok) throw new Error('HTTP ' + res.status)
      const json = await res.json()
      for (const v of json.quran || []) {
        map.set(`${v.chapter}:${v.verse}`, v.text)
      }
    }
    riwayahCache.set(riwayahId, map)
    activeRiwayahMap.value = map
  } finally {
    riwayahSwitching.value = false
  }
}

async function initMushaf() {
  initError.value = ''
  if (!cachedInfo) {
    initLoading.value = true
    try {
      const [infoRes] = await Promise.all([
        fetch(`${QURAN_CDN}/info.json`),
        ensureRiwayahLoaded(qs.prefs.riwayahId || 'ara-quranuthmanihaf')
      ])
      if (!infoRes.ok) throw new Error('HTTP ' + infoRes.status)
      cachedInfo = await infoRes.json()
      buildMetadata(cachedInfo)
    } catch {
      initError.value = 'تعذّر تحميل المصحف الآن. تأكد من الاتصال بالإنترنت وحاول مرة أخرى.'
    } finally {
      initLoading.value = false
    }
  } else {
    buildMetadata(cachedInfo)
    await ensureRiwayahLoaded(qs.prefs.riwayahId || 'ara-quranuthmanihaf')
  }
}

const focusMode = ref(false)
function toggleFocusMode() {
  focusMode.value = !focusMode.value
  document.body.classList.toggle('focus-reading', focusMode.value)
}

watch(() => qs.prefs.riwayahId, async (newId) => {
  if (!newId) return
  initError.value = ''
  try {
    await ensureRiwayahLoaded(newId)
  } catch {
    initError.value = 'تعذّر تحميل الرواية المختارة الآن. تأكد من الاتصال بالإنترنت وحاول مجددًا.'
  }
})

const filteredSurahs = computed(() => {
  const q = normalizeAr(surahSearch.value)
  return surahs.value.filter((s) => {
    if (revFilter.value !== 'all' && s.revelationType !== revFilter.value) return false
    if (!q) return true
    return normalizeAr(s.name).includes(q) || normalizeAr(s.englishName).includes(q) || String(s.number) === q
  })
})

function surahByNum(num) {
  return surahs.value.find((s) => s.number === num)
}

/* ==================== 2. عرض الصفحة الفوري (0ms) ==================== */
const currentPage = ref(Math.min(604, Math.max(1, Number(route.query.page) || qs.lastRead?.page || 1)))
const pageInput = ref(currentPage.value)
const selectedAyahKey = ref(null)
const copiedAyah = ref(null)
// { [tafsirId]: Map<ayahKey, text> }
const pageTafsirs = ref({})
const tafsirLoading = ref(false)

const activeTafsirIds = computed(() => {
  if (qs.prefs.tafsirCompare) {
    const list = qs.prefs.tafsirIds?.length ? qs.prefs.tafsirIds : [qs.prefs.tafsirId || 'ar.muyassar']
    return list
  }
  return [qs.prefs.tafsirId || 'ar.muyassar']
})

function tafsirName(id) {
  return QURAN_TAFSIRS.find((t) => t.id === id)?.name || ''
}

function isTafsirActive(id) {
  return activeTafsirIds.value.includes(id)
}

function onTapTafsir(id) {
  if (!qs.prefs.tafsirCompare) {
    qs.prefs.tafsirId = id
    return
  }
  const cur = [...(qs.prefs.tafsirIds || [])]
  const idx = cur.indexOf(id)
  if (idx >= 0) {
    if (cur.length > 1) cur.splice(idx, 1)
  } else {
    cur.push(id)
  }
  qs.prefs.tafsirIds = cur
  qs.prefs.tafsirId = cur[0]
}

function toggleTafsirCompare() {
  qs.prefs.tafsirCompare = !qs.prefs.tafsirCompare
  if (qs.prefs.tafsirCompare) {
    const cur = [...(qs.prefs.tafsirIds || [qs.prefs.tafsirId || 'ar.muyassar'])]
    if (qs.prefs.tafsirId && !cur.includes(qs.prefs.tafsirId)) cur.unshift(qs.prefs.tafsirId)
    if (cur.length < 2) {
      const second = QURAN_TAFSIRS.find((t) => !cur.includes(t.id))
      if (second) cur.push(second.id)
    }
    qs.prefs.tafsirIds = cur
  }
}

function selectAdjacentAyah(delta) {
  if (!selectedAyahKey.value) return
  const idx = pageAyahs.value.findIndex((a) => a.key === selectedAyahKey.value)
  if (idx < 0) return
  const next = pageAyahs.value[idx + delta]
  if (next) selectedAyahKey.value = next.key
}

function stripLeadingBasmala(text, surahNumber, ayahInSurah) {
  if (surahNumber === 1 || surahNumber === 9 || ayahInSurah !== 1) return text
  return text.replace(/^بِسْمِ\s+[^\s]+\s+[^\s]+\s+[^\s]+\s*/u, (m) => (m.includes('حِيم') ? '' : m)).trim() || text
}

const pageAyahs = computed(() => {
  const metaList = pagesMeta.value[currentPage.value] || []
  const rMap = activeRiwayahMap.value
  const allTafsirs = pageTafsirs.value
  const ids = activeTafsirIds.value
  const recId = qs.prefs.reciterId || 'ar.husary'

  return metaList.map((m) => {
    const tafsirs = ids
      .map((tid) => ({
        id: tid,
        name: tafsirName(tid),
        text: allTafsirs[tid]?.get(m.key) || '',
      }))
      .filter((x) => x.text)

    return {
      ...m,
      text: stripLeadingBasmala(rMap.get(m.key) || '', m.surahNumber, m.numberInSurah),
      audio: `https://cdn.islamic.network/quran/audio/128/${recId}/${m.number}.mp3`,
      tafsir: tafsirs[0]?.text || '',
      tafsirs,
    }
  })
})

const pageSurahs = computed(() => {
  const names = []
  for (const a of pageAyahs.value) {
    if (a.surahName && !names.includes(a.surahName)) names.push(a.surahName)
  }
  return names
})

// وضع التسميع والحفظ (ترتيل AI + التعرف الفوري)
const tarteel = useTarteelRecitation(pageAyahs, currentPage)

function toggleTarteelMode() {
  if (!tarteel.enabled.value) {
    stopRecitation()
    selectedAyahKey.value = null
  }
  tarteel.toggleMode()
}

function playAyahByKey(key) {
  const idx = pageAyahs.value.findIndex((a) => a.key === key)
  if (idx >= 0) {
    tarteel.stopListening()
    playAyahAt(idx)
  }
}

const pageJuz = computed(() => pageAyahs.value[0]?.juz || 1)

const pageBlocks = computed(() => {
  const blocks = []
  let cur = null
  for (let idx = 0; idx < pageAyahs.value.length; idx++) {
    const a = pageAyahs.value[idx]
    if (!cur || cur.surahNumber !== a.surahNumber) {
      cur = {
        surahNumber: a.surahNumber,
        surahName: a.surahName,
        revelationType: a.revelationType,
        startsAtOne: a.numberInSurah === 1,
        items: []
      }
      blocks.push(cur)
    }
    cur.items.push({ ...a, pageIdx: idx })
  }
  return blocks
})

async function loadPageTafsirIfNeeded(pageNum) {
  const ids = [...activeTafsirIds.value]
  const missing = ids.filter((id) => !tafsirCache.has(`${pageNum}:${id}`))

  const syncState = () => {
    if (currentPage.value !== pageNum) return
    const next = {}
    for (const id of activeTafsirIds.value) {
      const cached = tafsirCache.get(`${pageNum}:${id}`)
      if (cached) next[id] = cached
    }
    pageTafsirs.value = next
  }

  syncState()
  if (!missing.length) return

  tafsirLoading.value = true
  try {
    await Promise.all(
      missing.map(async (tafId) => {
        try {
          const res = await fetch(`https://api.alquran.cloud/v1/page/${pageNum}/${tafId}`)
          if (!res.ok) return
          const json = await res.json()
          const m = new Map()
          for (const a of json.data?.ayahs || []) {
            m.set(`${a.surah?.number}:${a.numberInSurah}`, a.text || '')
          }
          tafsirCache.set(`${pageNum}:${tafId}`, m)
        } catch {}
      })
    )
    syncState()
  } finally {
    tafsirLoading.value = false
  }
}

function goToPage(p, highlightKey = null, autoPlay = false, { scrollTop = true } = {}) {
  const target = Math.min(604, Math.max(1, Number(p) || 1))
  stopRecitation()
  currentPage.value = target
  pageInput.value = target
  selectedAyahKey.value = highlightKey
  drawer.value = null
  router.replace({ query: { page: target } })

  const first = pagesMeta.value[target]?.[0]
  if (first) {
    qs.setLastRead({ surah: first.surahNumber, surahName: first.surahName, ayah: first.numberInSurah, page: target })
  }

  if (qs.prefs.showTafsir || highlightKey) {
    loadPageTafsirIfNeeded(target)
  }

  nextTick(() => {
    if (highlightKey) {
      const el = document.getElementById(`ayah-${highlightKey}`)
      if (el) el.scrollIntoView({ behavior: 'smooth', block: 'center' })
    } else if (scrollTop) {
      if (document.activeElement instanceof HTMLElement && document.activeElement.closest('.page-nav')) {
        document.activeElement.blur()
      }
      requestAnimationFrame(() => {
        window.scrollTo({ top: 0, behavior: 'instant' })
      })
    }
    if (autoPlay && pageAyahs.value.length) playAyahAt(0)
  })
}

function openSurahPage(surahNum, ayahNum = 1) {
  const s = surahByNum(surahNum)
  if (!s) return
  if (ayahNum <= 1) return goToPage(s.startPage)
  const key = `${surahNum}:${ayahNum}`
  for (let p = s.startPage; p <= 604; p++) {
    if ((pagesMeta.value[p] || []).some((m) => m.key === key)) return goToPage(p, key)
  }
  goToPage(s.startPage)
}

function openJuzPage(juzNum) {
  goToPage(JUZ_START_PAGES[juzNum - 1] || 1)
}

watch(
  () => [qs.prefs.showTafsir, qs.prefs.tafsirId, qs.prefs.tafsirCompare, (qs.prefs.tafsirIds || []).join(','), selectedAyahKey.value],
  () => {
    if (qs.prefs.showTafsir || selectedAyahKey.value) loadPageTafsirIfNeeded(currentPage.value)
  }
)

let touchStartX = 0
let touchStartY = 0
function onTouchStart(e) {
  touchStartX = e.changedTouches[0].clientX
  touchStartY = e.changedTouches[0].clientY
}
function onTouchEnd(e) {
  const dx = e.changedTouches[0].clientX - touchStartX
  const dy = e.changedTouches[0].clientY - touchStartY
  if (Math.abs(dx) > 65 && Math.abs(dx) > Math.abs(dy) * 1.4) {
    if (dx > 0 && currentPage.value < 604) goToPage(currentPage.value + 1)
    else if (dx < 0 && currentPage.value > 1) goToPage(currentPage.value - 1)
  }
}

/* ==================== 3. التلاوة المتزامنة ==================== */
const ayahAudio = typeof Audio !== 'undefined' ? new Audio() : null
const playingAyahIdx = ref(-1)
const isReciting = ref(false)
let repeatDone = 0

if (ayahAudio) {
  ayahAudio.addEventListener('play', () => {
    isReciting.value = true
    if (globalPlayer.playing) globalPlayer.pause()
  })
  ayahAudio.addEventListener('pause', () => (isReciting.value = false))
  ayahAudio.addEventListener('ended', () => {
    const rep = qs.prefs.repeatCount
    if (rep === 0) {
      ayahAudio.currentTime = 0
      ayahAudio.play().catch(() => {})
      return
    }
    repeatDone += 1
    if (repeatDone < rep) {
      ayahAudio.currentTime = 0
      ayahAudio.play().catch(() => {})
      return
    }
    repeatDone = 0
    if (playingAyahIdx.value + 1 < pageAyahs.value.length) playAyahAt(playingAyahIdx.value + 1)
    else if (currentPage.value < 604) goToPage(currentPage.value + 1, null, true)
    else { isReciting.value = false; playingAyahIdx.value = -1 }
  })
}

function playAyahAt(idx) {
  const a = pageAyahs.value[idx]
  if (!ayahAudio || !a?.audio) return
  playingAyahIdx.value = idx
  repeatDone = 0
  ayahAudio.src = a.audio
  ayahAudio.playbackRate = qs.prefs.rate || 1
  ayahAudio.play().catch(() => (isReciting.value = false))
  qs.setLastRead({ surah: a.surahNumber, surahName: a.surahName, ayah: a.numberInSurah, page: currentPage.value })
  nextTick(() => {
    const el = document.getElementById(`ayah-${a.key}`)
    if (el) el.scrollIntoView({ behavior: 'smooth', block: 'center' })
  })
}

function toggleRecitation() {
  if (!ayahAudio || !pageAyahs.value.length) return
  if (isReciting.value) ayahAudio.pause()
  else if (playingAyahIdx.value >= 0) ayahAudio.play().catch(() => {})
  else playAyahAt(0)
}

function stopRecitation() {
  if (ayahAudio) { ayahAudio.pause(); ayahAudio.currentTime = 0 }
  isReciting.value = false
  playingAyahIdx.value = -1
  repeatDone = 0
}

const selectedAyahObj = computed(() =>
  selectedAyahKey.value ? pageAyahs.value.find((a) => a.key === selectedAyahKey.value) : null
)

async function copyAyah(a) {
  const txt = `﴿${a.text}﴾ [${a.surahName}: ${toArDigits(a.numberInSurah)}]`
  try {
    await navigator.clipboard.writeText(txt)
    copiedAyah.value = a.key
    setTimeout(() => (copiedAyah.value = null), 1800)
  } catch {}
}

async function shareAyah(a) {
  const txt = `﴿${a.text}﴾\n— ${a.surahName} (آية ${toArDigits(a.numberInSurah)})`
  if (navigator.share) {
    try { await navigator.share({ title: a.surahName, text: txt, url: window.location.href }); return } catch {}
  }
  copyAyah(a)
}

/* ==================== 4. صوتيات القراءات (20 رواية) + مركز التحميل ==================== */
const riwayatAudio = ref([])
const selectedRewayaId = ref(2)
const qiraatReciters = ref([])
const selectedQiraatReciter = ref(null)
const loadingQiraat = ref(false)

function isExcludedReciter(name) {
  const n = normalizeAr(name)
  return EXCLUDED_RECITER_KEYWORDS.some((kw) => n.includes(normalizeAr(kw)))
}

async function loadRiwayatAudio() {
  loadingQiraat.value = true
  try {
    const res = await fetch('https://mp3quran.net/api/v3/riwayat?language=ar')
    const json = await res.json()
    riwayatAudio.value = json.riwayat || []
    await loadQiraatReciters(selectedRewayaId.value)
  } catch {
    riwayatAudio.value = []
  } finally {
    loadingQiraat.value = false
  }
}

async function loadQiraatReciters(rewayaId) {
  selectedRewayaId.value = rewayaId
  loadingQiraat.value = true
  try {
    const res = await fetch(`https://mp3quran.net/api/v3/reciters?language=ar&rewaya=${rewayaId}`)
    const json = await res.json()
    const list = (json.reciters || [])
      .filter((r) => !isExcludedReciter(r.name))
      .map((r) => {
        const moshaf = (r.moshaf || []).find((m) => Number(m.moshaf_type) === Number(rewayaId)) || r.moshaf?.[0]
        return moshaf
          ? { id: r.id, name: r.name, server: moshaf.server, surahList: String(moshaf.surah_list || '').split(',').map(Number).filter(Boolean) }
          : null
      })
      .filter(Boolean)
    qiraatReciters.value = list
    selectedQiraatReciter.value = list[0] || null
  } catch {
    qiraatReciters.value = []
    selectedQiraatReciter.value = null
  } finally {
    loadingQiraat.value = false
  }
}

const qiraatSurahs = computed(() => {
  const rec = selectedQiraatReciter.value
  if (!rec) return []
  return rec.surahList.map((num) => ({
    number: num,
    name: surahByNum(num)?.name || `سورة ${toArDigits(num)}`,
    url: `${rec.server}${String(num).padStart(3, '0')}.mp3`
  }))
})

function playQiraatSurah(s) {
  const rec = selectedQiraatReciter.value
  const rew = riwayatAudio.value.find((r) => r.id === selectedRewayaId.value)?.name || ''
  globalPlayer.play({
    id: `qiraat-${rec.id}-${s.number}`,
    title: `${s.name} — ${rew}`,
    subtitle: rec.name,
    series: { title: `${rec.name} (${rew})` },
    src: s.url,
    duration: 0,
    isLive: false
  })
}

const dlReciter = ref(qs.prefs.reciterId || 'ar.husary')
const dlJuz = ref(30)
const rangeSurah = ref(2)
const rangeFrom = ref(255)
const rangeTo = ref(257)
const rangeMsg = ref('')

const rangeSurahObj = computed(() => surahByNum(rangeSurah.value) || { number: 2, name: 'سورة البقرة', numberOfAyahs: 286, globalStart: 8 })
watch(rangeSurah, () => {
  rangeFrom.value = 1
  rangeTo.value = Math.min(10, rangeSurahObj.value.numberOfAyahs || 1)
  rangeMsg.value = ''
})
const rangeCount = computed(() => Math.max(0, (Number(rangeTo.value) || 0) - (Number(rangeFrom.value) || 0) + 1))

function triggerDownload(url, filename) {
  const a = document.createElement('a')
  a.href = url
  a.download = filename
  a.target = '_blank'
  a.rel = 'noopener'
  document.body.appendChild(a)
  a.click()
  a.remove()
}

function downloadAyahRangeMp3() {
  const s = rangeSurahObj.value
  const max = s.numberOfAyahs || 1
  const from = Math.max(1, Math.min(max, Number(rangeFrom.value) || 1))
  const to = Math.max(from, Math.min(max, Number(rangeTo.value) || from))
  if (to - from + 1 > 60) {
    rangeMsg.value = 'الحد الأقصى للدمج المباشر ٦٠ آية في المرة الواحدة.'
    return
  }
  const gFrom = (s.globalStart || 1) + (from - 1)
  const gTo = (s.globalStart || 1) + (to - 1)
  const filename = `surah-${s.number}-ayah-${from}-to-${to}.mp3`
  triggerDownload(`${API_BASE}/quran/download-range?reciter=${encodeURIComponent(dlReciter.value)}&from=${gFrom}&to=${gTo}&name=${encodeURIComponent(filename)}`, filename)
  rangeMsg.value = `بدأ تحميل ${toArDigits(to - from + 1)} آية في ملف MP3 واحد.`
}

function downloadAyahRangeText() {
  const s = rangeSurahObj.value
  const max = s.numberOfAyahs || 1
  const from = Math.max(1, Math.min(max, Number(rangeFrom.value) || 1))
  const to = Math.max(from, Math.min(max, Number(rangeTo.value) || from))
  const rMap = activeRiwayahMap.value
  const lines = [`${s.name} — من الآية ${from} إلى الآية ${to}`, '='.repeat(36)]
  for (let i = from; i <= to; i++) lines.push(`(${i}) ${rMap.get(`${s.number}:${i}`) || ''}`)
  const url = URL.createObjectURL(new Blob([lines.join('\n\n')], { type: 'text/plain;charset=utf-8' }))
  triggerDownload(url, `surah-${s.number}-ayah-${from}-${to}.txt`)
  setTimeout(() => URL.revokeObjectURL(url), 3000)
  rangeMsg.value = `تم تنزيل النص بنجاح.`
}

const dlSurahNumbers = computed(() => QURAN_JUZS.find((x) => x.juz === dlJuz.value)?.surahs || [1])

/* ==================== 5. البحث الفوري والصوتي (<10ms) ==================== */
const quranQuery = ref('')
const voiceSearching = ref(false)
const voiceSearchErr = ref('')
let voiceSearchRec = null

function stopVoiceSearch() {
  voiceSearching.value = false
  if (voiceSearchRec) {
    try { voiceSearchRec.stop() } catch {}
    voiceSearchRec = null
  }
}

function toggleVoiceSearch() {
  if (voiceSearching.value) {
    stopVoiceSearch()
    return
  }
  voiceSearchErr.value = ''
  const SpeechRec = typeof window !== 'undefined' && (window.SpeechRecognition || window.webkitSpeechRecognition)
  if (!SpeechRec) {
    voiceSearchErr.value = 'البحث الصوتي يتطلب متصفح Chrome أو Edge أو Safari.'
    return
  }
  try {
    tarteel.stopListening()
    stopRecitation()
    voiceSearchRec = new SpeechRec()
    voiceSearchRec.lang = 'ar-SA'
    voiceSearchRec.continuous = false
    voiceSearchRec.interimResults = true
    voiceSearchRec.onstart = () => { voiceSearching.value = true }
    voiceSearchRec.onresult = (ev) => {
      let txt = ''
      for (let i = 0; i < ev.results.length; i++) txt += ev.results[i][0]?.transcript || ''
      if (txt.trim()) quranQuery.value = txt.trim()
    }
    voiceSearchRec.onerror = (e) => {
      if (e.error === 'not-allowed') voiceSearchErr.value = 'يرجى السماح بالوصول إلى الميكروفون.'
      else if (e.error !== 'no-speech' && e.error !== 'aborted') voiceSearchErr.value = 'تعذّر التقاط الصوت، حاول مجددًا.'
      voiceSearching.value = false
    }
    voiceSearchRec.onend = () => { voiceSearching.value = false; voiceSearchRec = null }
    voiceSearchRec.start()
  } catch {
    voiceSearchErr.value = 'تعذّر تشغيل البحث الصوتي.'
    voiceSearching.value = false
  }
}

const searchResults = computed(() => {
  const qNorm = normalizeQuranText(quranQuery.value)
  if (qNorm.length < 2) return []
  const rMap = activeRiwayahMap.value
  const exact = []

  for (let p = 1; p <= 604 && exact.length < 50; p++) {
    for (const m of pagesMeta.value[p] || []) {
      const txt = rMap.get(m.key) || ''
      if (normalizeQuranText(txt).includes(qNorm)) {
        exact.push({ ...m, page: p, text: txt })
        if (exact.length >= 50) break
      }
    }
  }
  if (exact.length) return exact

  // مطابقة ذكية مرنة (مفيدة للبحث الصوتي عند اختلاف كلمة أو حرف واحد)
  const qWords = qNorm.split(' ').filter((w) => w.length >= 2)
  if (qWords.length < 2) return []
  const scored = []
  for (let p = 1; p <= 604; p++) {
    for (const m of pagesMeta.value[p] || []) {
      const txt = rMap.get(m.key) || ''
      const aWords = normalizeQuranText(txt).split(' ')
      let hits = 0
      for (const qw of qWords) {
        if (aWords.some((aw) => isWordMatch(qw, aw))) hits += 1
      }
      const ratio = hits / qWords.length
      if (ratio >= 0.6) {
        scored.push({ ...m, page: p, text: txt, _score: ratio })
      }
    }
  }
  scored.sort((a, b) => b._score - a._score)
  return scored.slice(0, 30)
})

function onKey(e) {
  if (drawer.value) {
    if (e.key === 'Escape') drawer.value = null
    return
  }
  if (selectedAyahKey.value && e.key === 'Escape') {
    if (popoverMaximized.value) togglePopoverMaximize()
    else selectedAyahKey.value = null
    return
  }
  const tag = e.target.tagName
  if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') return
  if (e.key === 'ArrowLeft' && currentPage.value < 604) goToPage(currentPage.value + 1)
  if (e.key === 'ArrowRight' && currentPage.value > 1) goToPage(currentPage.value - 1)
}

/* ==================== 6. تحكم حر في موضع وحجم بطاقة الآية والتفسير ==================== */
const POPOVER_STORAGE_KEY = 'basaer_ayah_popover_rect'
const popoverRect = ref({ x: 0, y: 0, w: 760, h: 420 })
const popoverReady = ref(false)
const popoverMaximized = ref(false)
const popoverSavedRect = ref(null)
const popoverDragging = ref(false)
const popoverResizing = ref(false)
const popoverCustomized = ref(false)

let activePointerMode = null // 'drag' | 'resize'
let activeResizeDir = ''
let pointerStart = { x: 0, y: 0, rectX: 0, rectY: 0, rectW: 0, rectH: 0 }

function getDefaultPopoverRect() {
  const vw = window.innerWidth
  const vh = window.innerHeight
  const pad = vw <= 640 ? 8 : 16
  const w = Math.min(760, vw - pad * 2)
  const h = Math.min(430, Math.max(260, vh - 120))
  const x = Math.round((vw - w) / 2)
  const y = Math.max(pad, Math.round(vh - h - (vw <= 640 ? 12 : 24)))
  return { x, y, w, h }
}

function clampPopoverRect(r) {
  const vw = window.innerWidth
  const vh = window.innerHeight
  const pad = vw <= 640 ? 6 : 8
  const minW = Math.min(300, vw - pad * 2)
  const minH = Math.min(230, vh - pad * 2)
  const maxW = vw - pad * 2
  const maxH = vh - pad * 2

  const w = Math.round(Math.max(minW, Math.min(maxW, r.w)))
  const h = Math.round(Math.max(minH, Math.min(maxH, r.h)))
  const x = Math.round(Math.max(pad, Math.min(vw - w - pad, r.x)))
  const y = Math.round(Math.max(pad, Math.min(vh - h - pad, r.y)))
  return { x, y, w, h }
}

function initPopoverRect() {
  if (popoverReady.value) {
    if (popoverMaximized.value) {
      const vw = window.innerWidth
      const vh = window.innerHeight
      const pad = vw <= 640 ? 8 : 16
      popoverRect.value = { x: pad, y: pad, w: vw - pad * 2, h: vh - pad * 2 }
    } else {
      popoverRect.value = clampPopoverRect(popoverRect.value)
    }
    return
  }
  try {
    const raw = localStorage.getItem(POPOVER_STORAGE_KEY)
    if (raw) {
      const parsed = JSON.parse(raw)
      if (parsed && typeof parsed.w === 'number' && typeof parsed.h === 'number') {
        popoverRect.value = clampPopoverRect(parsed)
        popoverCustomized.value = true
        popoverReady.value = true
        return
      }
    }
  } catch {}
  popoverRect.value = clampPopoverRect(getDefaultPopoverRect())
  popoverCustomized.value = false
  popoverReady.value = true
}

function persistPopoverRect() {
  if (popoverMaximized.value) return
  try {
    localStorage.setItem(POPOVER_STORAGE_KEY, JSON.stringify(popoverRect.value))
  } catch {}
}

function resetPopoverRect() {
  popoverMaximized.value = false
  popoverSavedRect.value = null
  popoverCustomized.value = false
  popoverRect.value = clampPopoverRect(getDefaultPopoverRect())
  try { localStorage.removeItem(POPOVER_STORAGE_KEY) } catch {}
}

function togglePopoverMaximize() {
  const vw = window.innerWidth
  const vh = window.innerHeight
  const pad = vw <= 640 ? 8 : 16
  if (!popoverMaximized.value) {
    popoverSavedRect.value = { ...popoverRect.value }
    popoverMaximized.value = true
    popoverRect.value = {
      x: pad,
      y: pad,
      w: vw - pad * 2,
      h: vh - pad * 2,
    }
  } else {
    popoverMaximized.value = false
    popoverRect.value = clampPopoverRect(popoverSavedRect.value || getDefaultPopoverRect())
    popoverSavedRect.value = null
  }
}

function onPopoverDragStart(e) {
  if (e.button !== undefined && e.button !== 0) return
  if (e.target.closest('button, a, input, select, textarea')) return
  if (popoverMaximized.value) return

  e.preventDefault()
  activePointerMode = 'drag'
  popoverDragging.value = true
  pointerStart = {
    x: e.clientX,
    y: e.clientY,
    rectX: popoverRect.value.x,
    rectY: popoverRect.value.y,
    rectW: popoverRect.value.w,
    rectH: popoverRect.value.h,
  }
  window.addEventListener('pointermove', onPopoverPointerMove)
  window.addEventListener('pointerup', onPopoverPointerUp)
  window.addEventListener('pointercancel', onPopoverPointerUp)
}

function onPopoverResizeStart(dir, e) {
  if (e.button !== undefined && e.button !== 0) return
  e.preventDefault()
  e.stopPropagation()

  if (popoverMaximized.value) {
    popoverMaximized.value = false
    popoverSavedRect.value = null
  }
  activePointerMode = 'resize'
  activeResizeDir = dir
  popoverResizing.value = true
  pointerStart = {
    x: e.clientX,
    y: e.clientY,
    rectX: popoverRect.value.x,
    rectY: popoverRect.value.y,
    rectW: popoverRect.value.w,
    rectH: popoverRect.value.h,
  }
  window.addEventListener('pointermove', onPopoverPointerMove)
  window.addEventListener('pointerup', onPopoverPointerUp)
  window.addEventListener('pointercancel', onPopoverPointerUp)
}

function onPopoverPointerMove(e) {
  if (!activePointerMode) return
  const dx = e.clientX - pointerStart.x
  const dy = e.clientY - pointerStart.y
  const vw = window.innerWidth
  const vh = window.innerHeight
  const pad = vw <= 640 ? 6 : 8

  if (activePointerMode === 'drag') {
    popoverCustomized.value = true
    popoverRect.value = clampPopoverRect({
      x: pointerStart.rectX + dx,
      y: pointerStart.rectY + dy,
      w: pointerStart.rectW,
      h: pointerStart.rectH,
    })
    return
  }

  if (activePointerMode === 'resize') {
    popoverCustomized.value = true
    const minW = Math.min(300, vw - pad * 2)
    const minH = Math.min(230, vh - pad * 2)
    let { rectX: x, rectY: y, rectW: w, rectH: h } = pointerStart
    const right = x + w
    const bottom = y + h

    if (activeResizeDir.includes('e')) {
      w = Math.max(minW, Math.min(vw - pad - x, w + dx))
    }
    if (activeResizeDir.includes('s')) {
      h = Math.max(minH, Math.min(vh - pad - y, h + dy))
    }
    if (activeResizeDir.includes('w')) {
      const nextX = Math.max(pad, Math.min(right - minW, x + dx))
      w = right - nextX
      x = nextX
    }
    if (activeResizeDir.includes('n')) {
      const nextY = Math.max(pad, Math.min(bottom - minH, y + dy))
      h = bottom - nextY
      y = nextY
    }

    popoverRect.value = {
      x: Math.round(x),
      y: Math.round(y),
      w: Math.round(w),
      h: Math.round(h),
    }
  }
}

function onPopoverPointerUp() {
  if (!activePointerMode) return
  activePointerMode = null
  activeResizeDir = ''
  popoverDragging.value = false
  popoverResizing.value = false
  window.removeEventListener('pointermove', onPopoverPointerMove)
  window.removeEventListener('pointerup', onPopoverPointerUp)
  window.removeEventListener('pointercancel', onPopoverPointerUp)
  persistPopoverRect()
}

function onWindowResizePopover() {
  if (!popoverReady.value) return
  if (popoverMaximized.value) {
    const vw = window.innerWidth
    const vh = window.innerHeight
    const pad = vw <= 640 ? 8 : 16
    popoverRect.value = { x: pad, y: pad, w: vw - pad * 2, h: vh - pad * 2 }
  } else {
    popoverRect.value = clampPopoverRect(popoverRect.value)
  }
}

const popoverStyle = computed(() => ({
  left: `${popoverRect.value.x}px`,
  top: `${popoverRect.value.y}px`,
  width: `${popoverRect.value.w}px`,
  height: `${popoverRect.value.h}px`,
}))

watch(selectedAyahObj, (val) => {
  if (val && typeof window !== 'undefined') initPopoverRect()
}, { immediate: true })

const routeSurahObj = computed(() => {
  const n = extractId(route.params.surah)
  if (!n || n < 1 || n > 114) return null
  return surahs.value.find((s) => s.number === n) || null
})

usePageTitle(
  () => (routeSurahObj.value ? `سورة ${routeSurahObj.value.name} — المصحف الشريف` : null),
  () => (routeSurahObj.value ? `اقرأ واستمع إلى سورة ${routeSurahObj.value.name} كاملة من المصحف الشريف بـ ٨ روايات متواترة مع التفسير الميسر.` : null)
)
useBreadcrumbJsonLd(() => (
  routeSurahObj.value
    ? [
        { name: 'المصحف الشريف', url: '/quran' },
        { name: `سورة ${routeSurahObj.value.name}`, url: slugPath('quran', routeSurahObj.value.number, `سورة ${routeSurahObj.value.name}`) },
      ]
    : [{ name: 'المصحف الشريف', url: '/quran' }]
))

watch(() => route.params.surah, (val) => {
  const n = extractId(val)
  if (!n || !surahs.value.length) return
  const s = surahs.value.find((x) => x.number === n)
  if (s) goToPage(s.startPage)
})

onMounted(async () => {
  checkAdminTarteelAccess()
  await initMushaf()
  const surahParam = extractId(route.params.surah)
  if (surahParam >= 1 && surahParam <= 114) {
    const s = surahs.value.find((x) => x.number === surahParam)
    if (s) goToPage(s.startPage)
  }
  if (qs.prefs.showTafsir) loadPageTafsirIfNeeded(currentPage.value)
  window.addEventListener('keydown', onKey)
  window.addEventListener('resize', onWindowResizePopover)
})
onBeforeUnmount(() => {
  stopRecitation()
  stopVoiceSearch()
  onPopoverPointerUp()
  window.removeEventListener('keydown', onKey)
  window.removeEventListener('resize', onWindowResizePopover)
})
</script>

<template>
  <div class="page quran-page">
    <!-- شريط واحد هادئ ونظيف فقط فوق ورقة المصحف -->
    <header class="mushaf-bar">
      <button type="button" class="index-btn" @click="openDrawer('index')">
        <i class="ti ti-list-search" aria-hidden="true"></i>
        <span class="ib-txt">
          <strong>{{ pageSurahs[0] || 'المصحف الشريف' }}</strong>
          <small>صفحة {{ toArDigits(currentPage) }} · الجزء {{ toArDigits(pageJuz) }}</small>
        </span>
        <i class="ti ti-chevron-down" aria-hidden="true"></i>
      </button>

      <select v-model="qs.prefs.riwayahId" class="riwayah-sel" aria-label="اختر الرواية">
        <option v-for="rw in READING_RIWAYAT" :key="rw.id" :value="rw.id">
          رواية {{ rw.short }}
        </option>
      </select>

      <div class="quick-pager" role="group" aria-label="تقليب الصفحات السريع">
        <button
          type="button"
          class="qp-btn"
          title="الصفحة السابقة"
          aria-label="الصفحة السابقة"
          :disabled="currentPage <= 1"
          @click="goToPage(currentPage - 1, null, false, { scrollTop: false })"
        >
          <i class="ti ti-chevron-right" aria-hidden="true"></i>
        </button>
        <button type="button" class="qp-num" title="انتقال لصفحة" @click="openDrawer('index')">
          {{ toArDigits(currentPage) }}
        </button>
        <button
          type="button"
          class="qp-btn"
          title="الصفحة التالية"
          aria-label="الصفحة التالية"
          :disabled="currentPage >= 604"
          @click="goToPage(currentPage + 1, null, false, { scrollTop: false })"
        >
          <i class="ti ti-chevron-left" aria-hidden="true"></i>
        </button>
      </div>

      <div class="bar-acts">
        <button
          v-if="canUseTarteel"
          type="button"
          class="icon-pill"
          :class="{ on: tarteel.enabled.value }"
          :title="tarteel.enabled.value ? 'إنهاء وضع التسميع والحفظ' : 'وضع التسميع والحفظ (ترتيل AI)'"
          @click="toggleTarteelMode"
        >
          <i class="ti ti-microphone"></i>
          <span class="hide-xs">تسميع</span>
        </button>

        <button
          type="button"
          class="icon-pill"
          :class="{ on: isReciting }"
          :title="isReciting ? 'إيقاف التلاوة' : 'استماع للصفحة'"
          @click="toggleRecitation"
        >
          <i class="ti" :class="isReciting ? 'ti-player-pause' : 'ti-player-play'"></i>
          <span class="hide-xs">{{ isReciting ? 'إيقاف' : 'استماع' }}</span>
        </button>

        <button
          type="button"
          class="icon-pill"
          :class="{ on: drawer === 'downloads' }"
          title="التحميل وصوتيات القراءات"
          @click="openDrawer('downloads')"
        >
          <i class="ti ti-download"></i>
          <span class="hide-xs">تحميل</span>
        </button>

        <button
          type="button"
          class="icon-pill"
          :class="{ on: focusMode }"
          title="وضع القراءة المركّز"
          aria-label="وضع القراءة المركّز"
          @click="toggleFocusMode"
        >
          <i class="ti" :class="focusMode ? 'ti-minimize' : 'ti-maximize'"></i>
        </button>

        <button
          type="button"
          class="icon-pill"
          :class="{ on: drawer === 'settings' }"
          title="إعدادات القراءة والتلاوة"
          aria-label="إعدادات القراءة"
          @click="openDrawer('settings')"
        >
          <i class="ti ti-adjustments-horizontal"></i>
        </button>
      </div>
    </header>

    <div v-if="riwayahSwitching" class="subtle-banner">جاري التبديل إلى الرواية المختارة...</div>

    <TarteelDock
      v-if="canUseTarteel && tarteel.enabled.value && !initLoading && !initError"
      :tarteel="tarteel"
      :current-page="currentPage"
      @play-ayah-key="playAyahByKey"
      @next-page="goToPage(currentPage + 1)"
      @jump-page="(pg, key) => goToPage(pg, key || null)"
    />

    <!-- ورقة المصحف (90% من الشاشة — هادئة وفورية بدون أي زحمة) -->
    <div v-if="initLoading" class="empty">جاري تجهيز المصحف للمرة الأولى (بعدها التقليب فوري بدون تحميل)...</div>
    <div v-else-if="initError" class="empty">
      <p>{{ initError }}</p>
      <button type="button" class="btn btn-primary" style="margin-top:10px" @click="initMushaf">إعادة المحاولة</button>
    </div>

    <article
      v-else
      class="mushaf-sheet"
      :class="[`theme-${qs.prefs.theme}`, { 'ornate-frame': qs.prefs.ornateFrame !== false }]"
      :style="{ '--quran-font': `'${activeRiwayahFont}', 'UthmanicHafs', serif` }"
      @touchstart.passive="onTouchStart"
      @touchend.passive="onTouchEnd"
    >
      <template v-if="qs.prefs.viewMode === 'mushaf'">
        <div v-for="block in pageBlocks" :key="`${block.surahNumber}-${block.items[0]?.numberInSurah}`" class="mushaf-block">
          <div v-if="block.startsAtOne" class="surah-banner">
            <span class="s-meta">{{ block.revelationType === 'Meccan' ? 'مكية' : 'مدنية' }}</span>
            <h2>{{ block.surahName }}</h2>
            <span class="s-meta">سورة {{ toArDigits(block.surahNumber) }}</span>
          </div>
          <p v-if="block.startsAtOne && block.surahNumber !== 1 && block.surahNumber !== 9" class="basmala">
            بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ
          </p>

          <div class="mushaf-flow" :class="{ 'tarteel-active': tarteel.enabled.value }" :style="{ fontSize: qs.prefs.fontSize + 'px' }">
            <span
              v-for="a in block.items"
              :id="`ayah-${a.key}`"
              :key="a.key"
              class="ayah-inline"
              :class="{
                active: playingAyahIdx === a.pageIdx,
                selected: !tarteel.enabled.value && selectedAyahKey === a.key,
                marked: qs.isBookmarked(a.surahNumber, a.numberInSurah)
              }"
              @click="!tarteel.enabled.value && (selectedAyahKey = selectedAyahKey === a.key ? null : a.key)"
            >
              <template v-if="tarteel.enabled.value">
                <template v-for="tok in (tarteel.tokensByAyah.value.get(a.key) || [])" :key="tok.id">
                  <span
                    class="t-word"
                    :class="[
                      tarteel.isWordVisible(tok) ? 't-vis' : 't-hidden',
                      tarteel.wordStates.value[tok.idx] ? `t-${tarteel.wordStates.value[tok.idx]}` : '',
                      { 't-cursor': tarteel.cursor.value === tok.idx }
                    ]"
                    :title="tarteel.isWordVisible(tok) ? 'اضغط للبدء من هذه الكلمة' : 'اضغط للتلميح وكشف الكلمة'"
                    @click.stop="tarteel.onClickWord(tok.idx)"
                  >{{ tok.raw }}</span>{{ ' ' }}
                </template>
              </template>
              <template v-else>{{ a.text }}</template>
              <span class="ayah-end">﴿{{ toArDigits(a.numberInSurah) }}﴾</span>
            </span>
          </div>
        </div>

        <!-- بطاقة الآية عند الضغط عليها (قابلة للسحب وتغيير الحجم) -->
        <div
          v-if="selectedAyahObj"
          class="ayah-popover"
          :class="{
            'is-dragging': popoverDragging,
            'is-resizing': popoverResizing,
            'is-maximized': popoverMaximized
          }"
          :style="popoverStyle"
        >
          <!-- مقابض تغيير الحجم من الحواف والزوايا -->
          <div class="ap-resize n" @pointerdown="onPopoverResizeStart('n', $event)" aria-hidden="true"></div>
          <div class="ap-resize s" @pointerdown="onPopoverResizeStart('s', $event)" aria-hidden="true"></div>
          <div class="ap-resize e" @pointerdown="onPopoverResizeStart('e', $event)" aria-hidden="true"></div>
          <div class="ap-resize w" @pointerdown="onPopoverResizeStart('w', $event)" aria-hidden="true"></div>
          <div class="ap-resize ne" @pointerdown="onPopoverResizeStart('ne', $event)" aria-hidden="true"></div>
          <div class="ap-resize nw" @pointerdown="onPopoverResizeStart('nw', $event)" aria-hidden="true"></div>
          <div class="ap-resize se" @pointerdown="onPopoverResizeStart('se', $event)" aria-hidden="true"></div>
          <div class="ap-resize sw" @pointerdown="onPopoverResizeStart('sw', $event)" title="اسحب لتغيير الحجم" aria-hidden="true">
            <span class="ap-resize-grip"></span>
          </div>

          <!-- مقبض سحب علوي واضح -->
          <div
            class="ap-drag-bar"
            title="اسحب لتحريك النافذة · نقرتان للتكبير"
            @pointerdown="onPopoverDragStart"
            @dblclick="togglePopoverMaximize"
          >
            <span class="ap-drag-pill" aria-hidden="true"></span>
          </div>

          <div
            class="ap-head"
            @pointerdown="onPopoverDragStart"
            @dblclick="togglePopoverMaximize"
          >
            <div class="ap-title-nav">
              <i class="ti ti-grip-vertical ap-grip-ico" aria-hidden="true" title="اسحب لتحريك النافذة"></i>
              <button
                type="button"
                class="mini-btn sm"
                aria-label="الآية السابقة"
                :disabled="pageAyahs.findIndex(x => x.key === selectedAyahObj.key) <= 0"
                @click="selectAdjacentAyah(-1)"
              >
                <i class="ti ti-chevron-right"></i>
              </button>
              <strong>{{ selectedAyahObj.surahName }} — آية {{ toArDigits(selectedAyahObj.numberInSurah) }}</strong>
              <button
                type="button"
                class="mini-btn sm"
                aria-label="الآية التالية"
                :disabled="pageAyahs.findIndex(x => x.key === selectedAyahObj.key) >= pageAyahs.length - 1"
                @click="selectAdjacentAyah(1)"
              >
                <i class="ti ti-chevron-left"></i>
              </button>
            </div>
            <div class="ap-win-acts">
              <button
                v-if="popoverCustomized && !popoverMaximized"
                type="button"
                class="mini-btn sm"
                aria-label="إعادة الموضع والحجم الافتراضي"
                title="إعادة الموضع والحجم الافتراضي"
                @click="resetPopoverRect"
              >
                <i class="ti ti-restore"></i>
              </button>
              <button
                type="button"
                class="mini-btn sm"
                :aria-label="popoverMaximized ? 'استعادة الحجم' : 'تكبير الشاشة'"
                :title="popoverMaximized ? 'استعادة الحجم' : 'تكبير الشاشة'"
                @click="togglePopoverMaximize"
              >
                <i class="ti" :class="popoverMaximized ? 'ti-minimize' : 'ti-maximize'"></i>
              </button>
              <button type="button" class="mini-btn sm" aria-label="إغلاق" title="إغلاق" @click="selectedAyahKey = null">
                <i class="ti ti-x"></i>
              </button>
            </div>
          </div>
          <div class="ap-actions">
            <button type="button" class="pill-btn on" @click="playAyahAt(pageAyahs.findIndex(x => x.key === selectedAyahObj.key))">
              <i class="ti ti-player-play"></i> تلاوة
            </button>
            <button
              type="button"
              class="pill-btn"
              :class="{ on: qs.isBookmarked(selectedAyahObj.surahNumber, selectedAyahObj.numberInSurah) }"
              @click="qs.toggleBookmark({ surah: selectedAyahObj.surahNumber, surahName: selectedAyahObj.surahName, ayah: selectedAyahObj.numberInSurah, page: currentPage, text: selectedAyahObj.text })"
            >
              <i class="ti ti-bookmark"></i> {{ qs.isBookmarked(selectedAyahObj.surahNumber, selectedAyahObj.numberInSurah) ? 'محفوظة' : 'علامة' }}
            </button>
            <button type="button" class="pill-btn" @click="shareAyahCard(selectedAyahObj)">
              <i class="ti ti-photo-share"></i> بطاقة
            </button>
            <button type="button" class="pill-btn" @click="copyAyah(selectedAyahObj)">
              <i class="ti" :class="copiedAyah === selectedAyahObj.key ? 'ti-check' : 'ti-copy'"></i> نسخ
            </button>
            <button type="button" class="pill-btn" @click="shareAyah(selectedAyahObj)">
              <i class="ti ti-share"></i> مشاركة
            </button>
          </div>

          <!-- شريط التنقل والمقارنة الفوري بين التفاسير -->
          <div class="taf-switcher" role="group" aria-label="اختر التفسير">
            <button
              v-for="t in QURAN_TAFSIRS"
              :key="t.id"
              type="button"
              class="taf-chip"
              :class="{ on: isTafsirActive(t.id) }"
              @click="onTapTafsir(t.id)"
            >
              <i v-if="qs.prefs.tafsirCompare && isTafsirActive(t.id)" class="ti ti-check" aria-hidden="true"></i>
              <span>{{ t.short || t.name }}</span>
            </button>
            <button
              type="button"
              class="taf-chip mode-btn"
              :class="{ on: qs.prefs.tafsirCompare }"
              :title="qs.prefs.tafsirCompare ? 'إيقاف عرض أكثر من تفسير' : 'عرض ومقارنة أكثر من تفسير معًا'"
              @click="toggleTafsirCompare"
            >
              <i class="ti ti-columns-2" aria-hidden="true"></i>
              <span>{{ qs.prefs.tafsirCompare ? 'مقارنة مفعّلة' : '+ مقارنة' }}</span>
            </button>
          </div>

          <div v-if="tafsirLoading && !selectedAyahObj.tafsirs.length" class="ap-tafsir-loading">
            جاري تحميل التفسير...
          </div>
          <div v-else-if="selectedAyahObj.tafsirs.length" class="ap-tafsirs-wrap" :class="{ multi: selectedAyahObj.tafsirs.length > 1 }">
            <div v-for="tf in selectedAyahObj.tafsirs" :key="tf.id" class="ap-tafsir">
              <div class="ap-taf-head">
                <small>{{ tf.name }}</small>
                <span v-if="tafsirLoading" class="taf-spin">جاري التحديث...</span>
              </div>
              <p>{{ tf.text }}</p>
            </div>
          </div>
        </div>
      </template>

      <!-- وضع آية بآية مع التفسير -->
      <div v-else class="verses-list">
        <!-- شريط تحكم فوري في التفاسير داخل وضع الآيات -->
        <div class="verses-taf-bar">
          <button
            type="button"
            class="taf-chip"
            :class="{ on: qs.prefs.showTafsir }"
            @click="qs.prefs.showTafsir = !qs.prefs.showTafsir"
          >
            <i class="ti ti-book" aria-hidden="true"></i>
            <span>{{ qs.prefs.showTafsir ? 'التفسير مفعّل' : 'إظهار التفسير' }}</span>
          </button>

          <template v-if="qs.prefs.showTafsir">
            <button
              v-for="t in QURAN_TAFSIRS"
              :key="t.id"
              type="button"
              class="taf-chip"
              :class="{ on: isTafsirActive(t.id) }"
              @click="onTapTafsir(t.id)"
            >
              <i v-if="qs.prefs.tafsirCompare && isTafsirActive(t.id)" class="ti ti-check" aria-hidden="true"></i>
              <span>{{ t.short || t.name }}</span>
            </button>
            <button
              type="button"
              class="taf-chip mode-btn"
              :class="{ on: qs.prefs.tafsirCompare }"
              @click="toggleTafsirCompare"
            >
              <i class="ti ti-columns-2" aria-hidden="true"></i>
              <span>{{ qs.prefs.tafsirCompare ? 'مقارنة مفعّلة' : '+ مقارنة' }}</span>
            </button>
          </template>
        </div>

        <div
          v-for="(a, idx) in pageAyahs"
          :id="`ayah-${a.key}`"
          :key="a.key"
          class="verse-card"
          :class="{ active: playingAyahIdx === idx }"
        >
          <div class="vc-top">
            <span class="vc-num">{{ a.surahName }} · آية {{ toArDigits(a.numberInSurah) }}</span>
            <div class="vc-acts">
              <button type="button" class="vc-btn" title="تلاوة" @click="playAyahAt(idx)">
                <i class="ti" :class="playingAyahIdx === idx && isReciting ? 'ti-player-pause' : 'ti-player-play'"></i>
              </button>
              <button
                type="button"
                class="vc-btn"
                :class="{ on: qs.isBookmarked(a.surahNumber, a.numberInSurah) }"
                :aria-label="qs.isBookmarked(a.surahNumber, a.numberInSurah) ? 'إزالة العلامة' : 'حفظ علامة'"
                @click="qs.toggleBookmark({ surah: a.surahNumber, surahName: a.surahName, ayah: a.numberInSurah, page: currentPage, text: a.text })"
              >
                <i class="ti" :class="qs.isBookmarked(a.surahNumber, a.numberInSurah) ? 'ti-bookmark-check' : 'ti-bookmark'"></i>
              </button>
              <button type="button" class="vc-btn" title="بطاقة صورة" aria-label="مشاركة الآية كبطاقة صورة" @click="shareAyahCard(a)"><i class="ti ti-photo-share"></i></button>
              <button type="button" class="vc-btn" aria-label="نسخ الآية" @click="copyAyah(a)"><i class="ti ti-copy"></i></button>
            </div>
          </div>
          <p class="vc-text" :style="{ fontSize: qs.prefs.fontSize + 'px' }">
            <template v-if="tarteel.enabled.value">
              <template v-for="tok in (tarteel.tokensByAyah.value.get(a.key) || [])" :key="tok.id">
                <span
                  class="t-word"
                  :class="[
                    tarteel.isWordVisible(tok) ? 't-vis' : 't-hidden',
                    tarteel.wordStates.value[tok.idx] ? `t-${tarteel.wordStates.value[tok.idx]}` : '',
                    { 't-cursor': tarteel.cursor.value === tok.idx }
                  ]"
                  @click.stop="tarteel.onClickWord(tok.idx)"
                >{{ tok.raw }}</span>{{ ' ' }}
              </template>
            </template>
            <template v-else>{{ a.text }}</template>
            <span class="ayah-end">﴿{{ toArDigits(a.numberInSurah) }}﴾</span>
          </p>
          <div v-if="qs.prefs.showTafsir && a.tafsirs.length" class="vc-tafsirs" :class="{ multi: a.tafsirs.length > 1 }">
            <div v-for="tf in a.tafsirs" :key="tf.id" class="vc-tafsir-item">
              <span class="vc-taf-lbl">{{ tf.name }}</span>
              <p class="vc-tafsir">{{ tf.text }}</p>
            </div>
          </div>
        </div>
      </div>

      <!-- شريط تقليب الصفحات النظيف -->
      <footer class="page-nav">
        <button type="button" class="nav-btn" :disabled="currentPage <= 1" @click="goToPage(currentPage - 1)">
          <i class="ti ti-chevron-right"></i> السابقة
        </button>
        <span class="page-badge">{{ toArDigits(currentPage) }} / ٦٠٤</span>
        <button type="button" class="nav-btn primary" :disabled="currentPage >= 604" @click="goToPage(currentPage + 1)">
          التالية <i class="ti ti-chevron-left"></i>
        </button>
      </footer>
    </article>

    <!-- ==================== الأدراج النظيفة عند الطلب فقط ==================== -->
    <Transition name="fade">
      <div v-if="drawer" class="drawer-backdrop" @click="drawer = null"></div>
    </Transition>

    <Transition name="slide-up">
      <aside v-if="drawer" class="drawer-panel" role="dialog" aria-modal="true">
        <div class="d-head">
          <strong>
            {{ drawer === 'index' ? 'فهرس المصحف والبحث' : drawer === 'settings' ? 'إعدادات القراءة والتلاوة' : 'التحميل وصوتيات القراءات' }}
          </strong>
          <button type="button" class="mini-btn" aria-label="إغلاق" @click="drawer = null"><i class="ti ti-x"></i></button>
        </div>

        <!-- 1. درج الفهرس (السور / الأجزاء / البحث / العلامات / رقم الصفحة) -->
        <div v-if="drawer === 'index'" class="d-body">
          <form class="jump-row" @submit.prevent="goToPage(pageInput)">
            <input v-model.number="pageInput" type="number" min="1" max="604" class="d-input" placeholder="رقم الصفحة (١–٦٠٤)" />
            <button type="submit" class="btn btn-primary">انتقال</button>
          </form>

          <div class="d-tabs">
            <button :class="{ on: indexTab === 'surahs' }" @click="indexTab = 'surahs'">السور</button>
            <button :class="{ on: indexTab === 'juzs' }" @click="indexTab = 'juzs'">الأجزاء</button>
            <button :class="{ on: indexTab === 'search' }" @click="indexTab = 'search'">بحث فوري</button>
            <button :class="{ on: indexTab === 'bookmarks' }" @click="indexTab = 'bookmarks'">العلامات ({{ toArDigits(qs.bookmarks.length) }})</button>
          </div>

          <template v-if="indexTab === 'surahs'">
            <input v-model="surahSearch" type="search" class="d-input" placeholder="ابحث باسم السورة..." />
            <div class="d-list">
              <button v-for="s in filteredSurahs" :key="s.number" type="button" class="d-row" @click="openSurahPage(s.number)">
                <span class="sc-num">{{ toArDigits(s.number) }}</span>
                <span class="dr-info"><strong>{{ s.name }}</strong><small>{{ toArDigits(s.numberOfAyahs) }} آية · ص {{ toArDigits(s.startPage) }}</small></span>
              </button>
            </div>
          </template>

          <div v-else-if="indexTab === 'juzs'" class="d-list">
            <button v-for="j in QURAN_JUZS" :key="j.juz" type="button" class="d-row" @click="openJuzPage(j.juz)">
              <span class="sc-num">{{ toArDigits(j.juz) }}</span>
              <span class="dr-info"><strong>{{ j.name }}</strong><small>صفحة {{ toArDigits(JUZ_START_PAGES[j.juz - 1]) }}</small></span>
            </button>
          </div>

          <template v-else-if="indexTab === 'search'">
            <div class="voice-search-row">
              <input v-model="quranQuery" type="search" class="d-input" :placeholder="canUseTarteel ? 'اكتب أو انطق جزءًا من أي آية...' : 'اكتب كلمة للبحث الفوري في كامل القرآن...'" />
              <button
                v-if="canUseTarteel"
                type="button"
                class="vs-mic-btn"
                :class="{ active: voiceSearching }"
                :title="voiceSearching ? 'إيقاف البحث الصوتي' : 'ابحث بصوتك في كامل القرآن'"
                :aria-label="voiceSearching ? 'إيقاف البحث الصوتي' : 'بحث صوتي'"
                @click="toggleVoiceSearch"
              >
                <i class="ti" :class="voiceSearching ? 'ti-player-stop' : 'ti-microphone'"></i>
              </button>
            </div>
            <p v-if="voiceSearching" class="vs-hint"><i class="ti ti-wave-sine"></i> تكلّم بجزء من الآية الآن...</p>
            <p v-else-if="voiceSearchErr" class="vs-err">{{ voiceSearchErr }}</p>
            <div class="d-list">
              <button v-for="m in searchResults" :key="m.key" type="button" class="d-row col" @click="goToPage(m.page, m.key)">
                <p class="res-text">{{ m.text }}</p>
                <small>{{ m.surahName }} · آية {{ toArDigits(m.numberInSurah) }} · ص {{ toArDigits(m.page) }}</small>
              </button>
            </div>
          </template>

          <div v-else class="d-list">
            <div v-if="!qs.bookmarks.length" class="empty">لا توجد علامات محفوظة بعد.</div>
            <div v-for="b in qs.bookmarks" :key="b.key" class="d-row">
              <button type="button" class="dr-info" style="text-align:right;flex:1" @click="openSurahPage(b.surah, b.ayah)">
                <strong>{{ b.surahName }} — آية {{ toArDigits(b.ayah) }}</strong>
                <small>{{ b.text }}</small>
              </button>
              <button type="button" class="mini-btn" @click="qs.removeBookmark(b.key)"><i class="ti ti-trash"></i></button>
            </div>
          </div>
        </div>

        <!-- 2. درج الإعدادات -->
        <div v-else-if="drawer === 'settings'" class="d-body">
          <div class="s-group">
            <label>طريقة العرض</label>
            <div class="seg full">
              <button :class="{ on: qs.prefs.viewMode === 'mushaf' }" @click="qs.prefs.viewMode = 'mushaf'">صفحة مصحف متصلة</button>
              <button :class="{ on: qs.prefs.viewMode === 'verses' }" @click="qs.prefs.viewMode = 'verses'">آية بآية مع التفسير</button>
            </div>
          </div>

          <div class="s-group">
            <label>تصميم ولون الصفحة</label>
            <div class="seg full" style="flex-wrap:wrap">
              <button :class="{ on: qs.prefs.theme === 'paper' }" @click="qs.prefs.theme = 'paper'">مصحف المدينة</button>
              <button :class="{ on: qs.prefs.theme === 'azhari' }" @click="qs.prefs.theme = 'azhari'">أزهري</button>
              <button :class="{ on: qs.prefs.theme === 'light' }" @click="qs.prefs.theme = 'light'">أبيض نقي</button>
              <button :class="{ on: qs.prefs.theme === 'amber' }" @click="qs.prefs.theme = 'amber'">عنبر دافئ</button>
              <button :class="{ on: qs.prefs.theme === 'dark' }" @click="qs.prefs.theme = 'dark'">ليلي مريح</button>
            </div>
          </div>

          <div class="s-group">
            <div style="display:flex;align-items:center;justify-content:space-between;gap:8px">
              <label>إطار وزخرفة المصحف الكلاسيكية</label>
              <button type="button" class="pill-btn" :class="{ on: qs.prefs.ornateFrame !== false }" @click="qs.prefs.ornateFrame = qs.prefs.ornateFrame === false">
                {{ qs.prefs.ornateFrame !== false ? 'مُفعّل' : 'مخفي' }}
              </button>
            </div>
          </div>

          <div class="s-group">
            <label>حجم الخط: {{ toArDigits(qs.prefs.fontSize) }}</label>
            <input v-model.number="qs.prefs.fontSize" type="range" min="20" max="42" step="2" style="width:100%" />
          </div>

          <div class="s-group">
            <label>القارئ (للتلاوة المتزامنة)</label>
            <select v-model="qs.prefs.reciterId" class="d-input">
              <option v-for="r in QURAN_RECITERS" :key="r.id" :value="r.id">{{ r.name }}</option>
            </select>
          </div>

          <div class="s-group">
            <div style="display:flex;align-items:center;justify-content:space-between;gap:8px">
              <label>التفسير</label>
              <button type="button" class="pill-btn" :class="{ on: qs.prefs.showTafsir }" @click="qs.prefs.showTafsir = !qs.prefs.showTafsir">
                {{ qs.prefs.showTafsir ? 'مُفعّل في وضع الآيات' : 'مخفي في وضع الآيات' }}
              </button>
            </div>
            <div class="seg full">
              <button type="button" :class="{ on: !qs.prefs.tafsirCompare }" @click="qs.prefs.tafsirCompare = false">تفسير واحد (تنقل سريع)</button>
              <button type="button" :class="{ on: qs.prefs.tafsirCompare }" @click="toggleTafsirCompare">أكثر من تفسير (مقارنة)</button>
            </div>
            <div class="taf-switcher" style="flex-wrap:wrap">
              <button
                v-for="t in QURAN_TAFSIRS"
                :key="t.id"
                type="button"
                class="taf-chip"
                :class="{ on: isTafsirActive(t.id) }"
                @click="onTapTafsir(t.id)"
              >
                <i v-if="qs.prefs.tafsirCompare && isTafsirActive(t.id)" class="ti ti-check" aria-hidden="true"></i>
                <span>{{ t.name }}</span>
              </button>
            </div>
          </div>

          <div class="s-group">
            <label>تكرار الآية للحفظ</label>
            <div class="seg full">
              <button :class="{ on: qs.prefs.repeatCount === 1 }" @click="qs.prefs.repeatCount = 1">مرة</button>
              <button :class="{ on: qs.prefs.repeatCount === 3 }" @click="qs.prefs.repeatCount = 3">٣ مرات</button>
              <button :class="{ on: qs.prefs.repeatCount === 5 }" @click="qs.prefs.repeatCount = 5">٥ مرات</button>
              <button :class="{ on: qs.prefs.repeatCount === 0 }" @click="qs.prefs.repeatCount = 0">مستمر ∞</button>
            </div>
          </div>
        </div>

        <!-- 3. درج التحميل وصوتيات القراءات -->
        <div v-else-if="drawer === 'downloads'" class="d-body">
          <div class="d-tabs">
            <button :class="{ on: dlTab === 'range' }" @click="dlTab = 'range'">من آية إلى آية</button>
            <button :class="{ on: dlTab === 'juz' }" @click="dlTab = 'juz'">أجزاء وسور</button>
            <button :class="{ on: dlTab === 'qiraat' }" @click="dlTab = 'qiraat'; !riwayatAudio.length && loadRiwayatAudio()">صوتيات ٢٠ رواية</button>
          </div>

          <template v-if="dlTab === 'range'">
            <div class="s-group">
              <label>القارئ</label>
              <select v-model="dlReciter" class="d-input">
                <option v-for="r in QURAN_RECITERS" :key="r.id" :value="r.id">{{ r.name }}</option>
              </select>
            </div>
            <div class="s-group">
              <label>السورة</label>
              <select v-model.number="rangeSurah" class="d-input">
                <option v-for="s in surahs" :key="s.number" :value="s.number">{{ toArDigits(s.number) }}. {{ s.name }} ({{ toArDigits(s.numberOfAyahs) }} آية)</option>
              </select>
            </div>
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px">
              <div class="s-group"><label>من آية</label><input v-model.number="rangeFrom" type="number" min="1" :max="rangeSurahObj.numberOfAyahs" class="d-input" /></div>
              <div class="s-group"><label>إلى آية</label><input v-model.number="rangeTo" type="number" :min="rangeFrom" :max="rangeSurahObj.numberOfAyahs" class="d-input" /></div>
            </div>
            <div style="display:flex;gap:8px;flex-wrap:wrap">
              <button type="button" class="btn btn-primary" :disabled="rangeCount <= 0" @click="downloadAyahRangeMp3">
                <i class="ti ti-download"></i> تحميل MP3 مدمج ({{ toArDigits(rangeCount) }} آية)
              </button>
              <button type="button" class="btn btn-soft" :disabled="rangeCount <= 0" @click="downloadAyahRangeText">
                <i class="ti ti-file-text"></i> نص TXT
              </button>
            </div>
            <p v-if="rangeMsg" class="subtle-banner">{{ rangeMsg }}</p>
          </template>

          <template v-else-if="dlTab === 'juz'">
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px">
              <select v-model="dlReciter" class="d-input">
                <option v-for="r in QURAN_RECITERS" :key="r.id" :value="r.id">{{ r.name }}</option>
              </select>
              <select v-model.number="dlJuz" class="d-input">
                <option v-for="j in QURAN_JUZS" :key="j.juz" :value="j.juz">{{ toArDigits(j.juz) }}. {{ j.name }}</option>
              </select>
            </div>
            <div class="d-list">
              <div v-for="sNum in dlSurahNumbers" :key="sNum" class="d-row">
                <span class="sc-num">{{ toArDigits(sNum) }}</span>
                <span class="dr-info"><strong>{{ surahByNum(sNum)?.name || `سورة ${sNum}` }}</strong></span>
                <a :href="surahMp3Url(dlReciter, sNum)" target="_blank" rel="noopener" download class="pill-btn on"><i class="ti ti-download"></i> MP3</a>
              </div>
            </div>
          </template>

          <template v-else>
            <select :value="selectedRewayaId" class="d-input" @change="loadQiraatReciters(Number($event.target.value))">
              <option v-for="rw in riwayatAudio" :key="rw.id" :value="rw.id">{{ rw.name }}</option>
            </select>
            <select :value="selectedQiraatReciter?.id || ''" class="d-input" @change="selectedQiraatReciter = qiraatReciters.find(r => r.id === Number($event.target.value))">
              <option v-for="r in qiraatReciters" :key="r.id" :value="r.id">{{ r.name }}</option>
            </select>
            <div v-if="loadingQiraat" class="empty">جاري تحميل الرواية...</div>
            <div v-else class="d-list">
              <div v-for="s in qiraatSurahs" :key="s.number" class="d-row">
                <span class="sc-num">{{ toArDigits(s.number) }}</span>
                <span class="dr-info"><strong>{{ s.name }}</strong></span>
                <button type="button" class="pill-btn" @click="playQiraatSurah(s)"><i class="ti ti-player-play"></i></button>
                <a :href="s.url" target="_blank" rel="noopener" download class="pill-btn on"><i class="ti ti-download"></i></a>
              </div>
            </div>
          </template>
        </div>
      </aside>
    </Transition>
  </div>
</template>

<style scoped>
.quran-page { gap: 14px; padding-top: 16px; }

/* شريط واحد نظيف ومثبّت للتقليب السريع */
.mushaf-bar {
  position: sticky;
  top: 8px;
  z-index: 14;
  display: flex; align-items: center; gap: 10px; flex-wrap: wrap;
  padding: 10px 12px; border-radius: var(--radius);
  background: color-mix(in srgb, var(--card) 92%, transparent);
  backdrop-filter: saturate(1.6) blur(14px);
  -webkit-backdrop-filter: saturate(1.6) blur(14px);
  border: 1px solid var(--border); box-shadow: var(--shadow-sm);
  max-width: 820px; width: 100%; margin: 0 auto;
}
.quick-pager {
  display: inline-flex;
  align-items: center;
  gap: 2px;
  padding: 3px;
  border-radius: 999px;
  background: var(--surface);
  border: 1px solid var(--border);
}
.qp-btn {
  width: 34px;
  height: 34px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  font-size: 18px;
  color: var(--text);
  transition: background 0.14s ease, color 0.14s ease;
}
.qp-btn:hover:not(:disabled) { background: var(--primary); color: var(--on-primary); }
.qp-btn:disabled { opacity: 0.3; cursor: not-allowed; }
.qp-num {
  min-width: 34px;
  height: 34px;
  padding: 0 6px;
  font-size: 13.5px;
  font-weight: 700;
  color: var(--primary);
  font-variant-numeric: tabular-nums;
}
.index-btn {
  display: flex; align-items: center; gap: 10px;
  padding: 6px 12px; border-radius: 10px; background: var(--surface);
  flex: 1; min-width: 170px; text-align: right; transition: background .15s ease;
}
.index-btn:hover { background: var(--surface-2); }
.index-btn .ti { font-size: 19px; color: var(--primary); }
.ib-txt { display: flex; flex-direction: column; flex: 1; min-width: 0; line-height: 1.3; }
.ib-txt strong { font-size: 15px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ib-txt small { font-size: 12px; color: var(--text-3); }

.riwayah-sel {
  height: 40px; padding: 0 12px; border-radius: 10px;
  border: 1px solid var(--border); background: var(--surface); color: var(--text);
  font-family: inherit; font-size: 13.5px; font-weight: 600;
}
.bar-acts { display: flex; align-items: center; gap: 6px; }
.icon-pill {
  display: inline-flex; align-items: center; gap: 5px;
  height: 40px; padding: 0 12px; border-radius: 10px;
  background: var(--surface); color: var(--text-2); font-size: 13.5px; font-weight: 500;
  transition: .15s var(--ease);
}
.icon-pill:hover { background: var(--surface-2); color: var(--text); }
.icon-pill.on { background: var(--primary); color: var(--on-primary); }
.icon-pill .ti { font-size: 19px; }

.subtle-banner {
  max-width: 820px; width: 100%; margin: 0 auto; text-align: center;
  font-size: 13px; color: var(--primary); background: var(--primary-soft);
  padding: 7px 12px; border-radius: 10px;
}

/* ورقة المصحف الهادئة */
.mushaf-sheet {
  border-radius: 20px; padding: 28px 30px; border: 1px solid var(--border);
  display: flex; flex-direction: column; gap: 20px;
  max-width: 820px; width: 100%; margin: 0 auto;
  box-shadow: var(--shadow-md);
  overflow-anchor: none;
}
.mushaf-sheet.theme-light { background: #ffffff; color: #1b2420; }
.mushaf-sheet.theme-paper { background: #fbf6e9; color: #1d1812; border-color: #d8c398; }
.mushaf-sheet.theme-azhari { background: #f2f7f4; color: #122620; border-color: #a8cfc0; }
.mushaf-sheet.theme-amber { background: #f3e7d0; color: #2a1e12; border-color: #cfb07c; }
.mushaf-sheet.theme-dark { background: #101916; color: #e9f0ec; border-color: #273530; }
.mushaf-sheet.ornate-frame {
  position: relative;
  border-radius: 12px;
  border: 2px solid #b08436;
  outline: 6px solid rgba(176, 132, 54, 0.14);
  outline-offset: -8px;
  box-shadow:
    inset 0 0 0 8px rgba(244, 232, 205, 0.55),
    inset 0 0 0 9.5px rgba(30, 91, 72, 0.65),
    inset 0 0 0 12px transparent,
    inset 0 0 0 13px rgba(176, 132, 54, 0.45),
    inset -14px 0 22px -14px rgba(0, 0, 0, 0.16),
    var(--shadow-md);
}
.mushaf-sheet.theme-dark.ornate-frame {
  box-shadow:
    inset 0 0 0 8px rgba(25, 40, 34, 0.85),
    inset 0 0 0 9.5px rgba(123, 192, 170, 0.55),
    inset 0 0 0 12px transparent,
    inset 0 0 0 13px rgba(203, 176, 122, 0.4),
    var(--shadow-md);
}

.mushaf-block { display: flex; flex-direction: column; gap: 12px; }
.surah-banner {
  display: flex; align-items: center; justify-content: space-between; gap: 12px;
  padding: 10px 22px; border-radius: 10px;
  background: linear-gradient(90deg, rgba(176, 132, 54, 0.18), rgba(253, 248, 236, 0.7), rgba(176, 132, 54, 0.18));
  border: 1.5px solid rgba(176, 132, 54, 0.72);
  box-shadow: inset 0 0 0 3px transparent, inset 0 0 0 4px rgba(30, 91, 72, 0.35);
}
.surah-banner h2 { font-family: var(--quran-font, 'UthmanicHafs'), var(--font-quote); font-size: 25px; margin: 0; color: var(--primary); }
.s-meta { font-size: 13px; opacity: .75; font-weight: 500; }
.basmala { text-align: center; font-family: var(--quran-font, 'UthmanicHafs'), var(--font-quote); font-size: 28px; margin: 0; color: var(--primary); }

.mushaf-flow { font-family: var(--quran-font, 'UthmanicHafs'), var(--font-quote); line-height: 2.35; text-align: justify; text-align-last: center; }
.ayah-inline { cursor: pointer; border-radius: 8px; padding: 2px 3px; transition: background .12s ease; }
.ayah-inline:hover { background: rgba(38, 96, 79, 0.09); }
.ayah-inline.active { background: rgba(38, 96, 79, 0.22); }
.ayah-inline.selected { background: rgba(217, 155, 38, 0.22); }
.ayah-inline.marked .ayah-end { color: #d97706; }
.ayah-end { color: var(--primary); font-size: 0.78em; margin-inline: 4px; white-space: nowrap; }

.ayah-popover {
  position: fixed;
  z-index: 42;
  background: var(--card);
  color: var(--text);
  border: 1px solid var(--primary);
  border-radius: 16px;
  padding: 6px 16px 14px;
  box-shadow: 0 14px 38px rgba(0, 0, 0, 0.2);
  display: flex;
  flex-direction: column;
  gap: 10px;
  overflow: hidden;
  will-change: left, top, width, height;
}
.ayah-popover.is-dragging,
.ayah-popover.is-resizing {
  user-select: none;
  box-shadow: 0 20px 48px rgba(0, 0, 0, 0.28);
  border-color: var(--primary);
}
.ayah-popover.is-dragging { cursor: grabbing; }
.ayah-popover.is-maximized { border-radius: 14px; }

.ap-drag-bar {
  display: flex;
  justify-content: center;
  align-items: center;
  padding: 4px 0 2px;
  margin-inline: -8px;
  cursor: grab;
  touch-action: none;
  flex-shrink: 0;
}
.ayah-popover.is-maximized .ap-drag-bar,
.ayah-popover.is-maximized .ap-head { cursor: default; }
.ap-drag-bar:active,
.ayah-popover.is-dragging .ap-drag-bar,
.ayah-popover.is-dragging .ap-head { cursor: grabbing; }
.ap-drag-pill {
  width: 44px;
  height: 4px;
  border-radius: 999px;
  background: var(--border-strong, rgba(128, 128, 128, 0.35));
  transition: background 0.15s ease, width 0.15s ease;
}
.ap-drag-bar:hover .ap-drag-pill {
  background: var(--primary);
  width: 56px;
}

.ap-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  font-size: 14px;
  gap: 8px;
  cursor: grab;
  touch-action: none;
  flex-shrink: 0;
}
.ap-title-nav { display: flex; align-items: center; gap: 6px; min-width: 0; }
.ap-title-nav strong { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ap-grip-ico { color: var(--text-3); font-size: 16px; flex-shrink: 0; opacity: 0.7; }
.ap-head:hover .ap-grip-ico { color: var(--primary); opacity: 1; }
.ap-win-acts { display: flex; align-items: center; gap: 5px; flex-shrink: 0; }
.mini-btn.sm { width: 28px; height: 28px; font-size: 15px; }
.mini-btn:disabled { opacity: 0.3; cursor: not-allowed; }
.ap-actions { display: flex; flex-wrap: wrap; gap: 6px; flex-shrink: 0; }

/* مقابض تغيير حجم نافذة التفسير */
.ap-resize { position: absolute; z-index: 4; touch-action: none; }
.ap-resize.n { top: 0; left: 14px; right: 14px; height: 7px; cursor: ns-resize; }
.ap-resize.s { bottom: 0; left: 14px; right: 14px; height: 7px; cursor: ns-resize; }
.ap-resize.e { top: 14px; bottom: 14px; right: 0; width: 7px; cursor: ew-resize; }
.ap-resize.w { top: 14px; bottom: 14px; left: 0; width: 7px; cursor: ew-resize; }
.ap-resize.ne { top: 0; right: 0; width: 14px; height: 14px; cursor: nesw-resize; }
.ap-resize.nw { top: 0; left: 0; width: 14px; height: 14px; cursor: nwse-resize; }
.ap-resize.se { bottom: 0; right: 0; width: 16px; height: 16px; cursor: nwse-resize; }
.ap-resize.sw { bottom: 0; left: 0; width: 20px; height: 20px; cursor: nesw-resize; display: flex; align-items: flex-end; justify-content: flex-start; padding: 4px; }
.ap-resize-grip {
  width: 10px;
  height: 10px;
  border-bottom: 2px solid var(--text-3);
  border-left: 2px solid var(--text-3);
  border-bottom-left-radius: 3px;
  opacity: 0.55;
  transition: opacity 0.15s ease, border-color 0.15s ease;
}
.ap-resize.sw:hover .ap-resize-grip,
.ayah-popover.is-resizing .ap-resize-grip {
  opacity: 1;
  border-color: var(--primary);
}

.taf-switcher {
  display: flex;
  align-items: center;
  gap: 6px;
  overflow-x: auto;
  scrollbar-width: none;
  padding-bottom: 2px;
  flex-shrink: 0;
}
.taf-switcher::-webkit-scrollbar { display: none; }
.taf-chip {
  flex-shrink: 0;
  display: inline-flex;
  align-items: center;
  gap: 4px;
  height: 32px;
  padding: 0 11px;
  border-radius: 999px;
  background: var(--surface);
  border: 1px solid var(--border);
  font-size: 12.5px;
  font-weight: 600;
  color: var(--text-2);
  transition: background 0.14s ease, color 0.14s ease, border-color 0.14s ease;
}
.taf-chip:hover { border-color: var(--primary); color: var(--primary); }
.taf-chip.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }
.taf-chip.mode-btn {
  margin-inline-start: auto;
  background: var(--primary-soft);
  border-color: transparent;
  color: var(--primary);
}
.taf-chip.mode-btn.on { background: var(--primary); color: var(--on-primary); }

.ap-tafsir-loading { font-size: 13px; color: var(--text-3); padding: 8px 4px; }
.ap-tafsirs-wrap {
  display: flex;
  flex-direction: column;
  gap: 8px;
  flex: 1;
  min-height: 0;
  overflow-y: auto;
  padding-inline-end: 2px;
}
.ap-tafsirs-wrap.multi {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
  gap: 8px;
}
.ap-tafsir { background: var(--surface); padding: 10px 12px; border-radius: 12px; border: 1px solid var(--border); font-size: 14px; line-height: 1.8; color: var(--text-2); }
.ap-taf-head { display: flex; align-items: center; justify-content: space-between; margin-bottom: 4px; }
.ap-tafsir small { display: block; color: var(--primary); font-weight: 700; font-size: 12.5px; }
.taf-spin { font-size: 11px; color: var(--text-3); }

.verses-list { display: flex; flex-direction: column; gap: 12px; }
.verses-taf-bar {
  display: flex;
  align-items: center;
  gap: 6px;
  overflow-x: auto;
  scrollbar-width: none;
  padding: 10px 12px;
  border-radius: 14px;
  background: var(--surface);
  border: 1px solid rgba(128, 128, 128, 0.18);
}
.verses-taf-bar::-webkit-scrollbar { display: none; }
.verse-card { padding: 16px; border-radius: 14px; border: 1px solid rgba(128, 128, 128, 0.2); display: flex; flex-direction: column; gap: 10px; }
.verse-card.active { border-color: var(--primary); background: rgba(38, 96, 79, 0.08); }
.vc-top { display: flex; align-items: center; justify-content: space-between; }
.vc-num { font-size: 12.5px; opacity: .7; font-weight: 600; }
.vc-acts { display: flex; gap: 4px; }
.vc-btn { width: 38px; height: 38px; border-radius: 50%; display: grid; place-items: center; font-size: 18px; opacity: .85; }
.vc-btn:hover, .vc-btn.on { background: var(--primary); color: var(--on-primary); opacity: 1; }
.vc-text { font-family: var(--quran-font, 'UthmanicHafs'), var(--font-quote); line-height: 2.2; margin: 0; }
.vc-tafsirs {
  display: flex;
  flex-direction: column;
  gap: 10px;
  padding-top: 10px;
  border-top: 1px dashed rgba(128, 128, 128, 0.25);
}
.vc-tafsirs.multi {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(250px, 1fr));
  gap: 10px;
}
.vc-tafsir-item {
  background: rgba(128, 128, 128, 0.07);
  border-radius: 12px;
  padding: 10px 12px;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.vc-taf-lbl {
  font-size: 12px;
  font-weight: 700;
  color: var(--primary);
}
.vc-tafsir { margin: 0; font-size: 14.5px; line-height: 1.85; opacity: .88; }

.page-nav {
  display: flex; align-items: center; justify-content: space-between; gap: 10px;
  padding-top: 14px; border-top: 1px solid rgba(128, 128, 128, 0.2);
}
.nav-btn {
  display: inline-flex; align-items: center; gap: 6px;
  height: 40px; padding: 0 18px; border-radius: 999px;
  background: var(--surface); color: var(--text); font-size: 14px; font-weight: 600;
}
.nav-btn.primary { background: var(--primary); color: var(--on-primary); }
.nav-btn:disabled { opacity: .35; cursor: not-allowed; }
.page-badge { font-size: 14px; font-weight: 700; opacity: .75; }

/* الأدراج المنزلقة */
.drawer-backdrop { position: fixed; inset: 0; background: rgba(0, 0, 0, 0.42); backdrop-filter: blur(3px); z-index: 45; }
.drawer-panel {
  position: fixed; inset-inline: 0; bottom: 0; z-index: 50;
  max-width: 620px; width: 100%; margin: 0 auto;
  max-height: 82vh; background: var(--card); border-radius: 22px 22px 0 0;
  border-top: 1px solid var(--border); box-shadow: 0 -14px 40px rgba(0, 0, 0, 0.18);
  display: flex; flex-direction: column; overflow: hidden;
}
.d-head {
  display: flex; align-items: center; justify-content: space-between;
  padding: 16px 20px; border-bottom: 1px solid var(--border); font-size: 16px;
}
.d-body { padding: 16px 20px calc(26px + env(safe-area-inset-bottom)); overflow-y: auto; display: flex; flex-direction: column; gap: 14px; }
.jump-row { display: flex; gap: 8px; }
.voice-search-row { display: flex; gap: 8px; align-items: center; }
.vs-mic-btn {
  width: 42px; height: 42px; border-radius: 10px; flex-shrink: 0;
  display: grid; place-items: center; font-size: 20px;
  background: var(--primary-soft); color: var(--primary);
  border: 1px solid color-mix(in srgb, var(--primary) 28%, transparent);
  transition: background 0.15s ease, color 0.15s ease;
}
.vs-mic-btn:hover { background: var(--primary); color: var(--on-primary); }
.vs-mic-btn.active { background: #b91c1c; border-color: #b91c1c; color: #fff; animation: vs-pulse 1.2s infinite; }
@keyframes vs-pulse { 0%, 100% { box-shadow: 0 0 0 0 rgba(185, 28, 28, 0.35); } 50% { box-shadow: 0 0 0 8px rgba(185, 28, 28, 0); } }
.vs-hint { margin: 0; font-size: 12.5px; color: var(--primary); display: flex; align-items: center; gap: 6px; }
.vs-err { margin: 0; font-size: 12.5px; color: #b91c1c; }
.d-input {
  width: 100%; height: 42px; padding: 0 12px; border-radius: 10px;
  border: 1px solid var(--border-strong); background: var(--bg); color: var(--text);
  font-family: inherit; font-size: 14px;
}
.d-tabs { display: grid; grid-template-columns: repeat(auto-fit, minmax(80px, 1fr)); gap: 6px; background: var(--surface); padding: 4px; border-radius: 12px; }
.d-tabs button { height: 34px; border-radius: 9px; font-size: 13px; color: var(--text-2); font-weight: 500; }
.d-tabs button.on { background: var(--card); color: var(--primary); font-weight: 700; box-shadow: var(--shadow-sm); }

.d-list { display: flex; flex-direction: column; gap: 6px; max-height: 46vh; overflow-y: auto; }
.d-row {
  display: flex; align-items: center; gap: 10px; padding: 10px 12px; border-radius: 12px;
  background: var(--surface); border: 1px solid var(--border); text-align: right; width: 100%;
}
.d-row:hover { border-color: var(--primary); }
.d-row.col { flex-direction: column; align-items: flex-start; gap: 4px; }
.dr-info { display: flex; flex-direction: column; min-width: 0; }
.dr-info strong { font-size: 14.5px; }
.dr-info small { font-size: 12.5px; color: var(--text-3); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.sc-num {
  width: 34px; height: 34px; border-radius: 9px; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-weight: 700; font-size: 13.5px;
}
.res-text { font-family: var(--quran-font, 'UthmanicHafs'), var(--font-quote); font-size: 20px; line-height: 1.8; margin: 0; }

.s-group { display: flex; flex-direction: column; gap: 6px; }
.s-group label { font-size: 13.5px; font-weight: 600; color: var(--text-2); }
.seg { display: inline-flex; background: var(--surface); border: 1px solid var(--border); padding: 3px; border-radius: 10px; gap: 3px; }
.seg.full { display: grid; grid-template-columns: repeat(auto-fit, minmax(70px, 1fr)); width: 100%; }
.seg button { height: 34px; border-radius: 8px; font-size: 13px; color: var(--text-2); }
.seg button.on { background: var(--primary); color: var(--on-primary); font-weight: 600; }

.mini-btn { width: 32px; height: 32px; border-radius: 50%; display: grid; place-items: center; color: var(--text-2); background: var(--surface); }
.pill-btn {
  display: inline-flex; align-items: center; gap: 5px;
  height: 34px; padding: 0 12px; border-radius: 999px;
  background: var(--surface); border: 1px solid var(--border); color: var(--text-2); font-size: 13px; font-weight: 500;
}
.pill-btn.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }

.fade-enter-active, .fade-leave-active { transition: opacity .2s ease; }
.fade-enter-from, .fade-leave-to { opacity: 0; }
.slide-up-enter-active, .slide-up-leave-active { transition: transform .25s var(--ease); }
.slide-up-enter-from, .slide-up-leave-to { transform: translateY(100%); }

/* كلمات وضع التسميع والحفظ (ترتيل) */
.t-word {
  display: inline;
  border-radius: 6px;
  padding: 0 3px;
  cursor: pointer;
  transition: color 0.18s ease, background 0.18s ease, box-shadow 0.18s ease;
}
.t-word.t-hidden {
  color: transparent;
  background: rgba(128, 128, 128, 0.16);
  user-select: none;
  box-decoration-break: clone;
  -webkit-box-decoration-break: clone;
}
.t-word.t-hidden:hover {
  background: rgba(128, 128, 128, 0.28);
}
.t-word.t-cursor {
  box-shadow: inset 0 -2.5px 0 var(--primary);
  background: color-mix(in srgb, var(--primary) 14%, transparent);
}
.t-word.t-correct {
  color: inherit;
  background: rgba(21, 128, 61, 0.1);
}
.t-word.t-missed {
  color: #b45309;
  background: rgba(217, 119, 6, 0.16);
  text-decoration: underline wavy rgba(180, 83, 9, 0.65);
  text-underline-offset: 6px;
}
.t-word.t-wrong {
  color: #b91c1c;
  background: rgba(220, 38, 38, 0.15);
  text-decoration: underline wavy rgba(185, 28, 28, 0.7);
  text-underline-offset: 6px;
}
.t-word.t-peeked {
  color: inherit;
  background: rgba(217, 119, 6, 0.12);
  border-bottom: 1.5px dotted rgba(180, 83, 9, 0.6);
}
.theme-dark .t-word.t-missed { color: #fbbf24; background: rgba(251, 191, 36, 0.16); }
.theme-dark .t-word.t-wrong { color: #f87171; background: rgba(248, 113, 113, 0.16); }
.theme-dark .t-word.t-correct { background: rgba(74, 222, 128, 0.14); }

@media (max-width: 640px) {
  .mushaf-sheet { padding: 18px 14px; border-radius: 16px; }
  .hide-xs { display: none; }
  .icon-pill { padding: 0 10px; }
}
</style>
