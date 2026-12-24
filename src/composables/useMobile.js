import { ref } from 'vue'

const QUERY = '(max-width: 900px)'
const isMobile = ref(typeof window !== 'undefined' ? window.matchMedia(QUERY).matches : false)

let initialized = false
function ensureListener() {
  if (initialized || typeof window === 'undefined' || !window.matchMedia) return
  initialized = true
  const mq = window.matchMedia(QUERY)
  isMobile.value = mq.matches
  const onChange = (e) => {
    isMobile.value = e.matches
  }
  if (mq.addEventListener) mq.addEventListener('change', onChange)
  else if (mq.addListener) mq.addListener(onChange)
}

export function useMobile() {
  ensureListener()
  return { isMobile }
}
