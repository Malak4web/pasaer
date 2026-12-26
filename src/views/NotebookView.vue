<script setup>
import { ref, computed } from 'vue'
import { useRouter } from 'vue-router'
import { useReaderStore } from '@/stores/reader'
import { useStudyNotesStore } from '@/stores/studyNotes'
import { toArDigits } from '@/utils/format'

const router = useRouter()
const reader = useReaderStore()
const store = useStudyNotesStore()

// Inline Auth form state (when guest visits /notebook directly)
const authTab = ref('register')
const name = ref('')
const phone = ref('')
const password = ref('')
const showPass = ref(false)
const busy = ref(false)
const error = ref('')

// Notebook workspace state
const searchQ = ref('')
const copied = ref(false)

const filteredNotes = computed(() => {
  const q = searchQ.value.trim().toLowerCase()
  if (!q) return store.notes
  return store.notes.filter((n) => {
    const inTitle = (n.title || '').toLowerCase().includes(q)
    const inBody = (n.body || '').toLowerCase().includes(q)
    const inCites = (n.citations || []).some(
      (c) => (c.bookTitle || '').toLowerCase().includes(q) || (c.quote || '').toLowerCase().includes(q)
    )
    return inTitle || inBody || inCites
  })
})

const active = computed(() => store.activeNote)

function formatLoc(c) {
  const parts = []
  if (c.vol) parts.push(`ج ${toArDigits(c.vol)}`)
  parts.push(`ص ${toArDigits(c.bookPage || c.page)}`)
  return parts.join('، ')
}

async function submitAuth() {
  if (busy.value) return
  error.value = ''
  busy.value = true
  try {
    if (authTab.value === 'register') {
      await reader.register(
        { name: name.value.trim(), phone: phone.value.trim(), password: password.value },
        (cloudNotes) => store.mergeLocalToCloud(cloudNotes)
      )
    } else {
      await reader.login(
        { phone: phone.value.trim(), password: password.value },
        (cloudNotes) => store.mergeLocalToCloud(cloudNotes)
      )
    }
    name.value = ''
    phone.value = ''
    password.value = ''
  } catch (e) {
    error.value = e?.message || 'تعذّر إتمام العملية. تأكد من البيانات وحاول مجددًا.'
  } finally {
    busy.value = false
  }
}

function logout() {
  reader.logout(() => store.clearOnLogout())
}

function jumpToCitation(c) {
  store.open()
  router.push(`/books/${c.bookId}?pg=${c.page || 1}`)
}

