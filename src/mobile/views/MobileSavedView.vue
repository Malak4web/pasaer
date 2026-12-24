<script setup>
import { ref, computed } from 'vue'
import { useSavedStore } from '@/stores/saved'
import { useVideoStore } from '@/stores/videos'
import { useQuranStore } from '@/stores/quran'
import { usePlayerStore } from '@/stores/player'
import { clock, toArDigits } from '@/utils/format'

const saved = useSavedStore()
const vs = useVideoStore()
const quran = useQuranStore()
const player = usePlayerStore()

const tab = ref('all')
const statusMsg = ref('')
const statusErr = ref('')
const undoState = ref(null)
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
  triggerUndo(`أُزيلت «${a.title}»`, () => saved.toggleAudio(a))
}
function removeVideo(v) {
  vs.toggleSave(v)
  triggerUndo(`أُزيل «${v.title}»`, () => vs.toggleSave(v))
}
function removePost(p) {
  saved.togglePost(p)
  triggerUndo(`أُزيل «${p.title}»`, () => saved.togglePost(p))
}
function removeBook(b) {
  saved.toggleBook(b)
  triggerUndo(`أُزيل «${b.title}»`, () => saved.toggleBook(b))
}
function removeBookmark(bm) {
  quran.toggleBookmark(bm)
  triggerUndo(`أُزيلت علامة ${bm.surahName}`, () => quran.toggleBookmark(bm))
}
function removeNoteItem(n) {
  saved.removeNote(n.key)
  triggerUndo(`أُزيلت ملاحظة «${n.title}»`, () => saved.saveNote(n))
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
  statusMsg.value = 'تم تنزيل نسخة احتياطية بنجاح.'
}

async function onImportFile(e) {
  statusMsg.value = ''
  statusErr.value = ''
  const file = e.target.files?.[0]
  if (!file) return
  try {
    const json = JSON.parse(await file.text())
    const count = saved.importBackup(json)
    statusMsg.value = `تم استعادة ${toArDigits(count)} قسم بنجاح. جاري التحديث...`
    setTimeout(() => window.location.reload(), 900)
  } catch (err) {
    statusErr.value = err?.message || 'ملف النسخة الاحتياطية غير صالح.'
  } finally {
    e.target.value = ''
  }
}
</script>

