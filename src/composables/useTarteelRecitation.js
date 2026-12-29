import { ref, computed, watch, onBeforeUnmount } from 'vue'
import { tokenizePageAyahs, alignSpokenWords } from '@/utils/quranMatcher'
import { useReaderStore } from '@/stores/reader'
import { api } from '@/api'

const ENGINE_STORAGE_KEY = 'basaer:tarteel:engine:v2'
const HIDEMODE_STORAGE_KEY = 'basaer:tarteel:hidemode'
const HISTORY_STORAGE_KEY = 'basaer:tarteel:history'

function loadStr(key, fallback) {
  try {
    return localStorage.getItem(key) || fallback
  } catch {
    return fallback
  }
}

function saveStr(key, val) {
  try {
    localStorage.setItem(key, val)
  } catch {}
}

function resampleTo16k(float32Audio, sourceRate) {
  if (sourceRate === 16000) return float32Audio
  const ratio = sourceRate / 16000
  const newLength = Math.max(1, Math.round(float32Audio.length / ratio))
  const out = new Float32Array(newLength)
  for (let i = 0; i < newLength; i++) {
    const pos = i * ratio
    const idx = Math.floor(pos)
    const frac = pos - idx
    const s0 = float32Audio[idx] || 0
    const s1 = float32Audio[Math.min(idx + 1, float32Audio.length - 1)] || s0
    out[i] = s0 + (s1 - s0) * frac
  }
  return out
}

