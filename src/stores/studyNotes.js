import { defineStore } from 'pinia'
import { ref, computed } from 'vue'
import { api } from '@/api'
import { useReaderStore } from './reader'

const KEY = 'basaer:study-notes'

function loadNotes() {
  try {
    const raw = localStorage.getItem(KEY)
    const parsed = raw ? JSON.parse(raw) : []
    return Array.isArray(parsed) ? parsed : []
  } catch {
    return []
  }
}

function saveNotes(list) {
  try {
    localStorage.setItem(KEY, JSON.stringify(list))
  } catch {}
}

function uid() {
  return Date.now().toString(36) + Math.random().toString(36).slice(2, 7)
}

export const useStudyNotesStore = defineStore('studyNotes', () => {
  const reader = useReaderStore()
  const notes = ref(loadNotes())
  const isOpen = ref(false)
  const activeNoteId = ref(notes.value[0]?.id || null)
  const syncing = ref(false)
  const syncTimers = new Map()

  // Live reading context published by BookReaderView
  const currentContext = ref(null)

  const activeNote = computed(() => notes.value.find((n) => n.id === activeNoteId.value) || null)

  function persistLocal() {
    saveNotes(notes.value)
  }

  function hydrateFromCloud(cloudNotes) {
    if (!Array.isArray(cloudNotes)) return
    notes.value = cloudNotes
    if (!notes.value.some((n) => n.id === activeNoteId.value)) {
      activeNoteId.value = notes.value[0]?.id || null
    }
    persistLocal()
  }

  async function mergeLocalToCloud(cloudNotes = []) {
    if (!reader.token) return
    // If user had local notes before logging in, push them up and get merged cloud list
    const local = loadNotes()
    if (local.length) {
      try {
        const res = await api.readerBulkSyncNotes(reader.token, local)
        if (Array.isArray(res?.notes)) {
          hydrateFromCloud(res.notes)
          return
        }
      } catch {}
    }
    hydrateFromCloud(cloudNotes)
  }

  function scheduleCloudUpsert(note) {
    if (!reader.token || !note?.id) return
    const existingTimer = syncTimers.get(note.id)
    if (existingTimer) clearTimeout(existingTimer)
    syncTimers.set(
      note.id,
      setTimeout(async () => {
        syncTimers.delete(note.id)
        if (!reader.token) return
        syncing.value = true
        try {
          await api.readerUpsertNote(reader.token, note.id, {
            title: note.title,
            body: note.body,
            citations: note.citations || [],
            updatedAt: note.updatedAt,
          })
        } catch {} finally {
          syncing.value = false
        }
      }, 550)
    )
  }

  function clearOnLogout() {
    isOpen.value = false
    notes.value = []
    activeNoteId.value = null
    persistLocal()
  }

  function setContext(ctx) {
    currentContext.value = ctx
  }

  function clearContext() {
    currentContext.value = null
  }

  function ensureOpened(initialTitle = '') {
    if (!notes.value.length) {
      createNote(initialTitle || 'فوائد القراءة')
    } else if (!activeNoteId.value) {
      activeNoteId.value = notes.value[0].id
    }
    isOpen.value = true
  }

  function open(initialTitle = '') {
    if (!reader.isLoggedIn) {
      reader.promptAuth(() => ensureOpened(initialTitle), 'register')
      return false
    }
    ensureOpened(initialTitle)
    return true
  }

  function close() {
    isOpen.value = false
  }

  function toggle() {
    if (isOpen.value) close()
    else open()
  }

  function createNote(title = '', initialCitation = null) {
    const note = {
      id: uid(),
      title: title.trim() || 'ملاحظة علمية جديدة',
      body: '',
      citations: initialCitation ? [{ id: uid(), ...initialCitation, addedAt: Date.now() }] : [],
      createdAt: Date.now(),
      updatedAt: Date.now(),
    }
    notes.value = [note, ...notes.value]
    activeNoteId.value = note.id
    persistLocal()
    scheduleCloudUpsert(note)
    return note
  }

  function selectNote(id) {
    activeNoteId.value = id
  }

  function updateActive({ title, body }) {
    const n = activeNote.value
    if (!n) return
    if (title !== undefined) n.title = title
    if (body !== undefined) n.body = body
    n.updatedAt = Date.now()
    persistLocal()
    scheduleCloudUpsert(n)
  }

  function deleteNote(id) {
    notes.value = notes.value.filter((n) => n.id !== id)
    if (activeNoteId.value === id) {
      activeNoteId.value = notes.value[0]?.id || null
    }
    persistLocal()
    if (reader.token) {
      api.readerDeleteNote(reader.token, id).catch(() => {})
    }
  }

  function addCitationToActive(citation, { appendQuote = false } = {}) {
    if (!reader.isLoggedIn) {
      reader.promptAuth(() => {
        ensureOpened(citation.bookTitle ? `فوائد: ${citation.bookTitle}` : 'فوائد القراءة')
        addCitationToActive(citation, { appendQuote })
      }, 'register')
      return
    }
    if (!activeNote.value) {
      createNote(citation.bookTitle ? `فوائد: ${citation.bookTitle}` : 'فوائد القراءة')
    }
    const n = activeNote.value
    if (!n) return

    const exists = !citation.quote && n.citations.some(
      (c) => Number(c.bookId) === Number(citation.bookId) && Number(c.page) === Number(citation.page) && !c.quote
    )
    if (!exists) {
      n.citations.unshift({
        id: uid(),
        bookId: citation.bookId,
        bookTitle: citation.bookTitle,
        author: citation.author || '',
        page: Number(citation.page) || 1,
        vol: citation.vol || '',
        bookPage: citation.bookPage || '',
        quote: (citation.quote || '').trim().slice(0, 420),
        addedAt: Date.now(),
      })
    }

    if (appendQuote && citation.quote) {
      const loc = [citation.vol ? `ج ${citation.vol}` : '', `ص ${citation.bookPage || citation.page}`].filter(Boolean).join('، ')
      const block = `«${citation.quote.trim()}»\n— [${citation.bookTitle}، ${loc}]`
      n.body = n.body ? `${n.body.trimEnd()}\n\n${block}\n` : `${block}\n`
    }

    n.updatedAt = Date.now()
    persistLocal()
    scheduleCloudUpsert(n)
  }

  function removeCitation(noteId, citationId) {
    const n = notes.value.find((x) => x.id === noteId)
    if (!n) return
    n.citations = n.citations.filter((c) => c.id !== citationId)
    n.updatedAt = Date.now()
    persistLocal()
    scheduleCloudUpsert(n)
  }

  function countForBook(bookId) {
    const id = Number(bookId)
    if (!id) return 0
    return notes.value.reduce(
      (sum, n) => sum + (n.citations || []).filter((c) => Number(c.bookId) === id).length,
      0
    )
  }

  return {
    notes,
    isOpen,
    activeNoteId,
    activeNote,
    syncing,
    currentContext,
    setContext,
    clearContext,
    hydrateFromCloud,
    mergeLocalToCloud,
    clearOnLogout,
    open,
    close,
    toggle,
    createNote,
    selectNote,
    updateActive,
    deleteNote,
    addCitationToActive,
    removeCitation,
    countForBook,
  }
})
