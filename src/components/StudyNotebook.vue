<script setup>
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import { useStudyNotesStore } from '@/stores/studyNotes'
import { toArDigits } from '@/utils/format'

const router = useRouter()
const store = useStudyNotesStore()

const mode = ref('editor') // 'editor' | 'list'
const listFilter = ref('all') // 'all' | 'book'
const searchQ = ref('')
const expandedMobile = ref(false)
const copied = ref(false)
const linkedFlash = ref(false)

const ctx = computed(() => store.currentContext)
const active = computed(() => store.activeNote)

const filteredNotes = computed(() => {
  const q = searchQ.value.trim().toLowerCase()
  return store.notes.filter((n) => {
    if (listFilter.value === 'book' && ctx.value?.bookId) {
      const hasBook = (n.citations || []).some((c) => Number(c.bookId) === Number(ctx.value.bookId))
      if (!hasBook) return false
    }
    if (!q) return true
    const inTitle = (n.title || '').toLowerCase().includes(q)
    const inBody = (n.body || '').toLowerCase().includes(q)
    const inCites = (n.citations || []).some(
      (c) => (c.bookTitle || '').toLowerCase().includes(q) || (c.quote || '').toLowerCase().includes(q)
    )
    return inTitle || inBody || inCites
  })
})

function formatLoc(c) {
  const parts = []
  if (c.vol) parts.push(`ج ${toArDigits(c.vol)}`)
  parts.push(`ص ${toArDigits(c.bookPage || c.page)}`)
  return parts.join('، ')
}

function linkCurrentLocation(withSelection = false) {
  if (!ctx.value) return
  const selectedText = withSelection ? (window.getSelection?.()?.toString() || '').trim() : ''
  store.addCitationToActive(
    {
      bookId: ctx.value.bookId,
      bookTitle: ctx.value.bookTitle,
      author: ctx.value.author,
      page: ctx.value.page,
      vol: ctx.value.vol,
      bookPage: ctx.value.bookPage,
      quote: selectedText,
    },
    { appendQuote: Boolean(selectedText) }
  )
  mode.value = 'editor'
  linkedFlash.value = true
  setTimeout(() => (linkedFlash.value = false), 1500)
}

function jumpToCitation(c) {
  router.push(`/books/${c.bookId}?pg=${c.page || 1}`)
}

function createNewNote() {
  const defaultTitle = ctx.value ? `فوائد: ${ctx.value.bookTitle}` : 'ملاحظة علمية جديدة'
  store.createNote(defaultTitle)
  mode.value = 'editor'
}

function openNoteFromList(id) {
  store.selectNote(id)
  mode.value = 'editor'
}

async function copyNoteWithCitations() {
  if (!active.value) return
  const lines = [active.value.title, '']
  if (active.value.body?.trim()) {
    lines.push(active.value.body.trim(), '')
  }
  if (active.value.citations?.length) {
    lines.push('المواضع والمصادر المرتبطة:')
    for (const c of active.value.citations) {
      lines.push(`- ${c.bookTitle}${c.author ? ` (${c.author})` : ''} — ${formatLoc(c)}`)
      if (c.quote) lines.push(`  «${c.quote}»`)
    }
  }
  try {
    await navigator.clipboard.writeText(lines.join('\n'))
    copied.value = true
    setTimeout(() => (copied.value = false), 1800)
  } catch {}
}
</script>

