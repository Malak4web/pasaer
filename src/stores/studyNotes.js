import { defineStore } from 'pinia'
import { ref, computed } from 'vue'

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
  const notes = ref(loadNotes())
  const isOpen = ref(false)
  const activeNoteId = ref(notes.value[0]?.id || null)

  // Live reading context published by BookReaderView so the open notebook always knows the exact book & page
  const currentContext = ref(null)
  // { bookId, bookTitle, author, page, vol, bookPage }

  const activeNote = computed(() => notes.value.find((n) => n.id === activeNoteId.value) || null)

  function persist() {
    saveNotes(notes.value)
  }

  function setContext(ctx) {
    currentContext.value = ctx
  }

  function clearContext() {
    currentContext.value = null
  }

  function open(initialTitle = '') {
    if (!notes.value.length) {
      createNote(initialTitle || 'فوائد القراءة')
    } else if (!activeNoteId.value) {
      activeNoteId.value = notes.value[0].id
    }
    isOpen.value = true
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
    persist()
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
    persist()
  }

  function deleteNote(id) {
    notes.value = notes.value.filter((n) => n.id !== id)
    if (activeNoteId.value === id) {
      activeNoteId.value = notes.value[0]?.id || null
    }
    persist()
  }

  function addCitationToActive(citation, { appendQuote = false } = {}) {
    if (!activeNote.value) {
      createNote(citation.bookTitle ? `فوائد: ${citation.bookTitle}` : 'فوائد القراءة')
    }
    const n = activeNote.value
    if (!n) return

    // Avoid duplicate exact page citation unless a distinct quote is attached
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
    persist()
  }

  function removeCitation(noteId, citationId) {
    const n = notes.value.find((x) => x.id === noteId)
    if (!n) return
    n.citations = n.citations.filter((c) => c.id !== citationId)
    n.updatedAt = Date.now()
    persist()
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
    currentContext,
    setContext,
    clearContext,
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
