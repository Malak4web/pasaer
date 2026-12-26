import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { api } from '@/api'

const TOKEN_KEY = 'basaer:reader:token'
const USER_KEY = 'basaer:reader:user'

function loadToken() {
  try { return localStorage.getItem(TOKEN_KEY) || '' } catch { return '' }
}
function loadUser() {
  try { return JSON.parse(localStorage.getItem(USER_KEY)) || null } catch { return null }
}

export const useReaderStore = defineStore('reader', () => {
  const token = ref(loadToken())
  const user = ref(loadUser())
  const authModalOpen = ref(false)
  const authTab = ref('register') // 'register' | 'login'
  const ready = ref(false)
  let pendingCallback = null

  const isLoggedIn = computed(() => Boolean(token.value && user.value))

  function saveSession(newToken, newUser) {
    token.value = newToken || ''
    user.value = newUser || null
    try {
      if (newToken) localStorage.setItem(TOKEN_KEY, newToken)
      else localStorage.removeItem(TOKEN_KEY)
      if (newUser) localStorage.setItem(USER_KEY, JSON.stringify(newUser))
      else localStorage.removeItem(USER_KEY)
    } catch {}
  }

  function promptAuth(onSuccess = null, tab = 'register') {
    pendingCallback = typeof onSuccess === 'function' ? onSuccess : null
    authTab.value = tab
    authModalOpen.value = true
  }

  function closeAuth() {
    authModalOpen.value = false
    pendingCallback = null
  }

  async function init(onNotesLoaded) {
    if (!token.value) {
      ready.value = true
      return
    }
    try {
      const res = await api.readerMe(token.value)
      saveSession(token.value, res.reader)
      if (typeof onNotesLoaded === 'function' && Array.isArray(res.notes)) {
        onNotesLoaded(res.notes)
      }
    } catch (e) {
      if (e?.status === 401) {
        saveSession('', null)
      }
    } finally {
      ready.value = true
    }
  }

  async function register({ name, phone, password }, onNotesSync) {
    const res = await api.readerRegister({ name, phone, password })
    saveSession(res.token, res.reader)
    if (typeof onNotesSync === 'function') await onNotesSync(res.notes || [])
    authModalOpen.value = false
    const cb = pendingCallback
    pendingCallback = null
    if (cb) cb()
    return res
  }

  async function login({ phone, password }, onNotesSync) {
    const res = await api.readerLogin({ phone, password })
    saveSession(res.token, res.reader)
    if (typeof onNotesSync === 'function') await onNotesSync(res.notes || [])
    authModalOpen.value = false
    const cb = pendingCallback
    pendingCallback = null
    if (cb) cb()
    return res
  }

  async function logout(onCleared) {
    const t = token.value
    saveSession('', null)
    if (typeof onCleared === 'function') onCleared()
    if (t) api.readerLogout(t).catch(() => {})
  }

  return {
    token,
    user,
    isLoggedIn,
    ready,
    authModalOpen,
    authTab,
    promptAuth,
    closeAuth,
    init,
    register,
    login,
    logout,
  }
})