<template>
  <Transition name="sn-slide">
    <aside
      v-if="store.isOpen"
      class="study-notebook"
      :class="{ 'm-full': expandedMobile }"
      aria-label="دفتر طالب العلم"
    >
      <!-- Header -->
      <header class="sn-head">
        <div class="sn-title-group">
          <span class="sn-ico"><i class="ti ti-notebook"></i></span>
          <div>
            <strong>دفتر طالب العلم</strong>
            <small>مفتوح أثناء تصفح كل الكتب</small>
          </div>
        </div>

        <div class="sn-head-acts">
          <button
            type="button"
            class="sn-btn"
            :class="{ on: mode === 'list' }"
            :title="mode === 'list' ? 'العودة للتحرير' : 'كل ملاحظاتي'"
            @click="mode = mode === 'list' ? 'editor' : 'list'"
          >
            <i class="ti" :class="mode === 'list' ? 'ti-edit' : 'ti-folders'"></i>
            <span>{{ mode === 'list' ? 'تحرير' : `دفاتري (${toArDigits(store.notes.length)})` }}</span>
          </button>

          <button type="button" class="sn-icon-btn" title="ملاحظة جديدة" aria-label="ملاحظة جديدة" @click="createNewNote">
            <i class="ti ti-plus"></i>
          </button>

          <button
            type="button"
            class="sn-icon-btn mobile-only"
            :aria-label="expandedMobile ? 'تصغير' : 'توسيع'"
            @click="expandedMobile = !expandedMobile"
          >
            <i class="ti" :class="expandedMobile ? 'ti-arrows-minimize' : 'ti-arrows-maximize'"></i>
          </button>

          <button type="button" class="sn-icon-btn" title="إغلاق الدفتر" aria-label="إغلاق الدفتر" @click="store.close()">
            <i class="ti ti-x"></i>
          </button>
        </div>
      </header>

      <!-- Live Current Book Context Bar -->
      <div v-if="ctx" class="sn-ctx">
        <div class="sn-ctx-info">
          <i class="ti ti-book-2" aria-hidden="true"></i>
          <div class="sn-ctx-txt">
            <strong>{{ ctx.bookTitle }}</strong>
            <span>{{ formatLoc(ctx) }}</span>
          </div>
        </div>
        <div class="sn-ctx-acts">
          <button type="button" class="sn-link-btn primary" @click="linkCurrentLocation(false)">
            <i class="ti" :class="linkedFlash ? 'ti-check' : 'ti-pin'"></i>
            <span>{{ linkedFlash ? 'تم الربط!' : 'ربط بهذه الصفحة' }}</span>
          </button>
          <button type="button" class="sn-link-btn" title="حدّد نصًا في الكتاب ثم اضغط لإدراجه موثّقًا" @click="linkCurrentLocation(true)">
            <i class="ti ti-quote"></i>
            <span>اقتباس المحدد</span>
          </button>
        </div>
      </div>

      <!-- MODE 1: All Notes List -->
      <div v-if="mode === 'list'" class="sn-body sn-list-pane">
        <div class="sn-search">
          <i class="ti ti-search"></i>
          <input v-model="searchQ" type="search" placeholder="ابحث في ملاحظاتك أو الكتب..." />
        </div>

        <div v-if="ctx" class="sn-filter-seg">
          <button type="button" :class="{ on: listFilter === 'all' }" @click="listFilter = 'all'">كل الدفاتر</button>
          <button type="button" :class="{ on: listFilter === 'book' }" @click="listFilter = 'book'">هذا الكتاب فقط</button>
        </div>

        <div v-if="!filteredNotes.length" class="sn-empty">
          <i class="ti ti-notebook"></i>
          <p>لا توجد ملاحظات مطابقة بعد.</p>
          <button type="button" class="sn-link-btn primary" @click="createNewNote">+ ابدأ ملاحظة جديدة</button>
        </div>

        <div v-else class="sn-notes-list">
          <div
            v-for="n in filteredNotes"
            :key="n.id"
            class="sn-note-card"
            :class="{ active: n.id === store.activeNoteId }"
            @click="openNoteFromList(n.id)"
          >
            <div class="snc-top">
              <strong>{{ n.title || 'بدون عنوان' }}</strong>
              <span v-if="n.citations?.length" class="snc-cnt">
                <i class="ti ti-pin"></i> {{ toArDigits(n.citations.length) }}
              </span>
            </div>
            <p v-if="n.body">{{ n.body }}</p>
            <div v-if="n.citations?.length" class="snc-tags">
              <span v-for="c in n.citations.slice(0, 2)" :key="c.id" class="snc-tag">
                {{ c.bookTitle }} · {{ formatLoc(c) }}
              </span>
            </div>
          </div>
        </div>
      </div>

      <!-- MODE 2: Active Note Editor -->
      <div v-else-if="active" class="sn-body sn-editor-pane">
        <input
          :value="active.title"
          type="text"
          class="sn-title-input"
          placeholder="عنوان الملاحظة أو المسألة العلمية..."
          @input="store.updateActive({ title: $event.target.value })"
        />

        <!-- Linked Book Citations (Clickable jumps!) -->
        <div v-if="active.citations?.length" class="sn-cites">
          <span class="sn-cites-lbl">المواضع المرتبطة (اضغط للانتقال الفوري):</span>
          <div class="sn-cite-list">
            <div v-for="c in active.citations" :key="c.id" class="sn-cite-item">
              <button type="button" class="sn-cite-go" @click="jumpToCitation(c)">
                <i class="ti ti-bookmark-filled"></i>
                <span class="sn-cite-txt">
                  <strong>{{ c.bookTitle }}</strong>
                  <small>{{ formatLoc(c) }}</small>
                </span>
                <i class="ti ti-arrow-up-left sn-cite-arr"></i>
              </button>
              <p v-if="c.quote" class="sn-cite-quote">«{{ c.quote }}»</p>
              <button
                type="button"
                class="sn-cite-del"
                title="إزالة الربط"
                aria-label="إزالة الربط"
                @click="store.removeCitation(active.id, c.id)"
              >
                <i class="ti ti-x"></i>
              </button>
            </div>
          </div>
        </div>

        <textarea
          :value="active.body"
          class="sn-textarea"
          placeholder="دوّن فوائدك، تعليقاتك، أو مقارنتك بين الكتب هنا... يُحفظ كل حرف تلقائيًا."
          @input="store.updateActive({ body: $event.target.value })"
        ></textarea>

        <footer class="sn-foot">
          <span class="sn-saved-hint"><i class="ti ti-cloud-check"></i> حفظ تلقائي</span>
          <div class="sn-foot-acts">
            <button type="button" class="sn-foot-btn" @click="copyNoteWithCitations">
              <i class="ti" :class="copied ? 'ti-check' : 'ti-copy'"></i>
              <span>{{ copied ? 'تم النسخ' : 'نسخ بالتوثيق' }}</span>
            </button>
            <button
              type="button"
              class="sn-foot-btn danger"
              title="حذف هذه الملاحظة"
              @click="store.deleteNote(active.id)"
            >
              <i class="ti ti-trash"></i>
            </button>
          </div>
        </footer>
      </div>
    </aside>
  </Transition>
