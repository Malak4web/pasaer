<script setup>
import { ref, computed } from 'vue'
import { useSavedStore } from '@/stores/saved'
import { useVideoStore } from '@/stores/videos'
import { useQuranStore } from '@/stores/quran'
import { usePlayerStore } from '@/stores/player'
import { date as formatDate, clock, toArDigits } from '@/utils/format'

const saved = useSavedStore()
const vs = useVideoStore()
const quran = useQuranStore()
const player = usePlayerStore()

const tab = ref('all') // 'all' | 'posts' | 'audios' | 'videos' | 'books' | 'quran' | 'notes'
const statusMsg = ref('')
const statusErr = ref('')
const undoState = ref(null) // { label, restore: () => void }
let undoTimer = null
const fileInput = ref(null)

const totalAll = computed(
  () =>
    saved.posts.length +
    saved.audios.length +
    vs.saved.length +
    saved.books.length +
    (quran.bookmarks?.length || 0) +
    saved.notes.length
)

const activeTabEmpty = computed(() => {
  if (totalAll.value === 0) return false
  if (tab.value === 'posts') return saved.posts.length === 0
  if (tab.value === 'audios') return saved.audios.length === 0
  if (tab.value === 'videos') return vs.saved.length === 0
  if (tab.value === 'books') return saved.books.length === 0
  if (tab.value === 'quran') return (quran.bookmarks?.length || 0) === 0
  if (tab.value === 'notes') return saved.notes.length === 0
  return false
})

function triggerUndo(label, restore) {
  clearTimeout(undoTimer)
  undoState.value = { label, restore }
  undoTimer = setTimeout(() => (undoState.value = null), 5000)
}

function runUndo() {
  if (!undoState.value) return
  undoState.value.restore()
  clearTimeout(undoTimer)
  undoState.value = null
}

function removeAudio(a) {
  saved.toggleAudio(a)
  triggerUndo(`تمت إزالة «${a.title}»`, () => saved.toggleAudio(a))
}
function removeVideo(v) {
  vs.toggleSave(v)
  triggerUndo(`تمت إزالة «${v.title}»`, () => vs.toggleSave(v))
}
function removePost(p) {
  saved.togglePost(p)
  triggerUndo(`تمت إزالة «${p.title}»`, () => saved.togglePost(p))
}
function removeBook(b) {
  saved.toggleBook(b)
  triggerUndo(`تمت إزالة «${b.title}»`, () => saved.toggleBook(b))
}
function removeBookmark(bm) {
  quran.toggleBookmark(bm)
  triggerUndo(`تمت إزالة علامة ${bm.surahName}`, () => quran.toggleBookmark(bm))
}
function removeNoteItem(n) {
  saved.removeNote(n.key)
  triggerUndo(`تمت إزالة ملاحظة «${n.title}»`, () => saved.saveNote(n))
}

function downloadBackup() {
  statusErr.value = ''
  const payload = saved.exportBackup()
  const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `basaer-backup-${new Date().toISOString().slice(0, 10)}.json`
  document.body.appendChild(a)
  a.click()
  a.remove()
  setTimeout(() => URL.revokeObjectURL(url), 3000)
  statusMsg.value = 'تم تنزيل نسخة احتياطية من محفوظاتك وفوائدك بنجاح.'
}

function triggerImport() {
  fileInput.value?.click()
}

async function onImportFile(e) {
  statusMsg.value = ''
  statusErr.value = ''
  const file = e.target.files?.[0]
  if (!file) return
  try {
    const text = await file.text()
    const json = JSON.parse(text)
    const count = saved.importBackup(json)
    statusMsg.value = `تم استعادة ${toArDigits(count)} قسم من بياناتك بنجاح. جاري التحديث...`
    setTimeout(() => window.location.reload(), 900)
  } catch (err) {
    statusErr.value = err?.message || 'تعذّر قراءة ملف النسخة الاحتياطية.'
  } finally {
    e.target.value = ''
  }
}
</script>

