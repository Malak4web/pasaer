<script setup>
import { ref, computed, watch, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { useReaderStore } from '@/stores/reader'
import { useStudyNotesStore } from '@/stores/studyNotes'
import { useSavedStore } from '@/stores/saved'
import { useVideoStore } from '@/stores/videos'
import { useQuranStore } from '@/stores/quran'
import { useThemeStore } from '@/stores/theme'
import { date as formatDate, toArDigits } from '@/utils/format'

const route = useRoute()
const router = useRouter()
const reader = useReaderStore()
const studyNotes = useStudyNotesStore()
const saved = useSavedStore()
const vs = useVideoStore()
const quran = useQuranStore()
const theme = useThemeStore()

const VALID_TABS = ['questions', 'journey', 'profile', 'security']
const activeTab = ref(VALID_TABS.includes(route.query.tab) ? route.query.tab : 'questions')
const qFilter = ref('all') // 'all' | 'answered' | 'pending'
const loadingQ = ref(false)
const toast = ref('')
let toastTimer = null

function notify(msg) {
  toast.value = msg
  clearTimeout(toastTimer)
  toastTimer = setTimeout(() => (toast.value = ''), 3500)
}

function selectTab(id) {
  activeTab.value = id
  router.replace({ query: { ...route.query, tab: id } })
}

/* ==================== الإحصائيات والبيانات المحلية ==================== */
const totalSaved = computed(
  () =>
    saved.posts.length +
    saved.audios.length +
    vs.saved.length +
    saved.books.length +
    (quran.bookmarks?.length || 0) +
    saved.notes.length
)

const quranPage = computed(() => Number(quran.lastRead?.page || 0))
const quranPercent = computed(() => Math.min(100, Math.round((quranPage.value / 604) * 100)))
const dailyGoal = computed(() => Number(reader.user?.daily_quran_goal || 5))
const daysToFinish = computed(() => {
  const rem = Math.max(0, 604 - quranPage.value)
  if (!rem || dailyGoal.value <= 0) return 0
  return Math.ceil(rem / dailyGoal.value)
})

const recentBooks = computed(() => {
  try {
    const raw = JSON.parse(localStorage.getItem('basaer:library:recents') || '[]')
    return Array.isArray(raw) ? raw.slice(0, 4) : []
  } catch {
    return []
  }
})

/* ==================== أسئلتي وردود الشيخ ==================== */
const answeredCount = computed(() => reader.questions.filter((q) => Boolean(q.answer)).length)
const pendingCount = computed(() => reader.questions.filter((q) => !q.answer).length)

const filteredQuestions = computed(() => {
  if (qFilter.value === 'answered') return reader.questions.filter((q) => Boolean(q.answer))
  if (qFilter.value === 'pending') return reader.questions.filter((q) => !q.answer)
  return reader.questions
})

async function fetchQuestions() {
  if (!reader.isLoggedIn) return
  loadingQ.value = true
  try {
    await reader.loadQuestions()
  } catch {} finally {
    loadingQ.value = false
  }
}

async function markRead(q) {
  if (!q.is_unread_reply) return
  try {
    await reader.markQuestionRead(q.id)
  } catch {}
}

async function removeQuestion(q) {
  if (!confirm('هل تريد حذف هذا السؤال قبل الرد عليه؟')) return
  try {
    await reader.deleteQuestion(q.id)
    notify('تم حذف السؤال بنجاح.')
  } catch (e) {
    notify(e?.message || 'تعذّر حذف السؤال.')
  }
}

function copyReply(q) {
  const text = `السؤال:\n${q.body}\n\nرد الشيخ:\n${q.answer}`
  navigator.clipboard?.writeText(text).then(() => notify('تم نسخ السؤال والرد بنجاح.'))
}

function saveReplyToNotebook(q) {
  const title = `رد الشيخ: ${q.body.slice(0, 42)}${q.body.length > 42 ? '…' : ''}`
  const body = `السؤال:\n${q.body}\n\nرد الشيخ:\n${q.answer}`
  studyNotes.createNote(title)
  studyNotes.updateActive({ body })
  markRead(q)
  notify('تم حفظ السؤال والرد في دفتر طالب العلم.')
}

/* ==================== الملف الشخصي ==================== */
const profName = ref('')
const profCity = ref('')
const profBio = ref('')
const profGoal = ref(5)
const profSaving = ref(false)
const profErr = ref('')

function syncProfileForm() {
  if (!reader.user) return
  profName.value = reader.user.name || ''
  profCity.value = reader.user.city || ''
  profBio.value = reader.user.bio || ''
  profGoal.value = Number(reader.user.daily_quran_goal || 5)
}

async function saveProfile() {
  if (profSaving.value) return
  profErr.value = ''
  profSaving.value = true
  try {
    const res = await reader.updateProfile({
      name: profName.value.trim(),
      city: profCity.value.trim(),
      bio: profBio.value.trim(),
      daily_quran_goal: Number(profGoal.value) || 5,
    })
    notify(res?.message || 'تم حفظ بيانات ملفك الشخصي.')
  } catch (e) {
    profErr.value = e?.message || 'تعذّر حفظ البيانات.'
  } finally {
    profSaving.value = false
  }
}

/* ==================== الأمان وكلمة المرور ==================== */
const curPass = ref('')
const newPass = ref('')
const confirmPass = ref('')
const passBusy = ref(false)
const passErr = ref('')
const sessionsBusy = ref(false)

async function savePassword() {
  if (passBusy.value) return
  passErr.value = ''
  if (newPass.value !== confirmPass.value) {
    passErr.value = 'تأكيد كلمة المرور الجديدة غير متطابق.'
    return
  }
  passBusy.value = true
  try {
    const res = await reader.updatePassword({
      current_password: curPass.value,
      new_password: newPass.value,
      new_password_confirmation: confirmPass.value,
    })
    curPass.value = ''
    newPass.value = ''
    confirmPass.value = ''
    notify(res?.message || 'تم تغيير كلمة المرور بنجاح.')
  } catch (e) {
    passErr.value = e?.message || 'تعذّر تغيير كلمة المرور.'
  } finally {
    passBusy.value = false
  }
}

async function revokeOthers() {
  if (sessionsBusy.value) return
  sessionsBusy.value = true
  try {
    const res = await reader.logoutOthers()
    notify(res?.message || 'تم إنهاء الجلسات الأخرى.')
  } catch (e) {
    notify(e?.message || 'تعذّر تنفيذ الطلب.')
  } finally {
    sessionsBusy.value = false
  }
}

function downloadFullBackup() {
  const payload = {
    exportedAt: new Date().toISOString(),
    account: {
      name: reader.user?.name,
      city: reader.user?.city,
      bio: reader.user?.bio,
      daily_quran_goal: reader.user?.daily_quran_goal,
    },
    studyNotes: studyNotes.notes,
    saved: saved.exportBackup ? saved.exportBackup() : {},
    questions: reader.questions,
  }
  const blob = new Blob([JSON.stringify(payload, null, 2)], { type: 'application/json' })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = `basaer-account-backup-${new Date().toISOString().slice(0, 10)}.json`
  document.body.appendChild(a)
  a.click()
  a.remove()
  setTimeout(() => URL.revokeObjectURL(url), 3000)
  notify('تم تنزيل نسخة احتياطية كاملة لحسابك وفوائدك.')
}

function handleLogout() {
  reader.logout(() => studyNotes.clearOnLogout())
  router.push('/')
}

function openAuth(tab = 'register') {
  reader.promptAuth(() => {
    syncProfileForm()
    fetchQuestions()
  }, tab)
}

watch(() => reader.isLoggedIn, (logged) => {
  if (logged) {
    syncProfileForm()
    fetchQuestions()
  }
})

watch(() => route.query.tab, (t) => {
  if (t && VALID_TABS.includes(t)) activeTab.value = t
})

onMounted(() => {
  if (reader.isLoggedIn) {
    syncProfileForm()
    reader.refreshMe().then(syncProfileForm).catch(() => {})
    fetchQuestions()
  }
})
</script>

<template>
  <div class="page acc-page">
    <Transition name="fade">
      <div v-if="toast" class="acc-toast" role="status">
        <i class="ti ti-circle-check" aria-hidden="true"></i>
        <span>{{ toast }}</span>
      </div>
    </Transition>

    <!-- شاشة الترحيب لغير المسجلين -->
    <section v-if="!reader.isLoggedIn" class="guest-hero">
      <div class="gh-ico"><i class="ti ti-user-circle" aria-hidden="true"></i></div>
      <h1>حسابك الشخصي في بصائر</h1>
      <p>
        مساحتك العلمية الخاصة لمتابعة ردود الشيخ على أسئلتك، وحفظ فوائدك وملاحظاتك سحابيًا، ومتابعة وردك القرآني اليومي.
      </p>

      <div class="gh-grid">
        <div class="gh-feat">
          <i class="ti ti-message-check"></i>
          <strong>صندوق أسئلتي وردود الشيخ</strong>
          <span>أرسل سؤالك للشيخ وتابع حالته واستلم الإجابة مباشرةً في حسابك.</span>
        </div>
        <div class="gh-feat">
          <i class="ti ti-notebook"></i>
          <strong>دفتر طالب العلم السحابي</strong>
          <span>ملاحظاتك المرتبطة بصفحات الكتب التراثية محفوظة ومتاحة على كل أجهزتك.</span>
        </div>
        <div class="gh-feat">
          <i class="ti ti-book-2"></i>
          <strong>متابعة الورد والختمة</strong>
          <span>حدّد هدفك اليومي من المصحف الشريف وتابع نسبة إنجازك لحظة بلحظة.</span>
        </div>
        <div class="gh-feat">
          <i class="ti ti-shield-check"></i>
          <strong>أمان وخصوصية كاملة</strong>
          <span>تحكّم كامل في جلساتك وبياناتك مع إمكانية تنزيل نسخة احتياطية كاملة.</span>
        </div>
      </div>

      <div class="gh-actions">
        <button type="button" class="btn-primary" @click="openAuth('register')">
          <i class="ti ti-user-plus"></i> إنشاء حساب مجاني
        </button>
        <button type="button" class="btn-ghost" @click="openAuth('login')">
          <i class="ti ti-login"></i> تسجيل الدخول
        </button>
      </div>
    </section>

    <!-- لوحة الحساب الشخصي المتقدمة -->
    <template v-else>
      <!-- 1. بطاقة الهوية والإحصائيات -->
      <section class="acc-hero">
        <div class="ah-top">
          <div class="ah-ident">
            <div class="ah-avatar">{{ (reader.user?.name || 'ق').slice(0, 1) }}</div>
            <div class="ah-info">
              <div class="ah-name-row">
                <h1>{{ reader.user?.name }}</h1>
                <span v-if="reader.user?.city" class="ah-city">
                  <i class="ti ti-map-pin" aria-hidden="true"></i> {{ reader.user.city }}
                </span>
              </div>
              <p v-if="reader.user?.bio" class="ah-bio">{{ reader.user.bio }}</p>
              <div class="ah-meta">
                <span dir="ltr"><i class="ti ti-phone" aria-hidden="true"></i> {{ reader.user?.phone }}</span>
                <span v-if="reader.user?.created_at">
                  <i class="ti ti-calendar" aria-hidden="true"></i> عضو منذ {{ formatDate(reader.user.created_at) }}
                </span>
              </div>
            </div>
          </div>

          <div class="ah-actions">
            <RouterLink to="/ask" class="btn-primary sm">
              <i class="ti ti-message-plus"></i> اسأل الشيخ
            </RouterLink>
            <button type="button" class="btn-ghost sm" @click="selectTab('profile')">
              <i class="ti ti-edit"></i> تعديل الملف
            </button>
          </div>
        </div>

        <div class="ah-stats">
          <button type="button" class="stat-card" :class="{ alert: reader.unreadReplies > 0 }" @click="selectTab('questions')">
            <i class="ti ti-message-check"></i>
            <div class="sc-txt">
              <strong>{{ toArDigits(reader.questions.length || reader.user?.questions_count || 0) }}</strong>
              <span>أسئلتي للشيخ</span>
            </div>
            <span v-if="reader.unreadReplies > 0" class="sc-pill">{{ toArDigits(reader.unreadReplies) }} رد جديد</span>
          </button>

          <RouterLink to="/notebook" class="stat-card">
            <i class="ti ti-notebook"></i>
            <div class="sc-txt">
              <strong>{{ toArDigits(studyNotes.notes.length) }}</strong>
              <span>ملاحظات الدفتر</span>
            </div>
          </RouterLink>

          <RouterLink to="/saved" class="stat-card">
            <i class="ti ti-bookmark"></i>
            <div class="sc-txt">
              <strong>{{ toArDigits(totalSaved) }}</strong>
              <span>محفوظاتي</span>
            </div>
          </RouterLink>

          <button type="button" class="stat-card" @click="selectTab('journey')">
            <i class="ti ti-book-2"></i>
            <div class="sc-txt">
              <strong>{{ toArDigits(quranPercent) }}٪</strong>
              <span>ختمة المصحف</span>
            </div>
          </button>
        </div>
      </section>

      <!-- 2. شريط التبويبات -->
      <nav class="acc-tabs" role="tablist" aria-label="أقسام الحساب الشخصي">
        <button type="button" role="tab" :aria-selected="activeTab === 'questions'" :class="{ on: activeTab === 'questions' }" @click="selectTab('questions')">
          <i class="ti ti-inbox"></i>
          <span>أسئلتي وردود الشيخ</span>
          <span v-if="reader.unreadReplies > 0" class="tab-badge">{{ toArDigits(reader.unreadReplies) }}</span>
        </button>
        <button type="button" role="tab" :aria-selected="activeTab === 'journey'" :class="{ on: activeTab === 'journey' }" @click="selectTab('journey')">
          <i class="ti ti-chart-dots-3"></i>
          <span>رحلتي العلمية</span>
        </button>
        <button type="button" role="tab" :aria-selected="activeTab === 'profile'" :class="{ on: activeTab === 'profile' }" @click="selectTab('profile')">
          <i class="ti ti-user-cog"></i>
          <span>الملف الشخصي</span>
        </button>
        <button type="button" role="tab" :aria-selected="activeTab === 'security'" :class="{ on: activeTab === 'security' }" @click="selectTab('security')">
          <i class="ti ti-shield-lock"></i>
          <span>الأمان والجلسات</span>
        </button>
      </nav>

      <!-- التبويب 1: أسئلتي وردود الشيخ -->
      <section v-if="activeTab === 'questions'" class="acc-panel">
        <div class="panel-head">
          <div class="filter-pills">
            <button type="button" :class="{ on: qFilter === 'all' }" @click="qFilter = 'all'">
              الكل ({{ toArDigits(reader.questions.length) }})
            </button>
            <button type="button" :class="{ on: qFilter === 'answered' }" @click="qFilter = 'answered'">
              وصل الرد ({{ toArDigits(answeredCount) }})
            </button>
            <button type="button" :class="{ on: qFilter === 'pending' }" @click="qFilter = 'pending'">
              قيد الانتظار ({{ toArDigits(pendingCount) }})
            </button>
          </div>
          <div class="ph-right">
            <button type="button" class="btn-ghost sm" :disabled="loadingQ" @click="fetchQuestions">
              <i class="ti ti-refresh"></i> تحديث
            </button>
            <RouterLink to="/ask" class="btn-primary sm">
              <i class="ti ti-plus"></i> سؤال جديد
            </RouterLink>
          </div>
        </div>

        <div v-if="loadingQ && !reader.questions.length" class="empty-box">
          <i class="ti ti-loader-2 spin"></i>
          <p>جاري تحميل أسئلتك وردود الشيخ...</p>
        </div>

        <div v-else-if="!filteredQuestions.length" class="empty-box">
          <i class="ti ti-message-question"></i>
          <strong>{{ qFilter === 'all' ? 'لم ترسل أي سؤال للشيخ بعد' : 'لا توجد رسائل في هذا التصنيف' }}</strong>
          <p>يمكنك طرح استفسارك العلمي أو اقتراح موضوع لدرس قادم، وسيصلك رد الشيخ هنا مباشرةً.</p>
          <RouterLink to="/ask" class="btn-primary sm">
            <i class="ti ti-send"></i> أرسل سؤالك الأول
          </RouterLink>
        </div>

        <div v-else class="q-list">
          <article
            v-for="q in filteredQuestions"
            :key="q.id"
            class="q-card"
            :class="{ unread: q.is_unread_reply, answered: Boolean(q.answer) }"
          >
            <header class="qc-head">
              <div class="qc-badges">
                <span class="badge kind">{{ q.kind_label }}</span>
                <span v-if="q.topic" class="badge topic">{{ q.topic.name }}</span>
                <span class="badge status" :class="q.status">{{ q.status_label }}</span>
                <span v-if="q.is_unread_reply" class="badge new-reply">رد جديد</span>
              </div>
              <div class="qc-right">
                <time class="qc-date">{{ formatDate(q.created_at) }}</time>
                <button
                  v-if="!q.answer"
                  type="button"
                  class="qc-del"
                  title="حذف السؤال"
                  aria-label="حذف السؤال"
                  @click="removeQuestion(q)"
                >
                  <i class="ti ti-trash"></i>
                </button>
              </div>
            </header>

            <p class="qc-body">{{ q.body }}</p>

            <!-- رد الشيخ -->
            <div v-if="q.answer" class="qc-reply" @click="markRead(q)">
              <div class="qr-head">
                <span class="qr-title">
                  <i class="ti ti-rosette-discount-check"></i>
                  رد الشيخ
                </span>
                <time v-if="q.answered_at" class="qr-date">{{ formatDate(q.answered_at) }}</time>
              </div>
              <p class="qr-text">{{ q.answer }}</p>
              <div class="qr-actions">
                <button v-if="q.is_unread_reply" type="button" class="qr-btn primary" @click.stop="markRead(q)">
                  <i class="ti ti-checks"></i> تحديد كمقروء
                </button>
                <button type="button" class="qr-btn" @click.stop="saveReplyToNotebook(q)">
                  <i class="ti ti-notebook"></i> حفظ في دفتري
                </button>
                <button type="button" class="qr-btn" @click.stop="copyReply(q)">
                  <i class="ti ti-copy"></i> نسخ
                </button>
              </div>
            </div>

            <div v-else class="qc-waiting">
              <i class="ti ti-clock-hour-4"></i>
              <span>سؤالك قيد المراجعة — سيظهر رد الشيخ هنا فور الإجابة عنه.</span>
            </div>
          </article>
        </div>
      </section>

      <!-- التبويب 2: رحلتي العلمية -->
      <section v-else-if="activeTab === 'journey'" class="acc-panel journey-grid">
        <div class="j-card">
          <div class="jc-head">
            <h2><i class="ti ti-book-2"></i> متابعة ورد المصحف الشريف</h2>
            <RouterLink to="/quran" class="jc-link">فتح المصحف ←</RouterLink>
          </div>
          <div class="khatma-bar">
            <div class="kb-track"><div class="kb-fill" :style="{ width: quranPercent + '%' }"></div></div>
            <div class="kb-meta">
              <span>{{ quranPage ? `وصلت إلى صفحة ${toArDigits(quranPage)} من ٦٠٤` : 'لم تبدأ القراءة بعد' }}</span>
              <strong>{{ toArDigits(quranPercent) }}٪</strong>
            </div>
          </div>
          <div class="j-mini-stats">
            <div>
              <span>هدفك اليومي</span>
              <strong>{{ toArDigits(dailyGoal) }} صفحات</strong>
            </div>
            <div>
              <span>المدة المتبقية للختمة</span>
              <strong>{{ daysToFinish ? `${toArDigits(daysToFinish)} يوم` : 'أتممت الختمة!' }}</strong>
            </div>
            <div>
              <span>علامات المصحف</span>
              <strong>{{ toArDigits(quran.bookmarks?.length || 0) }} علامة</strong>
            </div>
          </div>
        </div>

        <div class="j-card">
          <div class="jc-head">
            <h2><i class="ti ti-notebook"></i> آخر ملاحظات دفتر طالب العلم</h2>
            <RouterLink to="/notebook" class="jc-link">فتح الدفتر ←</RouterLink>
          </div>
          <div v-if="!studyNotes.notes.length" class="j-empty">لا توجد ملاحظات بعد — دوّن فوائدك أثناء قراءة الكتب والدروس.</div>
          <ul v-else class="j-list">
            <li v-for="n in studyNotes.notes.slice(0, 4)" :key="n.id">
              <RouterLink to="/notebook" class="j-item">
                <i class="ti ti-file-text"></i>
                <div>
                  <strong>{{ n.title || 'ملاحظة علمية' }}</strong>
                  <small>{{ (n.body || '').slice(0, 70) || 'بدون نص' }}</small>
                </div>
              </RouterLink>
            </li>
          </ul>
        </div>

        <div class="j-card">
          <div class="jc-head">
            <h2><i class="ti ti-books"></i> آخر كتب التراث التي قرأتها</h2>
            <RouterLink to="/books" class="jc-link">المكتبة ←</RouterLink>
          </div>
          <div v-if="!recentBooks.length" class="j-empty">تصفّح المكتبة الأزهرية والتراثية لمتابعة قراءاتك هنا.</div>
          <ul v-else class="j-list">
            <li v-for="b in recentBooks" :key="b.id">
              <RouterLink :to="`/books/${b.id}?pg=${b.pg || 1}`" class="j-item">
                <i class="ti ti-book"></i>
                <div>
                  <strong>{{ b.title }}</strong>
                  <small>صفحة {{ toArDigits(b.pg || 1) }}</small>
                </div>
              </RouterLink>
            </li>
          </ul>
        </div>

        <div class="j-card backup-card">
          <div class="jc-head">
            <h2><i class="ti ti-cloud-download"></i> نسخة احتياطية شاملة لبياناتك</h2>
          </div>
          <p class="j-desc">
            نزّل ملفًا واحدًا يحتوي على كل أسئلتك وردود الشيخ، وملاحظات دفتر طالب العلم، ومحفوظاتك ومفضلتك للاحتفاظ بها في أي وقت.
          </p>
          <div class="backup-actions">
            <button type="button" class="btn-primary sm" @click="downloadFullBackup">
              <i class="ti ti-download"></i> تنزيل النسخة الاحتياطية (JSON)
            </button>
            <RouterLink to="/saved" class="btn-ghost sm">
              <i class="ti ti-bookmark"></i> إدارة محفوظاتي
            </RouterLink>
          </div>
        </div>
      </section>

      <!-- التبويب 3: الملف الشخصي والتفضيلات -->
      <section v-else-if="activeTab === 'profile'" class="acc-panel two-col">
        <form class="form-card" @submit.prevent="saveProfile">
          <h2><i class="ti ti-id"></i> البيانات الشخصية</h2>

          <div v-if="profErr" class="err-box">{{ profErr }}</div>

          <label class="field">
            <span>الاسم الكامل</span>
            <input v-model="profName" type="text" required minlength="2" maxlength="120" class="input" />
          </label>

          <div class="f-row">
            <label class="field">
              <span>رقم الموبايل (للدخول)</span>
              <input :value="reader.user?.phone" type="text" dir="ltr" disabled class="input disabled" />
            </label>
            <label class="field">
              <span>المدينة / البلد (اختياري)</span>
              <input v-model="profCity" type="text" maxlength="100" placeholder="مثال: القاهرة، مصر" class="input" />
            </label>
          </div>

          <label class="field">
            <span>نبذة مختصرة أو اهتماماتك العلمية (اختياري)</span>
            <textarea v-model="profBio" rows="3" maxlength="300" placeholder="مثال: مهتم بالفقه الشافعي والتفسير وتزكية النفس..." class="input"></textarea>
          </label>

          <label class="field">
            <span>هدف الورد اليومي من المصحف (عدد الصفحات يوميًا)</span>
            <input v-model.number="profGoal" type="number" min="1" max="604" class="input" />
          </label>

          <button type="submit" class="btn-primary" :disabled="profSaving">
            <i class="ti ti-device-floppy"></i>
            {{ profSaving ? 'جاري الحفظ...' : 'حفظ التغييرات' }}
          </button>
        </form>

        <div class="form-card">
          <h2><i class="ti ti-palette"></i> تفضيلات المظهر والقراءة</h2>
          <p class="j-desc">اختر المظهر الأنسب لعينيك أثناء القراءة والبحث في المنصة:</p>
          <div class="theme-grid">
            <button type="button" :class="{ on: theme.mode === 'system' }" @click="theme.setMode('system')">
              <i class="ti ti-device-desktop"></i>
              <strong>تلقائي</strong>
              <small>حسب نظام جهازك</small>
            </button>
            <button type="button" :class="{ on: theme.mode === 'light' }" @click="theme.setMode('light')">
              <i class="ti ti-sun"></i>
              <strong>نهاري</strong>
              <small>إضاءة واضحة مريحة</small>
            </button>
            <button type="button" :class="{ on: theme.mode === 'dark' }" @click="theme.setMode('dark')">
              <i class="ti ti-moon"></i>
              <strong>ليلي</strong>
              <small>مريح للقراءة ليلًا</small>
            </button>
          </div>
        </div>
      </section>

      <!-- التبويب 4: الأمان والجلسات -->
      <section v-else-if="activeTab === 'security'" class="acc-panel two-col">
        <form class="form-card" @submit.prevent="savePassword">
          <h2><i class="ti ti-key"></i> تغيير كلمة المرور</h2>

          <div v-if="passErr" class="err-box">{{ passErr }}</div>

          <label class="field">
            <span>كلمة المرور الحالية</span>
            <input v-model="curPass" type="password" required autocomplete="current-password" class="input" />
          </label>

          <label class="field">
            <span>كلمة المرور الجديدة (٦ أحرف على الأقل)</span>
            <input v-model="newPass" type="password" required minlength="6" maxlength="100" autocomplete="new-password" class="input" />
          </label>

          <label class="field">
            <span>تأكيد كلمة المرور الجديدة</span>
            <input v-model="confirmPass" type="password" required minlength="6" maxlength="100" autocomplete="new-password" class="input" />
          </label>

          <button type="submit" class="btn-primary" :disabled="passBusy">
            <i class="ti ti-lock-check"></i>
            {{ passBusy ? 'جاري التحديث...' : 'تحديث كلمة المرور' }}
          </button>
        </form>

        <div class="form-card">
          <h2><i class="ti ti-devices"></i> الجلسات النشطة</h2>
          <p class="j-desc">
            عدد الأجهزة المسجّل عليها الدخول حاليًا:
            <strong>{{ toArDigits(reader.user?.sessions_count || 1) }}</strong>
          </p>
          <p v-if="reader.user?.last_login_at" class="j-desc">
            آخر تسجيل دخول: <strong>{{ formatDate(reader.user.last_login_at) }}</strong>
          </p>

          <div class="sec-actions">
            <button type="button" class="btn-ghost" :disabled="sessionsBusy" @click="revokeOthers">
              <i class="ti ti-devices-off"></i>
              {{ sessionsBusy ? 'جاري التنفيذ...' : 'تسجيل الخروج من جميع الأجهزة الأخرى' }}
            </button>

            <button type="button" class="btn-danger" @click="handleLogout">
              <i class="ti ti-logout"></i>
              تسجيل الخروج من هذا الجهاز
            </button>
          </div>
        </div>
      </section>
    </template>
  </div>
</template>

<style scoped>
.acc-page { max-width: 980px; gap: 18px; }

.acc-toast {
  position: fixed;
  bottom: 24px;
  inset-inline-start: 50%;
  transform: translateX(50%);
  z-index: 1000;
  display: inline-flex;
  align-items: center;
  gap: 8px;
  padding: 12px 18px;
  border-radius: 14px;
  background: var(--primary);
  color: var(--on-primary);
  font-size: 14px;
  font-weight: 600;
  box-shadow: 0 12px 32px rgba(0, 0, 0, 0.25);
}

/* Guest Hero */
.guest-hero {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 24px;
  padding: 36px 24px;
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  gap: 14px;
}
.gh-ico {
  width: 66px; height: 66px; border-radius: 20px;
  background: linear-gradient(135deg, #1d5443, #26604f);
  color: #fff; display: grid; place-items: center; font-size: 34px;
  box-shadow: 0 10px 26px rgba(38, 96, 79, 0.24);
}
.guest-hero h1 { margin: 0; font-size: 24px; color: var(--text); }
.guest-hero > p { margin: 0; max-width: 540px; color: var(--text-2); line-height: 1.75; font-size: 15px; }

.gh-grid {
  width: 100%;
  display: grid;
  grid-template-columns: repeat(2, 1fr);
  gap: 12px;
  margin: 8px 0;
  text-align: right;
}
.gh-feat {
  padding: 16px;
  border-radius: 16px;
  background: var(--surface);
  border: 1px solid var(--border);
  display: flex;
  flex-direction: column;
  gap: 5px;
}
.gh-feat .ti { font-size: 22px; color: var(--primary); }
.gh-feat strong { font-size: 14.5px; color: var(--text); }
.gh-feat span { font-size: 13px; color: var(--text-2); line-height: 1.6; }

.gh-actions { display: flex; flex-wrap: wrap; justify-content: center; gap: 10px; margin-top: 4px; }

/* Logged-in Hero */
.acc-hero {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 22px;
  padding: 22px;
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  gap: 18px;
}
.ah-top {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-start;
  justify-content: space-between;
  gap: 16px;
}
.ah-ident { display: flex; align-items: flex-start; gap: 14px; min-width: 0; flex: 1; }
.ah-avatar {
  width: 60px; height: 60px; border-radius: 18px; flex-shrink: 0;
  background: linear-gradient(135deg, #1d5443, #2f6b5a);
  color: #fff; display: grid; place-items: center;
  font-size: 26px; font-weight: 700;
  box-shadow: 0 8px 20px rgba(38, 96, 79, 0.22);
}
.ah-info { display: flex; flex-direction: column; gap: 5px; min-width: 0; }
.ah-name-row { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; }
.ah-name-row h1 { margin: 0; font-size: 21px; color: var(--text); }
.ah-city {
  display: inline-flex; align-items: center; gap: 4px;
  padding: 3px 10px; border-radius: 999px;
  background: var(--primary-soft); color: var(--primary);
  font-size: 12px; font-weight: 600;
}
.ah-bio { margin: 0; font-size: 13.5px; color: var(--text-2); line-height: 1.6; }
.ah-meta { display: flex; flex-wrap: wrap; gap: 12px; font-size: 12.5px; color: var(--text-3); }
.ah-meta span { display: inline-flex; align-items: center; gap: 4px; }

.ah-actions { display: flex; flex-wrap: wrap; gap: 8px; }

.ah-stats {
  display: grid;
  grid-template-columns: repeat(4, 1fr);
  gap: 10px;
}
.stat-card {
  position: relative;
  display: flex; align-items: center; gap: 11px;
  padding: 13px 14px; border-radius: 15px;
  background: var(--surface); border: 1px solid var(--border);
  text-align: right; transition: border-color 0.15s ease, transform 0.12s ease;
}
.stat-card:hover { border-color: var(--primary); transform: translateY(-1px); }
.stat-card.alert { border-color: var(--primary); background: var(--primary-soft); }
.stat-card .ti { font-size: 22px; color: var(--primary); flex-shrink: 0; }
.sc-txt { display: flex; flex-direction: column; line-height: 1.25; }
.sc-txt strong { font-size: 18px; font-weight: 700; color: var(--text); }
.sc-txt span { font-size: 12px; color: var(--text-3); }
.sc-pill {
  position: absolute; top: -8px; inset-inline-end: 10px;
  padding: 2px 8px; border-radius: 999px;
  background: #dc2626; color: #fff; font-size: 10.5px; font-weight: 700;
}

/* Tabs */
.acc-tabs {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}
.acc-tabs button {
  display: inline-flex; align-items: center; gap: 7px;
  padding: 10px 15px; border-radius: 13px;
  background: var(--card); border: 1px solid var(--border);
  color: var(--text-2); font-size: 14px; font-weight: 600;
  transition: background 0.15s ease, border-color 0.15s ease, color 0.15s ease;
}
.acc-tabs button:hover { border-color: var(--primary); color: var(--primary); }
.acc-tabs button.on {
  background: var(--primary); border-color: var(--primary); color: var(--on-primary);
  box-shadow: 0 6px 16px rgba(38, 96, 79, 0.22);
}
.tab-badge {
  padding: 1px 7px; border-radius: 999px;
  background: #dc2626; color: #fff; font-size: 11px; font-weight: 700;
}
.acc-tabs button.on .tab-badge { background: #fff; color: var(--primary); }

/* Panels */
.acc-panel { display: flex; flex-direction: column; gap: 14px; }
.panel-head {
  display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 10px;
}
.filter-pills { display: flex; flex-wrap: wrap; gap: 6px; }
.filter-pills button {
  padding: 7px 13px; border-radius: 999px;
  background: var(--surface); border: 1px solid var(--border);
  color: var(--text-2); font-size: 13px; font-weight: 600;
}
.filter-pills button.on { background: var(--primary-soft); border-color: var(--primary); color: var(--primary); }
.ph-right { display: flex; gap: 8px; }

.empty-box {
  background: var(--card); border: 1px solid var(--border); border-radius: 20px;
  padding: 40px 20px; text-align: center;
  display: flex; flex-direction: column; align-items: center; gap: 10px; color: var(--text-2);
}
.empty-box .ti { font-size: 36px; color: var(--primary); opacity: 0.85; }
.empty-box strong { font-size: 16px; color: var(--text); }
.empty-box p { margin: 0; max-width: 400px; font-size: 13.5px; line-height: 1.7; }

/* Questions List */
.q-list { display: flex; flex-direction: column; gap: 12px; }
.q-card {
  background: var(--card); border: 1px solid var(--border); border-radius: 18px;
  padding: 18px; box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 12px;
}
.q-card.unread { border-color: var(--primary); box-shadow: 0 0 0 2px var(--primary-soft); }

.qc-head { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 8px; }
.qc-badges { display: flex; flex-wrap: wrap; align-items: center; gap: 6px; }
.badge {
  padding: 3px 10px; border-radius: 999px; font-size: 12px; font-weight: 600;
  background: var(--surface); color: var(--text-2);
}
.badge.kind { background: var(--primary-soft); color: var(--primary); }
.badge.status.answered { background: #dcfce7; color: #166534; }
.badge.status.reviewed { background: #fef9c3; color: #854d0e; }
.badge.new-reply { background: #dc2626; color: #fff; }

.qc-right { display: flex; align-items: center; gap: 8px; }
.qc-date { font-size: 12.5px; color: var(--text-3); }
.qc-del {
  width: 30px; height: 30px; border-radius: 8px; display: grid; place-items: center;
  color: var(--text-3); font-size: 16px;
}
.qc-del:hover { background: var(--danger-bg); color: var(--danger-text); }

.qc-body { margin: 0; font-size: 15px; line-height: 1.8; color: var(--text); white-space: pre-line; }

.qc-reply {
  padding: 16px; border-radius: 14px;
  background: linear-gradient(135deg, var(--primary-soft), var(--surface));
  border: 1px solid color-mix(in srgb, var(--primary) 30%, var(--border));
  display: flex; flex-direction: column; gap: 10px;
}
.qr-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.qr-title {
  display: inline-flex; align-items: center; gap: 6px;
  font-size: 14px; font-weight: 700; color: var(--primary);
}
.qr-date { font-size: 12px; color: var(--text-3); }
.qr-text { margin: 0; font-size: 15px; line-height: 1.9; color: var(--text); white-space: pre-line; }
.qr-actions { display: flex; flex-wrap: wrap; gap: 8px; padding-top: 4px; }
.qr-btn {
  display: inline-flex; align-items: center; gap: 5px;
  padding: 6px 12px; border-radius: 10px;
  background: var(--card); border: 1px solid var(--border);
  color: var(--text-2); font-size: 12.5px; font-weight: 600;
}
.qr-btn:hover { border-color: var(--primary); color: var(--primary); }
.qr-btn.primary { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }

.qc-waiting {
  display: flex; align-items: center; gap: 8px;
  padding: 10px 13px; border-radius: 12px;
  background: var(--surface); color: var(--text-3); font-size: 13px;
}

/* Journey Grid */
.journey-grid { display: grid; grid-template-columns: repeat(2, 1fr); gap: 14px; }
.j-card {
  background: var(--card); border: 1px solid var(--border); border-radius: 18px;
  padding: 18px; box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 12px;
}
.jc-head { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.jc-head h2 { margin: 0; font-size: 16px; display: inline-flex; align-items: center; gap: 7px; color: var(--text); }
.jc-head h2 .ti { color: var(--primary); font-size: 20px; }
.jc-link { font-size: 13px; font-weight: 700; color: var(--primary); }

.khatma-bar { display: flex; flex-direction: column; gap: 8px; }
.kb-track { height: 10px; border-radius: 999px; background: var(--surface); overflow: hidden; }
.kb-fill { height: 100%; border-radius: 999px; background: linear-gradient(90deg, #1d5443, #2f6b5a); transition: width 0.3s ease; }
.kb-meta { display: flex; justify-content: space-between; font-size: 13px; color: var(--text-2); }
.kb-meta strong { color: var(--primary); }

.j-mini-stats { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
.j-mini-stats > div {
  padding: 10px; border-radius: 12px; background: var(--surface);
  display: flex; flex-direction: column; gap: 3px; text-align: center;
}
.j-mini-stats span { font-size: 11.5px; color: var(--text-3); }
.j-mini-stats strong { font-size: 14px; color: var(--text); }

.j-list { list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 8px; }
.j-item {
  display: flex; align-items: flex-start; gap: 10px;
  padding: 10px 12px; border-radius: 12px; background: var(--surface);
  transition: background 0.15s ease;
}
.j-item:hover { background: var(--primary-soft); }
.j-item .ti { font-size: 18px; color: var(--primary); margin-top: 2px; flex-shrink: 0; }
.j-item strong { display: block; font-size: 13.5px; color: var(--text); }
.j-item small { display: block; font-size: 12px; color: var(--text-3); margin-top: 2px; }
.j-empty { font-size: 13.5px; color: var(--text-3); padding: 12px 0; }
.j-desc { margin: 0; font-size: 13.5px; color: var(--text-2); line-height: 1.7; }
.backup-actions { display: flex; flex-wrap: wrap; gap: 8px; margin-top: auto; }

/* Profile & Security Forms */
.two-col { display: grid; grid-template-columns: 1.2fr 1fr; gap: 14px; align-items: start; }
.form-card {
  background: var(--card); border: 1px solid var(--border); border-radius: 18px;
  padding: 20px; box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 14px;
}
.form-card h2 { margin: 0; font-size: 16.5px; display: inline-flex; align-items: center; gap: 7px; color: var(--text); }
.form-card h2 .ti { color: var(--primary); font-size: 20px; }

.f-row { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
.field { display: flex; flex-direction: column; gap: 5px; }
.field span { font-size: 13px; font-weight: 600; color: var(--text-2); }
.input {
  padding: 10px 12px; border-radius: 12px;
  border: 1px solid var(--border); background: var(--surface);
  color: var(--text); font-family: inherit; font-size: 14px; outline: none;
}
.input:focus { border-color: var(--primary); background: var(--card); }
.input.disabled { opacity: 0.65; cursor: not-allowed; }
.err-box { padding: 10px 12px; border-radius: 11px; background: var(--danger-bg); color: var(--danger-text); font-size: 13px; }

.theme-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; }
.theme-grid button {
  padding: 14px 10px; border-radius: 14px; text-align: center;
  background: var(--surface); border: 1px solid var(--border);
  display: flex; flex-direction: column; align-items: center; gap: 4px;
  color: var(--text-2);
}
.theme-grid button .ti { font-size: 22px; }
.theme-grid button strong { font-size: 13.5px; color: var(--text); }
.theme-grid button small { font-size: 11px; color: var(--text-3); }
.theme-grid button.on { border-color: var(--primary); background: var(--primary-soft); color: var(--primary); }

.sec-actions { display: flex; flex-direction: column; gap: 10px; margin-top: 4px; }

/* Buttons */
.btn-primary, .btn-ghost, .btn-danger {
  display: inline-flex; align-items: center; justify-content: center; gap: 7px;
  height: 42px; padding: 0 18px; border-radius: 12px;
  font-size: 14px; font-weight: 700; transition: background 0.15s ease, border-color 0.15s ease;
}
.btn-primary { background: var(--primary); color: var(--on-primary); box-shadow: 0 6px 16px rgba(38, 96, 79, 0.2); }
.btn-primary:hover { background: var(--primary-hover); }
.btn-primary:disabled { opacity: 0.6; }
.btn-ghost { background: var(--surface); border: 1px solid var(--border); color: var(--text); }
.btn-ghost:hover { border-color: var(--primary); color: var(--primary); background: var(--primary-soft); }
.btn-danger { background: var(--danger-bg); border: 1px solid transparent; color: var(--danger-text); }
.btn-danger:hover { border-color: var(--danger-text); }
.btn-primary.sm, .btn-ghost.sm { height: 36px; padding: 0 14px; font-size: 13px; }

.spin { animation: accSpin 1s linear infinite; }
@keyframes accSpin { to { transform: rotate(360deg); } }

@media (max-width: 820px) {
  .ah-stats { grid-template-columns: repeat(2, 1fr); }
  .journey-grid, .two-col, .gh-grid { grid-template-columns: 1fr; }
  .f-row { grid-template-columns: 1fr; }
}
</style>