</template>

<style scoped>
.study-notebook {
  position: fixed;
  top: 66px;
  inset-inline-end: 16px;
  bottom: 18px;
  width: 390px;
  max-width: calc(100vw - 32px);
  z-index: 75;
  display: flex;
  flex-direction: column;
  background: var(--card);
  border: 1px solid var(--border-strong);
  border-radius: 22px;
  box-shadow: var(--shadow-float, 0 18px 46px rgba(0, 0, 0, 0.22));
  overflow: hidden;
}

.sn-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  padding: 12px 14px;
  background: var(--surface);
  border-bottom: 1px solid var(--border);
}
.sn-title-group {
  display: flex;
  align-items: center;
  gap: 9px;
  min-width: 0;
}
.sn-ico {
  width: 34px;
  height: 34px;
  border-radius: 11px;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 18px;
  flex-shrink: 0;
}
.sn-title-group strong { display: block; font-size: 14px; line-height: 1.25; color: var(--text); }
.sn-title-group small { display: block; font-size: 11px; color: var(--text-3); }

.sn-head-acts { display: flex; align-items: center; gap: 5px; flex-shrink: 0; }
.sn-btn {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  height: 32px;
  padding: 0 10px;
  border-radius: 999px;
  background: var(--card);
  border: 1px solid var(--border);
  font-size: 12px;
  font-weight: 600;
  color: var(--text-2);
}
.sn-btn.on { background: var(--primary-soft); border-color: var(--primary); color: var(--primary); }
.sn-icon-btn {
  width: 32px;
  height: 32px;
  border-radius: 50%;
  background: var(--card);
  border: 1px solid var(--border);
  color: var(--text-2);
  display: grid;
  place-items: center;
  font-size: 16px;
}
.sn-icon-btn:hover { border-color: var(--primary); color: var(--primary); }
.mobile-only { display: none; }