export function useTarteelRecitation(pageAyahsRef, currentPageRef) {
  const hasWebSpeech =
    typeof window !== 'undefined' &&
    Boolean(window.SpeechRecognition || window.webkitSpeechRecognition)

  // المحرك الافتراضي: 'tarteel' (نموذج ترتيل القرآني AI المحلي — يعمل على كل المتصفحات بدقة قرآنية)
  const engine = ref(loadStr(ENGINE_STORAGE_KEY, 'tarteel'))
  // وضع الإخفاء: 'all' (إخفاء الكل) | 'first-word' (إظهار أول كلمة) | 'follow' (متابعة بدون إخفاء)
  const hideMode = ref(loadStr(HIDEMODE_STORAGE_KEY, 'all'))

  const enabled = ref(false)
  const isListening = ref(false)
  const isProcessing = ref(false)
  const micLevel = ref(0)
  const lastHeard = ref('')
  const errorMsg = ref('')
  const showReport = ref(false)
  const mistakeFlash = ref(false)

  // حالة نموذج ترتيل AI داخل الـ Worker
  const modelStatus = ref('idle') // 'idle' | 'loading' | 'ready' | 'error'
  const modelProgress = ref(0)
  const modelFile = ref('')

  // حالة الكلمات والتسميع للصفحة الحالية
  const tokens = ref([])
  // Map-like plain array of statuses: 'hidden' | 'correct' | 'missed' | 'wrong' | 'peeked'
  const wordStates = ref([])
  const cursor = ref(0)
  const mistakes = ref([])
  const peekCount = ref(0)
  const sessionStartAt = ref(0)

  // خريطة سريعة: ayahKey -> tokens[]
  const tokensByAyah = computed(() => {
    const map = new Map()
    for (const t of tokens.value) {
      if (!map.has(t.ayahKey)) map.set(t.ayahKey, [])
      map.get(t.ayahKey).push(t)
    }
    return map
  })

  const totalPronounceable = computed(() => tokens.value.filter((t) => !t.isMarkOnly).length)
  const correctCount = computed(
    () => tokens.value.filter((t, i) => !t.isMarkOnly && wordStates.value[i] === 'correct').length
  )
  const missedCount = computed(
    () => tokens.value.filter((t, i) => !t.isMarkOnly && wordStates.value[i] === 'missed').length
  )
  const wrongCount = computed(() => mistakes.value.filter((m) => m.type === 'wrong').length)
  const totalMistakes = computed(() => missedCount.value + wrongCount.value)

  const progressPercent = computed(() => {
    if (!tokens.value.length) return 0
    return Math.min(100, Math.round((cursor.value / tokens.value.length) * 100))
  })

  const accuracyPercent = computed(() => {
    const denom = correctCount.value + totalMistakes.value + peekCount.value
    if (denom === 0) return 100
    return Math.max(0, Math.min(100, Math.round((correctCount.value / denom) * 100)))
  })

  const isComplete = computed(() => tokens.value.length > 0 && cursor.value >= tokens.value.length)

  // حفظ سجل الجلسات محليًا ومزامنته مع حساب القارئ السحابي
  const reader = useReaderStore()
  const recentSessions = ref([])
  const syncingCloud = ref(false)
  const cloudSynced = ref(false)
  let currentSessionId = ''

  try {
    const raw = JSON.parse(localStorage.getItem(HISTORY_STORAGE_KEY) || '[]')
    recentSessions.value = Array.isArray(raw)
      ? raw.map((s, i) => ({
          id: s.id || `ts-local-${s.at || Date.now()}-${i}`,
          page: Number(s.page) || 1,
          surahName: s.surahName || '',
          accuracy: Number(s.accuracy ?? 100),
          correct: Number(s.correct || 0),
          mistakes: Number(s.mistakes || 0),
          peeks: Number(s.peeks || 0),
          engine: s.engine || 'webspeech',
          mistakesList: Array.isArray(s.mistakesList) ? s.mistakesList : [],
          at: Number(s.at) || Date.now(),
        }))
      : []
  } catch {
    recentSessions.value = []
  }

  function persistLocalSessions() {
    try {
      localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify(recentSessions.value.slice(0, 50)))
    } catch {}
  }

  async function syncSessionsWithCloud() {
    if (!reader.isLoggedIn || !reader.token || syncingCloud.value) return
    syncingCloud.value = true
    try {
      const res = await api.readerBulkSyncTarteelSessions(reader.token, recentSessions.value.slice(0, 50))
      if (Array.isArray(res?.sessions)) {
        recentSessions.value = res.sessions
        persistLocalSessions()
        cloudSynced.value = true
      }
    } catch {
      // صامت: يحافظ على البيانات المحلية لحين توفر الاتصال
    } finally {
      syncingCloud.value = false
    }
  }

  watch(
    () => reader.isLoggedIn,
    (loggedIn) => {
      if (loggedIn) {
        syncSessionsWithCloud()
      } else {
        cloudSynced.value = false
      }
    },
    { immediate: true }
  )

  const repeatedMistakes = computed(() => {
    const map = new Map()
    for (const sess of recentSessions.value) {
      for (const m of sess.mistakesList || []) {
        const key = `${m.ayahKey}:${m.expected}`
        const prev = map.get(key)
        if (prev) {
          prev.count += 1
          prev.lastAt = Math.max(prev.lastAt, sess.at || 0)
        } else {
          map.set(key, {
            key,
            ayahKey: m.ayahKey,
            surahName: m.surahName || sess.surahName || '',
            numberInSurah: m.numberInSurah || 0,
            expected: m.expected || '',
            type: m.type || 'wrong',
            page: sess.page,
            count: 1,
            lastAt: sess.at || 0,
          })
        }
      }
    }
    return [...map.values()].sort((a, b) => b.count - a.count || b.lastAt - a.lastAt).slice(0, 20)
  })

  function recordSessionSummary() {
    if (correctCount.value + totalMistakes.value < 3) return
    if (!currentSessionId) {
      currentSessionId = `ts-${Date.now()}-${Math.random().toString(36).slice(2, 7)}`
    }
    const firstSurah = pageAyahsRef.value?.[0]?.surahName || ''
    const entry = {
      id: currentSessionId,
      page: currentPageRef.value,
      surahName: firstSurah,
      accuracy: accuracyPercent.value,
      correct: correctCount.value,
      mistakes: totalMistakes.value,
      peeks: peekCount.value,
      engine: engine.value,
      mistakesList: mistakes.value.slice(0, 60).map((m) => ({
        type: m.type,
        ayahKey: m.ayahKey,
        surahName: m.surahName,
        numberInSurah: m.numberInSurah,
        expected: m.expected,
        heard: m.heard || '',
      })),
      at: Date.now(),
    }
    const filtered = recentSessions.value.filter((s) => s.id !== entry.id)
    recentSessions.value = [entry, ...filtered].slice(0, 50)
    persistLocalSessions()

    if (reader.isLoggedIn && reader.token) {
      api.readerUpsertTarteelSession(reader.token, entry.id, entry)
        .then(() => { cloudSynced.value = true })
        .catch(() => {})
    }
  }

  async function deleteSession(id) {
    recentSessions.value = recentSessions.value.filter((s) => s.id !== id)
    persistLocalSessions()
    if (reader.isLoggedIn && reader.token) {
      try {
        await api.readerDeleteTarteelSession(reader.token, id)
      } catch {}
    }
  }

  watch(engine, (v) => {
    saveStr(ENGINE_STORAGE_KEY, v)
    errorMsg.value = ''
    if (isListening.value) {
      stopListening()
    }
  })

  watch(hideMode, (v) => {
    saveStr(HIDEMODE_STORAGE_KEY, v)
  })

  function rebuildTokens() {
    const list = tokenizePageAyahs(pageAyahsRef.value || [])
    tokens.value = list
    wordStates.value = list.map((t) => (t.isMarkOnly ? 'correct' : 'hidden'))
    cursor.value = 0
    while (cursor.value < list.length && list[cursor.value].isMarkOnly) {
      cursor.value += 1
    }
    mistakes.value = []
    peekCount.value = 0
    lastHeard.value = ''
    showReport.value = false
    sessionStartAt.value = Date.now()
    currentSessionId = ''
  }

  // إعادة بناء التوكنز عند تغير الصفحة أو الآيات
  watch(
    () => [currentPageRef.value, pageAyahsRef.value?.length, pageAyahsRef.value?.[0]?.text],
    () => {
      if (isListening.value) stopListening()
      rebuildTokens()
    },
    { immediate: true }
  )

  function triggerMistakeFeedback() {
    mistakeFlash.value = true
    if (typeof navigator !== 'undefined' && navigator.vibrate) {
      try {
        navigator.vibrate([45, 35, 45])
      } catch {}
    }
    setTimeout(() => {
      mistakeFlash.value = false
    }, 650)
  }

  function applyTranscription(spokenText, isFinal = true) {
    if (!spokenText || !tokens.value.length || cursor.value >= tokens.value.length) return
    lastHeard.value = spokenText

    const res = alignSpokenWords({
      spokenText,
      tokens: tokens.value,
      cursor: cursor.value,
      statuses: wordStates.value,
      isFinal,
    })

    let changed = false
    const nextStates = [...wordStates.value]

    for (const idx of res.matched) {
      if (nextStates[idx] !== 'correct') {
        nextStates[idx] = 'correct'
        changed = true
      }
    }

    for (const idx of res.missed) {
      if (nextStates[idx] !== 'missed') {
        nextStates[idx] = 'missed'
        changed = true
      }
    }

    if (res.mistakes.length) {
      for (const m of res.mistakes) {
        if (m.type === 'wrong' && nextStates[m.wordIdx] === 'hidden') {
          nextStates[m.wordIdx] = 'wrong'
          changed = true
        }
        const alreadyLogged = mistakes.value.some(
          (x) => x.wordIdx === m.wordIdx && x.type === m.type
        )
        if (!alreadyLogged) {
          mistakes.value.push({
            id: `${m.wordIdx}-${m.type}-${Date.now()}`,
            ...m,
          })
        }
      }
      triggerMistakeFeedback()
    }

    if (changed) {
      wordStates.value = nextStates
    }

    if (res.nextCursor > cursor.value) {
      cursor.value = res.nextCursor
    }

    if (cursor.value >= tokens.value.length && tokens.value.length > 0) {
      stopListening()
      recordSessionSummary()
      showReport.value = true
    }
  }

  /* ==================== 1. محرك Web Speech API (الفوري) ==================== */
  let recognition = null
  let lastFinalTranscriptIndex = 0
  let processedInterimCount = 0

  function startWebSpeech() {
    const SpeechRec = window.SpeechRecognition || window.webkitSpeechRecognition
    if (!SpeechRec) {
      errorMsg.value = 'متصفحك لا يدعم التعرف الفوري؛ يمكنك التبديل إلى «نموذج ترتيل AI» للعمل على أي متصفح.'
      return false
    }

    try {
      recognition = new SpeechRec()
      recognition.lang = 'ar-SA'
      recognition.continuous = true
      recognition.interimResults = true
      recognition.maxAlternatives = 1

      lastFinalTranscriptIndex = 0
      processedInterimCount = 0

      recognition.onstart = () => {
        isListening.value = true
        errorMsg.value = ''
        if (!sessionStartAt.value) sessionStartAt.value = Date.now()
      }

      recognition.onresult = (event) => {
        let finalChunk = ''
        let interimChunk = ''

        for (let i = event.resultIndex; i < event.results.length; i++) {
          const r = event.results[i]
          const txt = r[0]?.transcript || ''
          if (r.isFinal) {
            if (i >= lastFinalTranscriptIndex) {
              finalChunk += ' ' + txt
              lastFinalTranscriptIndex = i + 1
              processedInterimCount = 0
            }
          } else {
            interimChunk += ' ' + txt
          }
        }

        if (finalChunk.trim()) {
          applyTranscription(finalChunk.trim(), true)
        } else if (interimChunk.trim()) {
          const words = interimChunk.trim().split(/\s+/)
          if (words.length > processedInterimCount) {
            const newSlice = words.slice(processedInterimCount).join(' ')
            const prevCursor = cursor.value
            applyTranscription(newSlice, false)
            if (cursor.value > prevCursor) {
              processedInterimCount = words.length
            }
          }
        }
      }

      recognition.onerror = (e) => {
        if (e.error === 'not-allowed') {
          errorMsg.value = 'يرجى السماح بالوصول إلى الميكروفون من إعدادات المتصفح.'
          stopListening()
        } else if (e.error === 'network' || e.error === 'service-not-allowed') {
          // تحويل تلقائي سلس إلى نموذج ترتيل القرآني المحلي (يعمل بدون الاعتماد على خدمة صوت المتصفح)
          stopWebSpeech()
          isListening.value = false
          engine.value = 'tarteel'
          errorMsg.value = ''
          startTarteelAI()
        } else if (e.error !== 'no-speech' && e.error !== 'aborted') {
          errorMsg.value = `تعذّر التقاط الصوت (${e.error}).`
        }
      }

      recognition.onend = () => {
        if (isListening.value && engine.value === 'webspeech') {
          try {
            lastFinalTranscriptIndex = 0
            processedInterimCount = 0
            recognition.start()
          } catch {
            isListening.value = false
          }
        }
      }

      recognition.start()
      return true
    } catch (err) {
      errorMsg.value = err?.message || 'تعذّر تشغيل الميكروفون.'
      return false
    }
  }

  function stopWebSpeech() {
    if (recognition) {
      try {
        recognition.onend = null
        recognition.stop()
      } catch {}
      recognition = null
    }
  }

  /* ==================== 2. محرك نموذج ترتيل AI (Whisper ONNX في Web Worker) ==================== */
  let worker = null
  let audioCtx = null
  let mediaStream = null
  let scriptNode = null
  let sourceNode = null
  let speechChunks = []
  let speechSamplesCount = 0
  let silenceMs = 0
  let speakingActive = false
  let workerBusy = false
  let pendingQueue = []
  let jobIdCounter = 0

  function ensureWorker() {
    if (worker) return worker
    worker = new Worker(new URL('../workers/tarteelAsr.worker.js', import.meta.url), {
      type: 'module',
    })

    const fileProgressMap = new Map()

    worker.onmessage = (e) => {
      const msg = e.data || {}
      if (msg.type === 'status') {
        modelStatus.value = msg.status
        if (msg.status === 'ready') {
          modelProgress.value = 100
          modelFile.value = ''
        }
      } else if (msg.type === 'progress') {
        if (msg.file && typeof msg.progress === 'number') {
          fileProgressMap.set(msg.file, msg.progress)
          let sum = 0
          for (const v of fileProgressMap.values()) sum += v
          modelProgress.value = Math.min(99, Math.round(sum / Math.max(1, fileProgressMap.size)))
          modelFile.value = msg.file.split('/').pop() || ''
        }
      } else if (msg.type === 'result') {
        workerBusy = false
        isProcessing.value = pendingQueue.length > 0
        if (msg.text && enabled.value) {
          applyTranscription(msg.text, true)
        }
        pumpWorkerQueue()
      } else if (msg.type === 'transcribe-error') {
        workerBusy = false
        isProcessing.value = pendingQueue.length > 0
        errorMsg.value = msg.message || 'تعذّر تحليل المقطع الصوتي.'
        pumpWorkerQueue()
      } else if (msg.type === 'error') {
        modelStatus.value = 'error'
        errorMsg.value = msg.message || 'تعذّر تحميل نموذج ترتيل القرآني.'
        stopListening()
      }
    }

    worker.onerror = (err) => {
      modelStatus.value = 'error'
      errorMsg.value = err?.message || 'حدث خطأ في محرك ترتيل المحلي.'
      stopListening()
    }

    return worker
  }

  function preloadTarteelModel() {
    const w = ensureWorker()
    if (modelStatus.value === 'idle' || modelStatus.value === 'error') {
      modelStatus.value = 'loading'
      modelProgress.value = 2
      w.postMessage({ type: 'load' })
    }
  }

  function pumpWorkerQueue() {
    if (workerBusy || !pendingQueue.length || !worker) return
    const nextAudio = pendingQueue.shift()
    workerBusy = true
    isProcessing.value = true
    jobIdCounter += 1
    worker.postMessage({ type: 'transcribe', id: jobIdCounter, audio: nextAudio }, [nextAudio.buffer])
  }

  function flushSpeechBuffer(sampleRate) {
    if (!speechChunks.length) return
    const merged = new Float32Array(speechSamplesCount)
    let offset = 0
    for (const c of speechChunks) {
      merged.set(c, offset)
      offset += c.length
    }
    speechChunks = []
    speechSamplesCount = 0
    silenceMs = 0
    speakingActive = false

    const audio16k = resampleTo16k(merged, sampleRate)
    // نتجاهل المقاطع القصيرة جدًا (< 0.4 ثانية)
    if (audio16k.length < 16000 * 0.4) return

    pendingQueue.push(audio16k)
    // لا نراكم أكثر من 3 مقاطع في الانتظار لتفادي التأخير
    if (pendingQueue.length > 3) pendingQueue.shift()
    pumpWorkerQueue()
  }

  async function startTarteelAI() {
    errorMsg.value = ''
    preloadTarteelModel()

    if (!navigator.mediaDevices?.getUserMedia) {
      errorMsg.value = 'الميكروفون غير مدعوم في هذا المتصفح (يتطلب HTTPS).'
      return false
    }

    try {
      mediaStream = await navigator.mediaDevices.getUserMedia({
        audio: {
          echoCancellation: true,
          noiseSuppression: true,
          autoGainControl: true,
          channelCount: 1,
        },
      })

      const AudioCtx = window.AudioContext || window.webkitAudioContext
      audioCtx = new AudioCtx()
      const sampleRate = audioCtx.sampleRate
      sourceNode = audioCtx.createMediaStreamSource(mediaStream)
      scriptNode = audioCtx.createScriptProcessor(4096, 1, 1)

      speechChunks = []
      speechSamplesCount = 0
      silenceMs = 0
      speakingActive = false
      pendingQueue = []

      const chunkDurationMs = (4096 / sampleRate) * 1000
      const SILENCE_RMS = 0.014
      const SILENCE_FLUSH_MS = 850
      const MAX_SEGMENT_SAMPLES = sampleRate * 5.2

      scriptNode.onaudioprocess = (ev) => {
        if (!isListening.value) return
        const input = ev.inputBuffer.getChannelData(0)

        // حساب شدة الصوت (RMS) للمؤشر المرئي وكشف الصمت (VAD)
        let sumSq = 0
        for (let i = 0; i < input.length; i++) sumSq += input[i] * input[i]
        const rms = Math.sqrt(sumSq / input.length)
        micLevel.value = Math.min(100, Math.round(rms * 420))

        if (rms > SILENCE_RMS) {
          speakingActive = true
          silenceMs = 0
          const copy = new Float32Array(input.length)
          copy.set(input)
          speechChunks.push(copy)
          speechSamplesCount += copy.length

          if (speechSamplesCount >= MAX_SEGMENT_SAMPLES) {
            flushSpeechBuffer(sampleRate)
          }
        } else if (speakingActive) {
          silenceMs += chunkDurationMs
          const copy = new Float32Array(input.length)
          copy.set(input)
          speechChunks.push(copy)
          speechSamplesCount += copy.length

          if (silenceMs >= SILENCE_FLUSH_MS) {
            flushSpeechBuffer(sampleRate)
          }
        }
      }

      sourceNode.connect(scriptNode)
      scriptNode.connect(audioCtx.destination)

      isListening.value = true
      if (!sessionStartAt.value) sessionStartAt.value = Date.now()
      return true
    } catch (err) {
      errorMsg.value =
        err?.name === 'NotAllowedError'
          ? 'يرجى السماح بالوصول إلى الميكروفون للبدء في التسميع.'
          : err?.message || 'تعذّر فتح الميكروفون.'
      stopTarteelAI()
      return false
    }
  }

  function stopTarteelAI() {
    if (audioCtx && speechSamplesCount > 0 && isListening.value) {
      flushSpeechBuffer(audioCtx.sampleRate)
    }
    if (scriptNode) {
      try {
        scriptNode.disconnect()
      } catch {}
      scriptNode = null
    }
    if (sourceNode) {
      try {
        sourceNode.disconnect()
      } catch {}
      sourceNode = null
    }
    if (audioCtx) {
      try {
        audioCtx.close()
      } catch {}
      audioCtx = null
    }
    if (mediaStream) {
      for (const track of mediaStream.getTracks()) track.stop()
      mediaStream = null
    }
    micLevel.value = 0
    speechChunks = []
    speechSamplesCount = 0
    speakingActive = false
  }

  /* ==================== 3. أوامر التحكم العامة ==================== */
  async function startListening() {
    if (isListening.value) return
    errorMsg.value = ''
    if (isComplete.value) rebuildTokens()

    if (engine.value === 'tarteel') {
      await startTarteelAI()
    } else {
      startWebSpeech()
    }
  }

  function stopListening() {
    isListening.value = false
    stopWebSpeech()
    stopTarteelAI()
  }

  function toggleListening() {
    if (isListening.value) stopListening()
    else startListening()
  }

  function toggleMode() {
    enabled.value = !enabled.value
    if (!enabled.value) {
      stopListening()
      showReport.value = false
    } else {
      rebuildTokens()
    }
  }

  function peekNextWord() {
    if (cursor.value >= tokens.value.length) return
    const nextStates = [...wordStates.value]
    while (cursor.value < tokens.value.length && tokens.value[cursor.value].isMarkOnly) {
      nextStates[cursor.value] = 'correct'
      cursor.value += 1
    }
    if (cursor.value < tokens.value.length) {
      nextStates[cursor.value] = 'peeked'
      peekCount.value += 1
      cursor.value += 1
      while (cursor.value < tokens.value.length && tokens.value[cursor.value].isMarkOnly) {
        nextStates[cursor.value] = 'correct'
        cursor.value += 1
      }
      wordStates.value = nextStates
    }
  }

  function peekNextAyah() {
    if (cursor.value >= tokens.value.length) return
    const targetAyahKey = tokens.value[cursor.value].ayahKey
    const nextStates = [...wordStates.value]
    let peekedAny = false
    while (
      cursor.value < tokens.value.length &&
      tokens.value[cursor.value].ayahKey === targetAyahKey
    ) {
      if (!tokens.value[cursor.value].isMarkOnly) {
        nextStates[cursor.value] = 'peeked'
        peekedAny = true
      } else {
        nextStates[cursor.value] = 'correct'
      }
      cursor.value += 1
    }
    if (peekedAny) peekCount.value += 1
    wordStates.value = nextStates
  }

  function revealAll() {
    wordStates.value = tokens.value.map((t, i) =>
      wordStates.value[i] === 'hidden' ? 'peeked' : wordStates.value[i]
    )
    cursor.value = tokens.value.length
  }

  function onClickWord(tokenIdx) {
    if (tokenIdx < 0 || tokenIdx >= tokens.value.length) return
    const st = wordStates.value[tokenIdx]
    // لو الكلمة مخفية في موضع المؤشر أو بعده: اكشفها كتلميح وحرك المؤشر إن كانت هي الحالية
    if (st === 'hidden') {
      const nextStates = [...wordStates.value]
      nextStates[tokenIdx] = 'peeked'
      peekCount.value += 1
      wordStates.value = nextStates
      if (tokenIdx === cursor.value) {
        cursor.value = tokenIdx + 1
        while (cursor.value < tokens.value.length && tokens.value[cursor.value].isMarkOnly) {
          cursor.value += 1
        }
      }
    } else {
      // لو الكلمة ظاهرة بالفعل: انقل المؤشر إليها لبدء التسميع منها
      cursor.value = tokenIdx
    }
  }

  function isWordVisible(token) {
    if (hideMode.value === 'follow') return true
    if (token.isMarkOnly) return true
    const st = wordStates.value[token.idx]
    if (st && st !== 'hidden') return true
    if (hideMode.value === 'first-word' && token.ayahWordIdx === 0) return true
    return false
  }

  function resetSession() {
    stopListening()
    rebuildTokens()
  }

  function openReport() {
    if (isListening.value) stopListening()
    recordSessionSummary()
    showReport.value = true
  }

  onBeforeUnmount(() => {
    stopListening()
    if (worker) {
      worker.terminate()
      worker = null
    }
  })

  return {
    hasWebSpeech,
    enabled,
    engine,
    hideMode,
    isListening,
    isProcessing,
    micLevel,
    lastHeard,
    errorMsg,
    showReport,
    mistakeFlash,
    modelStatus,
    modelProgress,
    modelFile,
    tokens,
    tokensByAyah,
    wordStates,
    cursor,
    mistakes,
    peekCount,
    totalPronounceable,
    correctCount,
    missedCount,
    wrongCount,
    totalMistakes,
    progressPercent,
    accuracyPercent,
    isComplete,
    recentSessions,
    repeatedMistakes,
    syncingCloud,
    cloudSynced,
    toggleMode,
    startListening,
    stopListening,
    toggleListening,
    preloadTarteelModel,
    peekNextWord,
    peekNextAyah,
    revealAll,
    onClickWord,
    isWordVisible,
    resetSession,
    openReport,
    syncSessionsWithCloud,
    deleteSession,
  }
}