<template>
  <div class="page saved-page">
    <header class="sv-top">
      <div>
        <h1>محفوظاتي ومكتبتي</h1>
        <p>كل ما حفظته من منشورات وصوتيات ومرئيات وكتب وعلامات المصحف ودفتر فوائدك في مكان واحد.</p>
      </div>
      <div class="sv-backup">
        <button type="button" class="btn btn-soft" @click="downloadBackup">
          <i class="ti ti-download" aria-hidden="true"></i> تصدير نسخة احتياطية
        </button>
        <button type="button" class="btn btn-soft" @click="triggerImport">
          <i class="ti ti-upload" aria-hidden="true"></i> استيراد نسخة
        </button>
        <input ref="fileInput" type="file" accept="application/json" hidden @change="onImportFile" />
      </div>
    </header>

    <div v-if="statusMsg" class="notice ok" role="status">{{ statusMsg }}</div>
    <div v-if="statusErr" class="notice err" role="alert">{{ statusErr }}</div>

    <div v-if="undoState" class="undo-bar" role="status">
      <span>{{ undoState.label }}</span>
      <button type="button" class="undo-btn" @click="runUndo">تراجع</button>
    </div>

    <div class="tabs" role="group" aria-label="تصفية المحفوظات">
      <button :class="{ on: tab === 'all' }" @click="tab = 'all'">الكل <span>{{ toArDigits(totalAll) }}</span></button>
      <button :class="{ on: tab === 'notes' }" @click="tab = 'notes'">دفتر الفوائد <span>{{ toArDigits(saved.notes.length) }}</span></button>
      <button :class="{ on: tab === 'posts' }" @click="tab = 'posts'">المنشورات <span>{{ toArDigits(saved.posts.length) }}</span></button>
      <button :class="{ on: tab === 'audios' }" @click="tab = 'audios'">الصوتيات <span>{{ toArDigits(saved.audios.length) }}</span></button>
      <button :class="{ on: tab === 'videos' }" @click="tab = 'videos'">المرئيات <span>{{ toArDigits(vs.saved.length) }}</span></button>
      <button :class="{ on: tab === 'books' }" @click="tab = 'books'">الكتب <span>{{ toArDigits(saved.books.length) }}</span></button>
      <button :class="{ on: tab === 'quran' }" @click="tab = 'quran'">علامات المصحف <span>{{ toArDigits(quran.bookmarks?.length || 0) }}</span></button>
    </div>

    <div v-if="totalAll === 0" class="empty-box">
      <i class="ti ti-bookmark" aria-hidden="true"></i>
      <h2>لا توجد محفوظات بعد</h2>
      <p>اضغط على أيقونة الحفظ <i class="ti ti-bookmark"></i> أو دفتر الفوائد <i class="ti ti-notebook"></i> في أي محتوى لتجده هنا بسهولة.</p>
    </div>

    <div v-else-if="activeTabEmpty" class="empty-box">
      <i class="ti ti-folder-open" aria-hidden="true"></i>
      <h2>لا توجد عناصر في هذا القسم بعد</h2>
      <p>يمكنك تصفح باقي الأقسام من التبويبات بالأعلى.</p>
    </div>

    <template v-else>
      <!-- دفتر الفوائد والملاحظات الشخصية -->
      <section v-if="(tab === 'all' || tab === 'notes') && saved.notes.length" class="sv-sec">
        <h2><i class="ti ti-notebook"></i> دفتر فوائدي وملاحظاتي</h2>
        <div class="sv-list">
          <div v-for="n in saved.notes" :key="n.key" class="sv-row">
            <span class="ico"><i class="ti ti-notebook"></i></span>
            <RouterLink :to="n.url || '/'" class="sv-info">
              <strong>{{ n.title }}</strong>
              <span class="note-preview">{{ n.text }}</span>
            </RouterLink>
            <button type="button" class="rm-btn" aria-label="إزالة الملاحظة" @click="removeNoteItem(n)">
              <i class="ti ti-trash"></i>
            </button>
          </div>
        </div>
      </section>

      <!-- الصوتيات المحفوظة -->
      <section v-if="(tab === 'all' || tab === 'audios') && saved.audios.length" class="sv-sec">
        <h2><i class="ti ti-headphones"></i> الصوتيات المحفوظة</h2>
        <div class="sv-list">
          <div v-for="a in saved.audios" :key="a.id" class="sv-row">
            <button
              type="button"
              class="play-dot"
              :aria-label="player.isCurrent(a.id) && player.playing ? `إيقاف ${a.title}` : `تشغيل ${a.title}`"
              @click="player.play(a, saved.audios)"
            >
              <i class="ti" :class="player.isCurrent(a.id) && player.playing ? 'ti-player-pause' : 'ti-player-play'"></i>
            </button>
            <RouterLink :to="`/audio/${a.id}`" class="sv-info">
              <strong>{{ a.title }}</strong>
              <span><template v-if="a.duration">{{ clock(a.duration) }} · </template>{{ formatDate(a.date) }}</span>
            </RouterLink>
            <button type="button" class="rm-btn" aria-label="إزالة الصوتية" @click="removeAudio(a)">
              <i class="ti ti-trash"></i>
            </button>
          </div>
        </div>
      </section>

      <!-- المرئيات المحفوظة -->
      <section v-if="(tab === 'all' || tab === 'videos') && vs.saved.length" class="sv-sec">
        <h2><i class="ti ti-player-play"></i> شاهد لاحقًا (المرئيات)</h2>
        <div class="sv-list">
          <div v-for="v in vs.saved" :key="v.id" class="sv-row">
            <span class="ico"><i class="ti ti-player-play"></i></span>
            <RouterLink :to="`/videos/${v.id}`" class="sv-info">
              <strong>{{ v.title }}</strong>
              <span><template v-if="v.duration">{{ clock(v.duration) }} · </template>{{ formatDate(v.date) }}</span>
            </RouterLink>
            <button type="button" class="rm-btn" aria-label="إزالة الفيديو" @click="removeVideo(v)">
              <i class="ti ti-trash"></i>
            </button>
          </div>
        </div>
      </section>

      <!-- المنشورات المحفوظة -->
      <section v-if="(tab === 'all' || tab === 'posts') && saved.posts.length" class="sv-sec">
        <h2><i class="ti ti-notes"></i> المنشورات والخواطر</h2>
        <div class="sv-list">
          <div v-for="p in saved.posts" :key="p.id" class="sv-row">
            <span class="ico"><i class="ti ti-notes"></i></span>
            <RouterLink :to="`/posts/${p.id}`" class="sv-info">
              <strong>{{ p.title }}</strong>
              <span>{{ formatDate(p.date) }}</span>
            </RouterLink>
            <button type="button" class="rm-btn" aria-label="إزالة المنشور" @click="removePost(p)">
              <i class="ti ti-trash"></i>
            </button>
          </div>
        </div>
      </section>

      <!-- الكتب المحفوظة -->
      <section v-if="(tab === 'all' || tab === 'books') && saved.books.length" class="sv-sec">
        <h2><i class="ti ti-books"></i> الكتب التراثية المحفوظة</h2>
        <div class="sv-list">
          <div v-for="b in saved.books" :key="b.id" class="sv-row">
            <span class="ico"><i class="ti ti-book"></i></span>
            <RouterLink :to="`/books/${b.id}`" class="sv-info">
              <strong>{{ b.title }}</strong>
              <span>{{ b.author }} <template v-if="b.category_name">· {{ b.category_name }}</template></span>
            </RouterLink>
            <button type="button" class="rm-btn" aria-label="إزالة الكتاب" @click="removeBook(b)">
              <i class="ti ti-trash"></i>
            </button>
          </div>
        </div>
      </section>

      <!-- علامات المصحف -->
      <section v-if="(tab === 'all' || tab === 'quran') && quran.bookmarks?.length" class="sv-sec">
        <h2><i class="ti ti-book-2"></i> علامات المصحف الشريف</h2>
        <div class="sv-list">
          <div v-for="bm in quran.bookmarks" :key="`${bm.surah}:${bm.ayah}`" class="sv-row">
            <span class="ico"><i class="ti ti-bookmark-check"></i></span>
            <RouterLink :to="bm.page ? `/quran?page=${bm.page}` : '/quran'" class="sv-info">
              <strong>{{ bm.surahName }} — الآية {{ toArDigits(bm.ayah) }}<template v-if="bm.page"> (ص {{ toArDigits(bm.page) }})</template></strong>
              <span v-if="bm.text">{{ bm.text.slice(0, 90) }}…</span>
            </RouterLink>
            <button type="button" class="rm-btn" aria-label="إزالة العلامة" @click="removeBookmark(bm)">
              <i class="ti ti-trash"></i>
            </button>
          </div>
        </div>
      </section>
    </template>
  </div>