/* Live Current Book Context Bar */
.sn-ctx {
  padding: 10px 14px;
  background: linear-gradient(135deg, var(--primary-soft), var(--card));
  border-bottom: 1px solid var(--border);
  display: flex;
  flex-direction: column;
  gap: 8px;
}
.sn-ctx-info { display: flex; align-items: center; gap: 8px; min-width: 0; }
.sn-ctx-info .ti { font-size: 18px; color: var(--primary); flex-shrink: 0; }
.sn-ctx-txt { flex: 1; min-width: 0; display: flex; align-items: baseline; gap: 6px; }
.sn-ctx-txt strong { font-size: 13px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.sn-ctx-txt span { font-size: 11.5px; font-weight: 700; color: var(--primary); flex-shrink: 0; }
.sn-ctx-acts { display: flex; gap: 6px; }
.sn-link-btn {
  flex: 1;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 5px;
  height: 33px;
  padding: 0 10px;
  border-radius: 10px;
  background: var(--card);
  border: 1px solid var(--border);
  font-size: 12px;
  font-weight: 600;
  color: var(--text-2);
}
.sn-link-btn:hover { border-color: var(--primary); color: var(--primary); }
.sn-link-btn.primary { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }

.sn-body {
  flex: 1;
  min-height: 0;
  display: flex;
  flex-direction: column;
  padding: 12px 14px;
  gap: 10px;
  overflow-y: auto;
}

.sn-title-input {
  border: 0;
  border-bottom: 1px solid var(--border);
  background: none;
  padding: 4px 2px 8px;
  font-size: 16px;
  font-weight: 700;
  color: var(--text);
  outline: none;
}
.sn-title-input:focus { border-bottom-color: var(--primary); }

/* Citations */
.sn-cites { display: flex; flex-direction: column; gap: 6px; }
.sn-cites-lbl { font-size: 11px; font-weight: 700; color: var(--text-3); }
.sn-cite-list { display: flex; flex-direction: column; gap: 6px; max-height: 155px; overflow-y: auto; }
.sn-cite-item {
  position: relative;
  border-radius: 12px;
  background: var(--surface);
  border: 1px solid var(--border);
  padding: 7px 10px;
  display: flex;
  flex-direction: column;
  gap: 4px;
}
.sn-cite-go {
  display: flex;
  align-items: center;
  gap: 7px;
  text-align: right;
  padding-inline-end: 22px;
  color: var(--primary);
}
.sn-cite-go:hover strong { text-decoration: underline; }
.sn-cite-txt { flex: 1; min-width: 0; display: flex; align-items: baseline; gap: 6px; }
.sn-cite-txt strong { font-size: 12.5px; color: var(--text); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.sn-cite-txt small { font-size: 11px; font-weight: 700; color: var(--primary); flex-shrink: 0; }
.sn-cite-arr { font-size: 14px; opacity: 0.7; }
.sn-cite-quote {
  margin: 0;
  font-size: 12px;
  line-height: 1.65;
  color: var(--text-2);
  border-inline-start: 2px solid var(--primary);
  padding-inline-start: 8px;
  display: -webkit-box;
  -webkit-line-clamp: 2;
  -webkit-box-orient: vertical;
  overflow: hidden;
}
.sn-cite-del {
  position: absolute;
  top: 6px;
  inset-inline-end: 6px;
  width: 22px;
  height: 22px;
  border-radius: 50%;
  color: var(--text-3);
  display: grid;
  place-items: center;
  font-size: 13px;
}
.sn-cite-del:hover { background: var(--danger-bg); color: var(--danger-text); }

.sn-textarea {
  flex: 1;
  min-height: 150px;
  resize: none;
  border: 1px solid var(--border);
  border-radius: 14px;
  background: var(--surface);
  padding: 12px;
  font-family: inherit;
  font-size: 14.5px;
  line-height: 1.85;
  color: var(--text);
  outline: none;
}
.sn-textarea:focus { border-color: var(--primary); background: var(--card); }

.sn-foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  padding-top: 6px;
  border-top: 1px solid var(--border);
}
.sn-saved-hint { display: inline-flex; align-items: center; gap: 4px; font-size: 11.5px; color: var(--text-3); }
.sn-foot-acts { display: flex; align-items: center; gap: 6px; }
.sn-foot-btn {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  height: 32px;
  padding: 0 11px;
  border-radius: 999px;
  background: var(--surface);
  border: 1px solid var(--border);
  font-size: 12px;
  font-weight: 600;
  color: var(--text-2);
}
.sn-foot-btn:hover { border-color: var(--primary); color: var(--primary); }
.sn-foot-btn.danger:hover { background: var(--danger-bg); border-color: var(--danger-text); color: var(--danger-text); }

/* List Pane */
.sn-search {
  display: flex; align-items: center; gap: 8px;
  height: 38px; padding: 0 12px; border-radius: 12px;
  background: var(--surface); border: 1px solid var(--border);
}
.sn-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 13.5px; }
.sn-filter-seg {
  display: grid; grid-template-columns: 1fr 1fr; gap: 4px;
  padding: 3px; border-radius: 11px; background: var(--surface);
}
.sn-filter-seg button {
  height: 30px; border-radius: 8px; font-size: 12.5px; font-weight: 600; color: var(--text-2);
}
.sn-filter-seg button.on { background: var(--card); color: var(--primary); box-shadow: var(--shadow-sm); }