<template>
  <div class="m-screen m-saved">
    <!-- Category Filter Chips -->
    <div class="m-chips" role="tablist" aria-label="أقسام المحفوظات">
      <button type="button" class="m-chip" :class="{ on: tab === 'all' }" @click="tab = 'all'">
        الكل <span class="cnt">{{ toArDigits(totalAll) }}</span>
      </button>
      <button type="button" class="m-chip" :class="{ on: tab === 'audios' }" @click="tab = 'audios'">
        الصوتيات <span class="cnt">{{ toArDigits(saved.audios.length) }}</span>
      </button>
      <button type="button" class="m-chip" :class="{ on: tab === 'videos' }" @click="tab = 'videos'">
        المرئيات <span class="cnt">{{ toArDigits(vs.saved.length) }}</span>
      </button>
      <button type="button" class="m-chip" :class="{ on: tab === 'posts' }" @click="tab = 'posts'">
        المنشورات <span class="cnt">{{ toArDigits(saved.posts.length) }}</span>
      </button>
      <button type="button" class="m-chip" :class="{ on: tab === 'books' }" @click="tab = 'books'">
        الكتب <span class="cnt">{{ toArDigits(saved.books.length) }}</span>
      </button>
      <button type="button" class="m-chip" :class="{ on: tab === 'quran' }" @click="tab = 'quran'">
        القرآن <span class="cnt">{{ toArDigits(quran.bookmarks?.length || 0) }}</span>
      </button>
      <button type="button" class="m-chip" :class="{ on: tab === 'notes' }" @click="tab = 'notes'">
        فوائدي <span class="cnt">{{ toArDigits(saved.notes.length) }}</span>
      </button>
    </div>

    <div v-if="statusMsg" class="ms-alert ok">{{ statusMsg }}</div>
    <div v-if="statusErr" class="ms-alert err">{{ statusErr }}</div>

    <!-- Empty Library -->
    <div v-if="totalAll === 0" class="ms-empty">
      <i class="ti ti-bookmark"></i>
      <h3>مكتبتك الشخصية فارغة</h3>
      <p>احفظ الصوتيات والمرئيات والمنشورات والكتب وآيات المصحف لتعود إليها بسهولة في أي وقت.</p>
    </div>

    <div v-else-if="activeTabEmpty" class="ms-empty">
      <i class="ti ti-folder-open"></i>
      <p>لا توجد عناصر محفوظة في هذا القسم بعد.</p>
    </div>

    <!-- Audios -->
    <section v-if="(tab === 'all' || tab === 'audios') && saved.audios.length" class="ms-sec">
      <div class="m-sec-head"><h2>الصوتيات المحفوظة</h2></div>
      <div class="m-group-card">
        <div v-for="a in saved.audios" :key="a.id" class="ms-row">
          <button type="button" class="ms-ico-btn play" @click="player.play(a, saved.audios)">
            <i class="ti" :class="player.isCurrent(a.id) && player.playing ? 'ti-player-pause-filled' : 'ti-player-play-filled'"></i>
          </button>
          <RouterLink :to="`/audio/${a.id}`" class="ms-txt">
            <strong>{{ a.title }}</strong>
            <small v-if="a.duration">{{ clock(a.duration) }}</small>
          </RouterLink>
          <button type="button" class="ms-del" aria-label="إزالة" @click="removeAudio(a)">
            <i class="ti ti-trash"></i>
          </button>
        </div>
      </div>
    </section>

    <!-- Videos -->
    <section v-if="(tab === 'all' || tab === 'videos') && vs.saved.length" class="ms-sec">
      <div class="m-sec-head"><h2>شاهد لاحقًا</h2></div>
      <div class="m-group-card">
        <div v-for="v in vs.saved" :key="v.id" class="ms-row">
          <span class="ms-ico-btn"><i class="ti ti-player-play"></i></span>
          <RouterLink :to="`/videos/${v.id}`" class="ms-txt">
            <strong>{{ v.title }}</strong>
            <small v-if="v.topic">{{ v.topic.name }}</small>
          </RouterLink>
          <button type="button" class="ms-del" aria-label="إزالة" @click="removeVideo(v)">
            <i class="ti ti-trash"></i>
          </button>
        </div>
      </div>
    </section>

    <!-- Posts -->
    <section v-if="(tab === 'all' || tab === 'posts') && saved.posts.length" class="ms-sec">
      <div class="m-sec-head"><h2>المنشورات المحفوظة</h2></div>
      <div class="m-group-card">
        <div v-for="p in saved.posts" :key="p.id" class="ms-row">
          <span class="ms-ico-btn"><i class="ti ti-notes"></i></span>
          <RouterLink :to="`/posts/${p.id}`" class="ms-txt">
            <strong>{{ p.title }}</strong>
            <small v-if="p.topic">{{ p.topic.name }}</small>
          </RouterLink>
          <button type="button" class="ms-del" aria-label="إزالة" @click="removePost(p)">
            <i class="ti ti-trash"></i>
          </button>
        </div>
      </div>
    </section>

    <!-- Books -->
    <section v-if="(tab === 'all' || tab === 'books') && saved.books.length" class="ms-sec">
      <div class="m-sec-head"><h2>الكتب المحفوظة</h2></div>
      <div class="m-group-card">
        <div v-for="b in saved.books" :key="b.id" class="ms-row">
          <span class="ms-ico-btn"><i class="ti ti-book"></i></span>
          <RouterLink :to="`/books/${b.id}`" class="ms-txt">
            <strong>{{ b.title }}</strong>
            <small>{{ b.author }}</small>
          </RouterLink>
          <button type="button" class="ms-del" aria-label="إزالة" @click="removeBook(b)">
            <i class="ti ti-trash"></i>
          </button>
        </div>
      </div>
    </section>

    <!-- Quran Bookmarks -->
    <section v-if="(tab === 'all' || tab === 'quran') && quran.bookmarks?.length" class="ms-sec">
      <div class="m-sec-head"><h2>علامات المصحف</h2></div>
      <div class="m-group-card">
        <div v-for="bm in quran.bookmarks" :key="bm.key" class="ms-row">
          <span class="ms-ico-btn"><i class="ti ti-book-2"></i></span>
          <RouterLink :to="`/quran?surah=${bm.surah}&ayah=${bm.ayah}`" class="ms-txt">
            <strong>{{ bm.surahName }} — الآية {{ toArDigits(bm.ayah) }}</strong>
            <small>{{ bm.text }}</small>
          </RouterLink>
          <button type="button" class="ms-del" aria-label="إزالة" @click="removeBookmark(bm)">
            <i class="ti ti-trash"></i>
          </button>
        </div>
      </div>
    </section>

    <!-- Notes -->
    <section v-if="(tab === 'all' || tab === 'notes') && saved.notes.length" class="ms-sec">
      <div class="m-sec-head"><h2>فوائدي وملاحظاتي</h2></div>
      <div class="m-group-card">
        <div v-for="n in saved.notes" :key="n.key" class="ms-row">
          <span class="ms-ico-btn"><i class="ti ti-notebook"></i></span>
          <RouterLink :to="n.url || '/'" class="ms-txt">
            <strong>{{ n.title }}</strong>
            <small>{{ n.text }}</small>
          </RouterLink>
          <button type="button" class="ms-del" aria-label="إزالة" @click="removeNoteItem(n)">
            <i class="ti ti-trash"></i>
          </button>
        </div>
      </div>
    </section>

    <!-- Backup & Restore Card -->
    <section class="ms-backup">
      <div class="msb-txt">
        <strong>النسخ الاحتياطي لمكتبتك</strong>
        <small>احفظ بياناتك في ملف أو استعدها على جهاز آخر.</small>
      </div>
      <div class="msb-acts">
        <button type="button" class="msb-btn" @click="downloadBackup">
          <i class="ti ti-download"></i> تصدير
        </button>
        <button type="button" class="msb-btn" @click="fileInput?.click()">
          <i class="ti ti-upload"></i> استيراد
        </button>
        <input ref="fileInput" type="file" accept="application/json" style="display: none" @change="onImportFile" />
      </div>
    </section>

    <!-- Undo Toast -->
    <Transition name="m-sheet-up">
      <div v-if="undoState" class="ms-undo" role="status">
        <span>{{ undoState.label }}</span>
        <button type="button" @click="runUndo">تراجع</button>
      </div>
    </Transition>
  </div>
