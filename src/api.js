import { extractId } from './utils/slug'

const API_ORIGIN = (import.meta.env.VITE_API_URL || '').replace(/\/$/, '')
const BASE = API_ORIGIN + '/api'

export function shareUrl(type, id) {
  const origin = API_ORIGIN || window.location.origin
  return `${origin}/share/${type}/${id}`
}

export class ApiError extends Error {
  constructor(status, message) {
    super(message)
    this.status = status
  }
}

async function request(path, { params, method = 'GET', body, token, signal } = {}) {
  const url = new URL(BASE + path, window.location.origin)
  Object.entries(params || {}).forEach(([k, v]) => {
    if (v !== undefined && v !== null && v !== '') url.searchParams.set(k, v)
  })

  const headers = { Accept: 'application/json' }
  if (token) headers.Authorization = `Bearer ${token}`
  const init = { method, signal, headers }
  if (body !== undefined) {
    headers['Content-Type'] = 'application/json'
    init.body = JSON.stringify(body)
  }

  let res
  try {
    res = await fetch(url, init)
  } catch (e) {
    if (e.name === 'AbortError') throw e
    throw new ApiError(0, 'تعذّر الاتصال بالسيرفر. تأكد من اتصالك بالإنترنت.')
  }

  if (res.status === 204) return null
  if (!res.ok) {
    let msg = res.status === 404 ? 'المحتوى غير موجود.' : 'حصلت مشكلة في السيرفر. حاول تاني.'
    try {
      const errJson = await res.json()
      if (errJson?.message) msg = errJson.message
    } catch {}
    throw new ApiError(res.status, msg)
  }
  return res.json()
}

export const api = {
  site: () => request('/site'),
  home: () => request('/home'),
  feed: (params) => request('/feed', { params }),
  search: (q) => request('/search', { params: { q } }),

  videos: (params) => request('/videos', { params }),
  video: (id) => request(`/videos/${extractId(id)}`),

  audios: (params) => request('/audios', { params }),
  audio: (id) => request(`/audios/${extractId(id)}`),
  audioPlayed: (id) => request(`/audios/${extractId(id)}/played`, { method: 'POST' }).catch(() => {}),

  lessons: (params) => request('/lessons', { params }),
  lesson: (id) => request(`/lessons/${extractId(id)}`),

  posts: (params) => request('/posts', { params }),
  post: (id) => request(`/posts/${extractId(id)}`),

  seriesList: () => request('/series'),
  series: (id) => request(`/series/${extractId(id)}`),

  topic: (slug, params) => request(`/topics/${slug}`, { params }),

  libraryBooks: (params) => request('/library/books', { params }),
  libraryBook: (id) => request(`/library/books/${extractId(id)}`),
  libraryPage: (id, pg) => request(`/library/books/${extractId(id)}/page/${pg}`),
  librarySearchBook: (id, q) => request(`/library/books/${extractId(id)}/search`, { params: { q } }),

  publicQuestions: (params) => request('/questions/public', { params }),
  submitQuestion: (body, token) => request('/questions', { method: 'POST', body, token }),

  // حسابات القراء، الأسئلة والردود، ودفتر طالب العلم
  readerRegister: (body) => request('/reader/register', { method: 'POST', body }),
  readerLogin: (body) => request('/reader/login', { method: 'POST', body }),
  readerMe: (token) => request('/reader/me', { token }),
  readerLogout: (token) => request('/reader/logout', { method: 'POST', token }),
  readerLogoutOthers: (token) => request('/reader/logout-others', { method: 'POST', token }),
  readerUpdateProfile: (token, body) => request('/reader/profile', { method: 'PUT', token, body }),
  readerUpdatePassword: (token, body) => request('/reader/password', { method: 'PUT', token, body }),
  readerQuestions: (token) => request('/reader/questions', { token }),
  readerMarkQuestionRead: (token, id) => request(`/reader/questions/${id}/read`, { method: 'POST', token }),
  readerDeleteQuestion: (token, id) => request(`/reader/questions/${id}`, { method: 'DELETE', token }),
  readerBulkSyncNotes: (token, notes) => request('/reader/notes/bulk', { method: 'POST', token, body: { notes } }),
  readerUpsertNote: (token, clientId, note) => request(`/reader/notes/${encodeURIComponent(clientId)}`, { method: 'PUT', token, body: note }),
  readerDeleteNote: (token, clientId) => request(`/reader/notes/${encodeURIComponent(clientId)}`, { method: 'DELETE', token }),

  // سجل التسميع والحفظ السحابي (ترتيل)
  readerTarteelSessions: (token) => request('/reader/tarteel/sessions', { token }),
  readerBulkSyncTarteelSessions: (token, sessions) => request('/reader/tarteel/sessions/bulk', { method: 'POST', token, body: { sessions } }),
  readerUpsertTarteelSession: (token, clientId, session) => request(`/reader/tarteel/sessions/${encodeURIComponent(clientId)}`, { method: 'PUT', token, body: session }),
  readerDeleteTarteelSession: (token, clientId) => request(`/reader/tarteel/sessions/${encodeURIComponent(clientId)}`, { method: 'DELETE', token }),
}
