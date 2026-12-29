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

const DEFAULT_PROMPT_META = {
  icon: 'ti-user-circle',
  title: 'حسابك الشخصي في بصائر',
  subtitle: 'سجّل في ثوانٍ لإرسال أسئلتك للشيخ واستلام رده مباشرةً، ومزامنة دفتر طالب العلم على كل أجهزتك.',
}

export const useReaderStore = defineStore('reader', () => {
  const token = ref(loadToken())
  const user = ref(loadUser())
  const questions = ref([])
  const questionsLoaded = ref(false)
  const authModalOpen = ref(false)
  const authTab = ref('register') // 'register' | 'login'
  const authPromptMeta = ref({ ...DEFAULT_PROMPT_META })
  const ready = ref(false)
  let pendingCallback = null

  const isLoggedIn = computed(() => Boolean(token.value && user.value))
  const unreadReplies = computed(() => Number(user.value?.unread_replies_count || 0))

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

  function promptAuth(onSuccess = null, tab = 'register', meta = null) {
    pendingCallback = typeof onSuccess === 'function' ? onSuccess : null
    authTab.value = tab
    authPromptMeta.value = meta ? { ...DEFAULT_PROMPT_META, ...meta } : { ...DEFAULT_PROMPT_META }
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

  async function refreshMe() {
    if (!token.value) return null
    const res = await api.readerMe(token.value)
    saveSession(token.value, res.reader)
    return res
  }

  async function register({ name, phone, password }, onNotesSync) {
    const res = await api.readerRegister({ name, phone, password })
    saveSession(res.token, res.reader)
    questions.value = []
    questionsLoaded.value = false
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
    questions.value = []
    questionsLoaded.value = false
    if (typeof onNotesSync === 'function') await onNotesSync(res.notes || [])
    authModalOpen.value = false
    const cb = pendingCallback
    pendingCallback = null
    if (cb) cb()
    return res
  }

  async function updateProfile(payload) {
    if (!token.value) throw new Error('يرجى تسجيل الدخول أولًا.')
    const res = await api.readerUpdateProfile(token.value, payload)
    saveSession(token.value, res.reader)
    return res
  }

  async function updatePassword(payload) {
    if (!token.value) throw new Error('يرجى تسجيل الدخول أولًا.')
    return api.readerUpdatePassword(token.value, payload)
  }

  async function loadQuestions() {
    if (!token.value) {
      questions.value = []
      questionsLoaded.value = false
      return []
    }
    const res = await api.readerQuestions(token.value)
    questions.value = Array.isArray(res.questions) ? res.questions : []
    questionsLoaded.value = true
    if (user.value) {
      saveSession(token.value, {
        ...user.value,
        questions_count: questions.value.length,
        unread_replies_count: Number(res.unread_replies_count || 0),
      })
    }
    return questions.value
  }

  async function markQuestionRead(id) {
    if (!token.value) return
    const res = await api.readerMarkQuestionRead(token.value, id)
    if (res?.question) {
      const idx = questions.value.findIndex((q) => q.id === id)
      if (idx !== -1) questions.value.splice(idx, 1, res.question)
    }
    if (user.value) {
      saveSession(token.value, {
        ...user.value,
        unread_replies_count: Number(res?.unread_replies_count || 0),
      })
    }
  }

  async function deleteQuestion(id) {
    if (!token.value) return
    await api.readerDeleteQuestion(token.value, id)
    questions.value = questions.value.filter((q) => q.id !== id)
    if (user.value) {
      saveSession(token.value, {
        ...user.value,
        questions_count: questions.value.length,
      })
    }
  }

  async function logoutOthers() {
    if (!token.value) return null
    const res = await api.readerLogoutOthers(token.value)
    if (res?.reader) saveSession(token.value, res.reader)
    return res
  }

  async function logout(onCleared) {
    const t = token.value
    saveSession('', null)
    questions.value = []
    questionsLoaded.value = false
    if (typeof onCleared === 'function') onCleared()
    if (t) api.readerLogout(t).catch(() => {})
  }

  return {
    token,
    user,
    questions,
    questionsLoaded,
    isLoggedIn,
    unreadReplies,
    ready,
    authModalOpen,
    authTab,
    authPromptMeta,
    promptAuth,
    closeAuth,
    init,
    refreshMe,
    register,
    login,
    updateProfile,
    updatePassword,
    loadQuestions,
    markQuestionRead,
    deleteQuestion,
    logoutOthers,
    logout,
  }
})