</template>

<style scoped>
.saved-page { gap: 20px; }
.sv-top { display: flex; align-items: flex-end; justify-content: space-between; flex-wrap: wrap; gap: 14px; }
.sv-top h1 { font-size: 26px; margin: 0 0 4px; }
.sv-top p { color: var(--text-2); font-size: 14.5px; margin: 0; }
.sv-backup { display: flex; flex-wrap: wrap; gap: 8px; }
.btn {
  display: inline-flex; align-items: center; gap: 6px;
  height: 40px; padding: 0 14px; border-radius: 999px;
  font-size: 13.5px; font-weight: 500;
}
.btn-soft { background: var(--card); border: 1px solid var(--border); color: var(--text-2); }
.btn-soft:hover { border-color: var(--primary); color: var(--primary); }

.notice { padding: 12px 16px; border-radius: 12px; font-size: 14px; }
.notice.ok { background: var(--primary-soft); color: var(--primary); }
.notice.err { background: var(--danger-bg); color: var(--danger-text); }

.undo-bar {
  display: flex; align-items: center; justify-content: space-between; gap: 12px;
  padding: 12px 16px; border-radius: 14px;
  background: var(--text); color: var(--bg); font-size: 14px;
}
.undo-btn {
  padding: 5px 14px; border-radius: 999px;
  background: var(--primary); color: var(--on-primary); font-weight: 600; font-size: 13px;
}