</template>

<style scoped>
.ms-alert { padding: 12px 14px; border-radius: 14px; font-size: 13.5px; font-weight: 500; }
.ms-alert.ok { background: var(--primary-soft); color: var(--primary); }
.ms-alert.err { background: var(--danger-bg); color: var(--danger-text); }

.ms-empty {
  padding: 40px 20px;
  text-align: center;
  background: var(--m-card);
  border: 1px solid var(--m-border);
  border-radius: var(--m-radius-lg);
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 8px;
  color: var(--text-2);
}
.ms-empty .ti { font-size: 38px; color: var(--primary); opacity: 0.8; }
.ms-empty h3 { font-size: 16.5px; color: var(--text); margin: 0; }
.ms-empty p { font-size: 13.5px; max-width: 280px; }

.ms-sec { display: flex; flex-direction: column; gap: 10px; }
.ms-row {
  display: flex;
  align-items: center;
  gap: 12px;
  padding: 12px 14px;
  border-bottom: 1px solid var(--m-border);
}
.ms-row:last-child { border-bottom: 0; }
.ms-ico-btn {
  width: 38px;
  height: 38px;
  border-radius: 12px;
  flex-shrink: 0;
  background: var(--primary-soft);
  color: var(--primary);
  display: grid;
  place-items: center;
  font-size: 18px;
}
.ms-ico-btn.play { background: var(--primary); color: var(--on-primary); }
.ms-txt { flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px; }
.ms-txt strong { font-size: 14px; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ms-txt small { font-size: 12px; color: var(--text-3); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.ms-del {
  width: 34px;
  height: 34px;
  border-radius: 50%;
  color: var(--text-3);
  display: grid;
  place-items: center;
  font-size: 17px;
}

.ms-backup {
  display: flex;
  flex-direction: column;
  gap: 12px;
  padding: 16px;
  border-radius: var(--m-radius-lg);
  background: var(--m-card);
  border: 1px solid var(--m-border);
}
.msb-txt { display: flex; flex-direction: column; gap: 2px; }
.msb-txt strong { font-size: 14.5px; }
.msb-txt small { font-size: 12.5px; color: var(--text-3); }
.msb-acts { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
.msb-btn {
  height: 40px;
  border-radius: 12px;
  background: var(--m-surface);
  color: var(--text);
  font-size: 13.5px;
  font-weight: 600;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 6px;
}

.ms-undo {
  position: fixed;
  inset-inline: 16px;
  bottom: calc(var(--m-nav-h) + var(--m-nav-gap) + env(safe-area-inset-bottom) + 14px);
  z-index: 60;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 12px 16px;
  border-radius: 14px;
  background: var(--text);
  color: var(--bg);
  font-size: 13.5px;
  box-shadow: var(--m-shadow-float);
}
.ms-undo button {
  padding: 4px 12px;
  border-radius: 999px;
  background: var(--primary);
  color: var(--on-primary);
  font-weight: 700;
}
</style>