async function copyNote() {
  if (!active.value) return
  const lines = [active.value.title, '']
  if (active.value.body?.trim()) lines.push(active.value.body.trim(), '')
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
  <div class="page nb-page">
    <!-- STATE 1: Not logged in -> Super simple inline Register / Login -->
    <section v-if="!reader.isLoggedIn" class="nb-gate">
      <div class="nbg-hero">
        <span class="nbg-ico"><i class="ti ti-notebook"></i></span>
        <h1>دفتر طالب العلم</h1>
        <p>
          مساحتك الخاصة لتدوين الفوائد العلمية أثناء قراءة الكتب، وربط كل فائدة بموضعها الدقيق (الكتاب والجزء والصفحة)، مع حفظ سحابي ومزامنة تلقائية بين موبايلك والكمبيوتر.
        </p>
        <div class="nbg-feats">
          <span><i class="ti ti-pin"></i> ربط مباشر بالصفحات</span>
          <span><i class="ti ti-quote"></i> اقتباس موثّق بضغطة</span>
          <span><i class="ti ti-cloud-check"></i> محفوظ على حسابك دائمًا</span>
        </div>
      </div>

      <div class="nbg-card">
        <div class="nbg-seg" role="tablist">
          <button type="button" :class="{ on: authTab === 'register' }" @click="authTab = 'register'; error = ''">
            حساب جديد
          </button>
          <button type="button" :class="{ on: authTab === 'login' }" @click="authTab = 'login'; error = ''">
            تسجيل الدخول
          </button>
        </div>

        <div v-if="error" class="nbg-err" role="alert">
          <i class="ti ti-alert-circle"></i>
          <span>{{ error }}</span>
        </div>

        <form class="nbg-form" @submit.prevent="submitAuth">
          <label v-if="authTab === 'register'" class="nbg-field">
            <span>الاسم</span>
            <div class="nbg-inp">
              <i class="ti ti-user"></i>
              <input v-model="name" type="text" required minlength="2" maxlength="120" placeholder="اكتب اسمك" autocomplete="name" />
            </div>
          </label>

          <label class="nbg-field">
            <span>رقم الموبايل</span>
            <div class="nbg-inp">
              <i class="ti ti-phone"></i>
              <input v-model="phone" type="tel" dir="ltr" required minlength="8" maxlength="20" placeholder="01012345678" autocomplete="tel" />
            </div>
          </label>

          <label class="nbg-field">
            <span>كلمة المرور</span>
            <div class="nbg-inp">
              <i class="ti ti-lock"></i>
              <input
                v-model="password"
                :type="showPass ? 'text' : 'password'"
                required
                minlength="6"
                maxlength="100"
                placeholder="٦ أحرف أو أرقام على الأقل"
              />
              <button type="button" class="nbg-eye" @click="showPass = !showPass">
                <i class="ti" :class="showPass ? 'ti-eye-off' : 'ti-eye'"></i>
              </button>
            </div>
          </label>

          <button type="submit" class="nbg-submit" :disabled="busy">
            <i class="ti" :class="authTab === 'register' ? 'ti-user-plus' : 'ti-login'"></i>
            <span>{{ busy ? 'جاري التنفيذ...' : (authTab === 'register' ? 'إنشاء حساب وبدء التدوين' : 'دخول إلى دفتري') }}</span>
          </button>
        </form>
      </div>
    </section>

    <!-- STATE 2: Logged in -> Full Study Notebook Workspace -->
    <template v-else>
      <header class="nb-head">
        <div class="nb-user">
          <span class="nb-avatar">{{ (reader.user.name || 'ق').slice(0, 1) }}</span>
          <div>
            <h1>دفتر {{ reader.user.name }}</h1>
            <p dir="ltr" style="text-align:right">{{ reader.user.phone }} · {{ toArDigits(store.notes.length) }} ملاحظة محفوظة سحابيًا</p>
          </div>
        </div>

        <div class="nb-head-acts">
          <button type="button" class="btn btn-primary" @click="store.createNote('ملاحظة علمية جديدة')">
            <i class="ti ti-plus"></i> ملاحظة جديدة
          </button>
          <RouterLink to="/books" class="btn btn-soft">
            <i class="ti ti-books"></i> تصفح الكتب
          </RouterLink>
          <button type="button" class="nb-logout" @click="logout">
            <i class="ti ti-logout"></i> خروج
          </button>
        </div>
      </header>

      <div class="nb-grid">
        <!-- Sidebar List of Notes -->
        <aside class="nb-list-col">
          <div class="nb-search">
            <i class="ti ti-search"></i>
            <input v-model="searchQ" type="search" placeholder="ابحث في دفاترك أو الكتب..." />
          </div>

          <div v-if="!filteredNotes.length" class="nb-empty">
            <i class="ti ti-notebook"></i>
            <p>لا توجد ملاحظات بعد. ابدأ بإنشاء ملاحظة أو افتح أي كتاب واربط منه فوائدك.</p>
          </div>

          <div v-else class="nb-list">
            <button
              v-for="n in filteredNotes"
              :key="n.id"
              type="button"
              class="nb-item"
              :class="{ active: n.id === store.activeNoteId }"
              @click="store.selectNote(n.id)"
            >
              <div class="nbi-top">
                <strong>{{ n.title || 'بدون عنوان' }}</strong>
                <span v-if="n.citations?.length" class="nbi-cnt">
                  <i class="ti ti-pin"></i> {{ toArDigits(n.citations.length) }}
                </span>
              </div>
              <p v-if="n.body">{{ n.body }}</p>
            </button>
          </div>
        </aside>

        <!-- Main Note Editor -->
        <section class="nb-editor-col">
          <div v-if="!active" class="nb-empty lg">
            <i class="ti ti-notebook"></i>
            <h3>اختر ملاحظة أو أنشئ ملاحظة جديدة</h3>
            <button type="button" class="btn btn-primary" @click="store.createNote('فوائد القراءة')">
              <i class="ti ti-plus"></i> إنشاء أول ملاحظة
            </button>
          </div>

          <div v-else class="nb-editor-card">
            <input
              :value="active.title"
              type="text"
              class="nb-title-inp"
              placeholder="عنوان الملاحظة أو المسألة..."
              @input="store.updateActive({ title: $event.target.value })"
            />

            <div v-if="active.citations?.length" class="nb-cites">
              <span class="nbc-lbl">المواضع المرتبطة في الكتب (اضغط للفتح مباشرة):</span>
              <div class="nbc-list">
                <div v-for="c in active.citations" :key="c.id" class="nbc-item">
                  <button type="button" class="nbc-go" @click="jumpToCitation(c)">
                    <i class="ti ti-book-2"></i>
                    <strong>{{ c.bookTitle }}</strong>
                    <span class="nbc-loc">{{ formatLoc(c) }}</span>
                    <i class="ti ti-arrow-up-left"></i>
                  </button>
                  <p v-if="c.quote" class="nbc-quote">«{{ c.quote }}»</p>
                  <button type="button" class="nbc-del" aria-label="إزالة" @click="store.removeCitation(active.id, c.id)">
                    <i class="ti ti-x"></i>
                  </button>
                </div>
              </div>
            </div>

            <textarea
              :value="active.body"
              class="nb-textarea"
              placeholder="اكتب فوائدك العلمية وتعليقاتك هنا... يتم الحفظ والمزامنة تلقائيًا."
              @input="store.updateActive({ body: $event.target.value })"
            ></textarea>

            <footer class="nb-editor-foot">
              <span class="nb-sync">
                <i class="ti" :class="store.syncing ? 'ti-loader-2' : 'ti-cloud-check'"></i>
                {{ store.syncing ? 'جاري المزامنة...' : 'محفوظ ومتزامن على حسابك' }}
              </span>
              <div class="nb-ef-acts">
                <button type="button" class="btn btn-soft" @click="copyNote">
                  <i class="ti" :class="copied ? 'ti-check' : 'ti-copy'"></i>
                  {{ copied ? 'تم النسخ' : 'نسخ بالتوثيق' }}
                </button>
                <button type="button" class="nb-del-btn" @click="store.deleteNote(active.id)">
                  <i class="ti ti-trash"></i> حذف
                </button>
              </div>
            </footer>
          </div>
        </section>
      </div>
    </template>
  </div>
</template>

<style scoped>
.nb-page { gap: 22px; }

/* Guest Gate */
.nb-gate {
  display: grid;
  grid-template-columns: minmax(0, 1.1fr) minmax(0, 420px);
  gap: 24px;
  align-items: center;
  margin-top: 8px;
}
.nbg-hero {
  padding: 28px;
  border-radius: 24px;
  background: linear-gradient(140deg, #1b5241 0%, #26604f 60%, #163d31 100%);
  color: #f4faf7;
  display: flex;
  flex-direction: column;
  gap: 14px;
  box-shadow: 0 14px 36px rgba(24, 66, 53, 0.24);
}
.nbg-ico {
  width: 54px; height: 54px; border-radius: 16px;
  background: rgba(255, 255, 255, 0.16); color: #fff;
  display: grid; place-items: center; font-size: 28px;
}
.nbg-hero h1 { font-size: 26px; margin: 0; color: #fff; }
.nbg-hero p { font-size: 15px; line-height: 1.85; color: rgba(244, 250, 247, 0.9); margin: 0; }
.nbg-feats { display: flex; flex-wrap: wrap; gap: 8px; margin-top: 4px; }
.nbg-feats span {
  display: inline-flex; align-items: center; gap: 6px;
  padding: 6px 12px; border-radius: 999px;
  background: rgba(255, 255, 255, 0.14); font-size: 13px; font-weight: 600;
}

.nbg-card {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 24px;
  padding: 22px;
  box-shadow: var(--shadow-md);
  display: flex;
  flex-direction: column;
  gap: 14px;
}
.nbg-seg {
  display: grid; grid-template-columns: 1fr 1fr; gap: 4px;
  padding: 4px; border-radius: 14px; background: var(--surface);
}
.nbg-seg button { height: 38px; border-radius: 10px; font-size: 14px; font-weight: 700; color: var(--text-2); }
.nbg-seg button.on { background: var(--card); color: var(--primary); box-shadow: var(--shadow-sm); }
.nbg-err {
  display: flex; align-items: center; gap: 8px;
  padding: 10px 12px; border-radius: 12px;
  background: var(--danger-bg); color: var(--danger-text); font-size: 13px;
}
.nbg-form { display: flex; flex-direction: column; gap: 12px; }
.nbg-field { display: flex; flex-direction: column; gap: 5px; }
.nbg-field span { font-size: 13px; font-weight: 600; color: var(--text-2); }
.nbg-inp {
  display: flex; align-items: center; gap: 8px;
  height: 44px; padding: 0 12px; border-radius: 13px;
  background: var(--surface); border: 1px solid var(--border);
}
.nbg-inp:focus-within { border-color: var(--primary); background: var(--card); }
.nbg-inp .ti { color: var(--text-3); font-size: 18px; }
.nbg-inp input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 14.5px; }
.nbg-eye { color: var(--text-3); padding: 4px; display: grid; place-items: center; }
.nbg-submit {
  height: 46px; border-radius: 14px;
  background: var(--primary); color: var(--on-primary);
  font-size: 15px; font-weight: 700;
  display: inline-flex; align-items: center; justify-content: center; gap: 8px;
}

/* Logged-in Workspace */
.nb-head {
  display: flex; align-items: center; justify-content: space-between;
  flex-wrap: wrap; gap: 14px;
  padding: 16px 20px; border-radius: 20px;
  background: var(--card); border: 1px solid var(--border); box-shadow: var(--shadow-sm);
}
.nb-user { display: flex; align-items: center; gap: 12px; }
.nb-avatar {
  width: 46px; height: 46px; border-radius: 14px;
  background: var(--primary); color: var(--on-primary);
  display: grid; place-items: center; font-size: 20px; font-weight: 700;
}
.nb-user h1 { font-size: 20px; margin: 0 0 2px; }
.nb-user p { font-size: 13px; color: var(--text-3); margin: 0; }
.nb-head-acts { display: flex; align-items: center; gap: 8px; flex-wrap: wrap; }
.nb-logout {
  display: inline-flex; align-items: center; gap: 5px;
  height: 38px; padding: 0 14px; border-radius: 999px;
  background: var(--surface); color: var(--text-2); font-size: 13.5px; font-weight: 600;
}
.nb-logout:hover { background: var(--danger-bg); color: var(--danger-text); }

.nb-grid {
  display: grid;
  grid-template-columns: 310px minmax(0, 1fr);
  gap: 18px;
  align-items: start;
}

.nb-list-col {
  display: flex; flex-direction: column; gap: 10px;
  background: var(--card); border: 1px solid var(--border);
  border-radius: 20px; padding: 14px; box-shadow: var(--shadow-sm);
}
.nb-search {
  display: flex; align-items: center; gap: 8px;
  height: 40px; padding: 0 12px; border-radius: 12px;
  background: var(--surface); border: 1px solid var(--border);
}
.nb-search input { flex: 1; min-width: 0; border: 0; background: none; outline: none; font-size: 13.5px; }

.nb-list { display: flex; flex-direction: column; gap: 6px; max-height: 62vh; overflow-y: auto; }
.nb-item {
  text-align: right; padding: 11px 12px; border-radius: 13px;
  background: var(--surface); border: 1px solid transparent;
  display: flex; flex-direction: column; gap: 4px;
}
.nb-item.active { background: var(--primary-soft); border-color: var(--primary); }
.nbi-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.nbi-top strong { font-size: 14px; color: var(--text); }
.nbi-cnt { font-size: 11px; font-weight: 700; color: var(--primary); display: inline-flex; align-items: center; gap: 2px; }
.nb-item p { font-size: 12.5px; color: var(--text-2); margin: 0; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; }

.nb-editor-card {
  background: var(--card); border: 1px solid var(--border);
  border-radius: 20px; padding: 20px; box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 14px;
}
.nb-title-inp {
  border: 0; border-bottom: 1px solid var(--border);
  background: none; padding: 4px 2px 10px;
  font-size: 20px; font-weight: 700; color: var(--text); outline: none;
}
.nb-title-inp:focus { border-bottom-color: var(--primary); }

.nb-cites { display: flex; flex-direction: column; gap: 8px; }
.nbc-lbl { font-size: 12px; font-weight: 700; color: var(--text-3); }
.nbc-list { display: flex; flex-direction: column; gap: 8px; }
.nbc-item {
  position: relative; padding: 10px 12px; border-radius: 14px;
  background: var(--surface); border: 1px solid var(--border);
  display: flex; flex-direction: column; gap: 5px;
}
.nbc-go {
  display: inline-flex; align-items: center; gap: 8px; flex-wrap: wrap;
  color: var(--primary); font-size: 13.5px; text-align: right; padding-inline-end: 26px;
}
.nbc-go strong { color: var(--text); }
.nbc-go:hover strong { color: var(--primary); text-decoration: underline; }
.nbc-loc { font-size: 12px; font-weight: 700; padding: 1px 8px; border-radius: 999px; background: var(--primary-soft); }
.nbc-quote { margin: 0; font-size: 13px; color: var(--text-2); border-inline-start: 2px solid var(--primary); padding-inline-start: 10px; }
.nbc-del {
  position: absolute; top: 8px; inset-inline-end: 8px;
  width: 26px; height: 26px; border-radius: 50%;
  color: var(--text-3); display: grid; place-items: center;
}
.nbc-del:hover { background: var(--danger-bg); color: var(--danger-text); }

.nb-textarea {
  min-height: 260px; resize: vertical;
  border: 1px solid var(--border); border-radius: 14px;
  background: var(--surface); padding: 14px;
  font-family: inherit; font-size: 15px; line-height: 1.9; color: var(--text); outline: none;
}
.nb-textarea:focus { border-color: var(--primary); background: var(--card); }

.nb-editor-foot {
  display: flex; align-items: center; justify-content: space-between;
  flex-wrap: wrap; gap: 10px; padding-top: 8px; border-top: 1px solid var(--border);
}
.nb-sync { display: inline-flex; align-items: center; gap: 5px; font-size: 12.5px; color: var(--text-3); }
.nb-ef-acts { display: flex; align-items: center; gap: 8px; }
.nb-del-btn {
  display: inline-flex; align-items: center; gap: 5px;
  height: 38px; padding: 0 14px; border-radius: 999px;
  background: var(--surface); color: var(--text-2); font-size: 13.5px; font-weight: 600;
}
.nb-del-btn:hover { background: var(--danger-bg); color: var(--danger-text); }

.nb-empty {
  text-align: center; padding: 30px 16px; color: var(--text-3);
  display: flex; flex-direction: column; align-items: center; gap: 8px;
}
.nb-empty.lg {
  background: var(--card); border: 1px solid var(--border); border-radius: 20px; padding: 48px 20px;
}
.nb-empty .ti { font-size: 36px; color: var(--primary); opacity: 0.7; }

@media (max-width: 900px) {
  .nb-gate, .nb-grid { grid-template-columns: 1fr; }
}
</style>
