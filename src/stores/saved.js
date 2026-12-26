import { defineStore } from 'pinia'
import { ref, computed } from 'vue'

const KEYS = {
  posts: 'basaer:posts:saved',
  audios: 'basaer:audios:saved',
  books: 'basaer:books:saved',
  lessonsRead: 'basaer:lessons:read',
  notes: 'basaer:notes',
}

const ALL_BACKUP_KEYS = [
  'basaer:posts:saved',
  'basaer:audios:saved',
  'basaer:books:saved',
  'basaer:lessons:read',
  'basaer:notes',
  'basaer:study-notes',
  'basaer:videos:saved',
  'basaer:videos:watched',
  'basaer:library:recents',
  'basaer:progress',
  'basaer:quran:bookmarks',
  'basaer:quran:last',
  'basaer:quran:prefs',
  'basaer:prayer-city',
  'basaer:theme',
]

function readJson(key, fallback) {
  try {
    const raw = localStorage.getItem(key)
    return raw ? JSON.parse(raw) : fallback
  } catch {
    return fallback
  }
}

function writeJson(key, val) {
  try {
    localStorage.setItem(key, JSON.stringify(val))
  } catch {}
}

export const useSavedStore = defineStore('saved', () => {
  const posts = ref(readJson(KEYS.posts, []))
  const audios = ref(readJson(KEYS.audios, []))
  const books = ref(readJson(KEYS.books, []))
  const readLessons = ref(readJson(KEYS.lessonsRead, []))
  const notes = ref(readJson(KEYS.notes, []))

  function getNote(key) {
    return notes.value.find((n) => n.key === key) || null
  }
  function saveNote({ key, title, kind, url, text }) {
    const clean = String(text || '').trim()
    if (!clean) {
      notes.value = notes.value.filter((n) => n.key !== key)
    } else {
      const next = { key, title, kind, url, text: clean, updatedAt: Date.now() }
      notes.value = [next, ...notes.value.filter((n) => n.key !== key)]
    }
    writeJson(KEYS.notes, notes.value)
  }
  function removeNote(key) {
    notes.value = notes.value.filter((n) => n.key !== key)
    writeJson(KEYS.notes, notes.value)
  }

  function isPostSaved(id) {
    return posts.value.some((p) => p.id === id)
  }
  function togglePost(post) {
    if (!post?.id) return
    if (isPostSaved(post.id)) posts.value = posts.value.filter((p) => p.id !== post.id)
    else posts.value = [post, ...posts.value]
    writeJson(KEYS.posts, posts.value)
  }

  function isAudioSaved(id) {
    return audios.value.some((a) => a.id === id)
  }
  function toggleAudio(audio) {
    if (!audio?.id) return
    if (isAudioSaved(audio.id)) audios.value = audios.value.filter((a) => a.id !== audio.id)
    else audios.value = [audio, ...audios.value]
    writeJson(KEYS.audios, audios.value)
  }

  function isBookSaved(id) {
    return books.value.some((b) => Number(b.id) === Number(id))
  }
  function toggleBook(book) {
    if (!book?.id) return
    const id = Number(book.id)
    if (isBookSaved(id)) books.value = books.value.filter((b) => Number(b.id) !== id)
    else books.value = [{ id, title: book.title, author: book.author, category_name: book.category_name, author_death: book.author_death }, ...books.value]
    writeJson(KEYS.books, books.value)
  }

  function markLessonRead(id) {
    const num = Number(id)
    if (!num || readLessons.value.includes(num)) return
    readLessons.value = [num, ...readLessons.value].slice(0, 500)
    writeJson(KEYS.lessonsRead, readLessons.value)
  }
  function isLessonRead(id) {
    return readLessons.value.includes(Number(id))
  }

  const totalSaved = computed(() => posts.value.length + audios.value.length + books.value.length)

  function exportBackup() {
    const data = {}
    for (const k of ALL_BACKUP_KEYS) {
      try {
        const val = localStorage.getItem(k)
        if (val !== null) data[k] = val
      } catch {}
    }
    return {
      app: 'basaer',
      version: 1,
      exportedAt: new Date().toISOString(),
      data,
    }
  }

  function importBackup(payload) {
    if (!payload || payload.app !== 'basaer' || typeof payload.data !== 'object') {
      throw new Error('ملف النسخة الاحتياطية غير صالح.')
    }
    let count = 0
    for (const k of ALL_BACKUP_KEYS) {
      if (typeof payload.data[k] === 'string') {
        try {
          localStorage.setItem(k, payload.data[k])
          count++
        } catch {}
      }
    }
    posts.value = readJson(KEYS.posts, [])
    audios.value = readJson(KEYS.audios, [])
    books.value = readJson(KEYS.books, [])
    readLessons.value = readJson(KEYS.lessonsRead, [])
    notes.value = readJson(KEYS.notes, [])
    return count
  }

  return {
    posts,
    audios,
    books,
    readLessons,
    notes,
    totalSaved,
    isPostSaved,
    togglePost,
    isAudioSaved,
    toggleAudio,
    isBookSaved,
    toggleBook,
    markLessonRead,
    isLessonRead,
    getNote,
    saveNote,
    removeNote,
    exportBackup,
    importBackup,
  }
})