.sn-notes-list { display: flex; flex-direction: column; gap: 8px; }
.sn-note-card {
  padding: 12px;
  border-radius: 14px;
  background: var(--surface);
  border: 1px solid var(--border);
  cursor: pointer;
  display: flex;
  flex-direction: column;
  gap: 5px;
}
.sn-note-card.active { border-color: var(--primary); background: var(--primary-soft); }
.snc-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.snc-top strong { font-size: 14px; color: var(--text); }
.snc-cnt { font-size: 11px; font-weight: 700; color: var(--primary); display: inline-flex; align-items: center; gap: 2px; }
.sn-note-card p {
  font-size: 12.5px; color: var(--text-2); margin: 0;
  display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden;
}
.snc-tags { display: flex; flex-wrap: wrap; gap: 4px; }
.snc-tag {
  font-size: 10.5px; font-weight: 600;
  padding: 2px 7px; border-radius: 999px;
  background: var(--card); color: var(--primary);
}
.sn-empty {
  text-align: center; padding: 32px 12px; color: var(--text-3);
  display: flex; flex-direction: column; align-items: center; gap: 8px;
}
.sn-empty .ti { font-size: 32px; color: var(--primary); opacity: 0.7; }

/* Transitions */
.sn-slide-enter-active, .sn-slide-leave-active { transition: transform 0.24s cubic-bezier(0.22, 1, 0.36, 1), opacity 0.2s ease; }
.sn-slide-enter-from, .sn-slide-leave-to { transform: translateX(-24px); opacity: 0; }

/* Mobile Bottom Sheet Mode */
@media (max-width: 900px) {
  .study-notebook {
    top: auto;
    inset-inline: 0;
    bottom: 0;
    width: 100%;
    max-width: 100%;
    height: 58dvh;
    border-radius: 24px 24px 0 0;
    z-index: 95;
  }
  .study-notebook.m-full { height: 92dvh; }
  .mobile-only { display: grid; }
  .sn-slide-enter-from, .sn-slide-leave-to { transform: translateY(100%); opacity: 1; }
}
</style>
