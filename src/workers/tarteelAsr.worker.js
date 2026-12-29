/**
 * Web Worker لتشغيل نموذج ترتيل القرآني (tarteel-ai/whisper-base-ar-quran)
 * محليًا داخل المتصفح عبر Transformers.js بدون أي سيرفر أو تكلفة API
 */
import { pipeline, env } from '@huggingface/transformers'

// تفعيل كاش المتصفح تلقائيًا حتى لا يُحمّل النموذج إلا مرة واحدة فقط
env.allowLocalModels = false
env.useBrowserCache = true

const MODEL_ID = 'Mustanad/whisper-base-ar-quran-onnx'

let transcriber = null
let loadingPromise = null

async function ensureModelLoaded() {
  if (transcriber) return transcriber
  if (loadingPromise) return loadingPromise

  loadingPromise = (async () => {
    self.postMessage({ type: 'status', status: 'loading' })
    const pipe = await pipeline('automatic-speech-recognition', MODEL_ID, {
      dtype: 'q8',
      device: 'wasm',
      progress_callback: (info) => {
        self.postMessage({
          type: 'progress',
          status: info.status,
          file: info.file || '',
          progress: typeof info.progress === 'number' ? info.progress : null,
          loaded: info.loaded || 0,
          total: info.total || 0,
        })
      },
    })
    transcriber = pipe
    self.postMessage({ type: 'status', status: 'ready' })
    return pipe
  })().catch((err) => {
    loadingPromise = null
    self.postMessage({
      type: 'error',
      message: err?.message || 'تعذّر تحميل نموذج ترتيل القرآني.',
    })
    throw err
  })

  return loadingPromise
}

self.addEventListener('message', async (e) => {
  const { type, id, audio } = e.data || {}

  if (type === 'load') {
    try {
      await ensureModelLoaded()
    } catch {
      // الخطأ أُرسل بالفعل في catch
    }
    return
  }

  if (type === 'transcribe') {
    try {
      const pipe = await ensureModelLoaded()
      const floatAudio = audio instanceof Float32Array ? audio : new Float32Array(audio)
      // نموذج ترتيل مدرّب حصريًا على القرآن العربي فلا نمرر language/task حتى لا يرفضها generation_config
      const output = await pipe(floatAudio, {
        chunk_length_s: 20,
        stride_length_s: 3,
      })
      const text = String(output?.text || '').trim()
      self.postMessage({ type: 'result', id, text })
    } catch (err) {
      self.postMessage({
        type: 'transcribe-error',
        id,
        message: err?.message || 'حدث خطأ أثناء تحليل التلاوة.',
      })
    }
  }
})