.tabs { display: flex; gap: 6px; border-bottom: 1px solid var(--border); overflow-x: auto; scrollbar-width: none; }
.tabs::-webkit-scrollbar { display: none; }
.tabs button {
  padding: 10px 12px; font-size: 14px; color: var(--text-2);
  border-bottom: 2px solid transparent; margin-bottom: -1px; white-space: nowrap;
}
.tabs button.on { color: var(--primary); border-color: var(--primary); font-weight: 600; }
.tabs span { font-size: 12px; color: var(--text-3); }

.empty-box {
  background: var(--surface); border-radius: 18px; padding: 42px 24px;
  text-align: center; display: flex; flex-direction: column; align-items: center; gap: 8px;
}
.empty-box > .ti { font-size: 40px; color: var(--primary); }
.empty-box h2 { font-size: 18px; margin: 0; }
.empty-box p { color: var(--text-2); font-size: 14px; max-width: 42ch; }

.sv-sec { display: flex; flex-direction: column; gap: 10px; }
.sv-sec h2 { font-size: 17px; display: inline-flex; align-items: center; gap: 7px; color: var(--text); }
.sv-sec h2 .ti { color: var(--primary); }
.sv-list { background: var(--card); border: 1px solid var(--border); border-radius: 16px; overflow: hidden; }
.sv-row {
  display: flex; align-items: center; gap: 12px;
  padding: 12px 16px; border-bottom: 1px solid var(--border);
}
.sv-row:last-child { border-bottom: 0; }
.ico, .play-dot {
  width: 40px; height: 40px; border-radius: 50%; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary);
  display: grid; place-items: center; font-size: 17px;
}
.play-dot:hover { background: var(--primary); color: var(--on-primary); }
.sv-info { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.sv-info strong { font-size: 14.5px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.sv-info span { font-size: 12.5px; color: var(--text-3); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.note-preview { white-space: normal !important; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; color: var(--text-2) !important; }
.rm-btn {
  width: 40px; height: 40px; border-radius: 50%;
  display: grid; place-items: center; color: var(--text-3);
}
.rm-btn:hover { background: var(--danger-bg); color: var(--danger-text); }
</style>
