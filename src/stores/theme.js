import { defineStore } from 'pinia'
import { ref, computed } from 'vue'

const KEY = 'basaer:theme' // 'system' | 'light' | 'dark'

export const useThemeStore = defineStore('theme', () => {
  const mode = ref(loadMode())
  const systemDark = ref(
    typeof window !== 'undefined' && window.matchMedia
      ? window.matchMedia('(prefers-color-scheme: dark)').matches
      : false
  )

  function loadMode() {
    try {
      const v = localStorage.getItem(KEY)
      return v === 'light' || v === 'dark' || v === 'system' ? v : 'system'
    } catch {
      return 'system'
    }
  }

  const effective = computed(() => (mode.value === 'system' ? (systemDark.value ? 'dark' : 'light') : mode.value))
  const isDark = computed(() => effective.value === 'dark')

  function apply() {
    if (typeof document === 'undefined') return
    const root = document.documentElement
    if (mode.value === 'system') {
      root.removeAttribute('data-theme')
    } else {
      root.setAttribute('data-theme', mode.value)
    }
    const meta = document.querySelector('meta[name="theme-color"]')
    if (meta) meta.setAttribute('content', isDark.value ? '#0f1614' : '#2F6B5A')
  }

  function setMode(next) {
    mode.value = next
    try { localStorage.setItem(KEY, next) } catch {}
    apply()
  }

  function toggle() {
    setMode(isDark.value ? 'light' : 'dark')
  }

  function cycle() {
    const order = ['system', 'light', 'dark']
    setMode(order[(order.indexOf(mode.value) + 1) % order.length])
  }

  if (typeof window !== 'undefined' && window.matchMedia) {
    const mq = window.matchMedia('(prefers-color-scheme: dark)')
    const onChange = (e) => {
      systemDark.value = e.matches
      apply()
    }
    if (mq.addEventListener) mq.addEventListener('change', onChange)
    else if (mq.addListener) mq.addListener(onChange)
  }

  apply()

  return { mode, effective, isDark, setMode, toggle, cycle, apply }
})
