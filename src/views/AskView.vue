<script setup>
import { ref, computed, watch } from 'vue'
import { api } from '@/api'
import { useFetch } from '@/composables/useFetch'
import { useSiteStore } from '@/stores/site'
import { useReaderStore } from '@/stores/reader'
import { useJsonLd } from '@/utils/usePageTitle'
import { date as formatDate, toArDigits } from '@/utils/format'

const store = useSiteStore()
const reader = useReaderStore()
const topics = computed(() => store.topics)

const publicQs = useFetch(() => api.publicQuestions())
const fatwas = computed(() => publicQs.data.value?.data || [])

useJsonLd(() => {
  if (!fatwas.value.length) return null
  const speakerName = store.site.speaker ? `الشيخ ${store.site.speaker}` : store.site.name || 'بصائر'
  return {
    '@type': 'FAQPage',
    mainEntity: fatwas.value.map((f) => ({
      '@type': 'Question',
      name: f.question,
      acceptedAnswer: {
        '@type': 'Answer',
        text: f.answer,
        dateCreated: f.answeredAt || undefined,
        author: { '@type': 'Person', name: speakerName },
      },
    })),
  }
}, 'basaer-ld-faq')

const kind = ref('question')
const topic = ref('')
const body = ref('')
const sending = ref(false)
const sentMsg = ref('')
const errMsg = ref('')

watch(() => reader.isLoggedIn, (logged) => {
  if (logged) errMsg.value = ''
})

function openAuth(tab = 'register') {
  reader.promptAuth(null, tab, {
    icon: 'ti-message-question',
    title: 'سجّل لإرسال سؤالك للشيخ',
    subtitle: 'أنشئ حسابًا مجانيًا في ثوانٍ لتصل إليك إجابة الشيخ مباشرةً داخل حسابك الشخصي مع إشعار فوري.',
  })
}

async function submit() {
  if (sending.value) return
  if (!reader.isLoggedIn) {
    openAuth('register')
    return
  }
  errMsg.value = ''
  sentMsg.value = ''
  if (body.value.trim().length < 10) {
    errMsg.value = 'اكتب سؤالك أو اقتراحك بوضوح (١٠ أحرف على الأقل).'
    return
  }
  sending.value = true
  try {
    const res = await api.submitQuestion(
      {
        kind: kind.value,
        name: reader.user?.name || null,
        topic: topic.value || null,
        body: body.value.trim(),
      },
      reader.token
    )
    sentMsg.value = res?.message || 'تم استلام رسالتك بنجاح وسيصلك رد الشيخ في حسابك الشخصي.'
    topic.value = ''
    body.value = ''
    reader.loadQuestions().catch(() => {})
  } catch (e) {
    if (e?.status === 401) {
      openAuth('login')
      return
    }
    errMsg.value = e?.message || 'تعذّر إرسال الرسالة الآن. حاول مرة أخرى.'
  } finally {
    sending.value = false
  }
}
</script>

<template>
  <div class="page ask-page">
    <header class="page-head">
      <h1>اسأل الشيخ أو اقترح موضوعًا</h1>
      <p>أرسل استفسارك العلمي أو اقترح موضوعًا لدرس قادم — ويصلك رد الشيخ مباشرةً داخل حسابك الشخصي بكل خصوصية.</p>
    </header>

    <!-- بوابة التسجيل قبل إرسال السؤال -->
    <section v-if="!reader.isLoggedIn" class="gate-card">
      <div class="gate-ico"><i class="ti ti-shield-lock" aria-hidden="true"></i></div>
      <h2>سجّل الدخول أولًا لإرسال سؤالك</h2>
      <p>
        حتى نتمكن من إيصال <strong>رد الشيخ إليك مباشرةً</strong> ومتابعة حالة سؤالك في أي وقت، يرجى إنشاء حساب مجاني أو تسجيل الدخول أولًا.
      </p>
      <ul class="gate-perks">
        <li><i class="ti ti-message-check"></i> استلام رد الشيخ مباشرةً داخل حسابك الشخصي</li>
        <li><i class="ti ti-bell-ringing"></i> تنبيه فوري فور وصول الإجابة على سؤالك</li>
        <li><i class="ti ti-notebook"></i> حفظ ردود الشيخ وفوائدك في دفتر طالب العلم السحابي</li>
      </ul>
      <div class="gate-actions">
        <button type="button" class="btn-submit" @click="openAuth('register')">
          <i class="ti ti-user-plus" aria-hidden="true"></i>
          إنشاء حساب جديد
        </button>
        <button type="button" class="btn-outline" @click="openAuth('login')">
          <i class="ti ti-login" aria-hidden="true"></i>
          لديّ حساب · تسجيل الدخول
        </button>
      </div>
    </section>

    <!-- نموذج الإرسال للمسجلين -->
    <template v-else>
      <div class="asker-bar">
        <div class="ab-user">
          <span class="ab-av">{{ (reader.user?.name || 'ق').slice(0, 1) }}</span>
          <div class="ab-txt">
            <strong>{{ reader.user?.name }}</strong>
            <span>سيصل رد الشيخ مباشرةً إلى حسابك الشخصي</span>
          </div>
        </div>
        <RouterLink to="/account" class="ab-link">
          <i class="ti ti-inbox" aria-hidden="true"></i>
          <span>أسئلتي وردود الشيخ</span>
          <span v-if="reader.unreadReplies > 0" class="ab-badge">{{ toArDigits(reader.unreadReplies) }} جديد</span>
        </RouterLink>
      </div>

      <div v-if="sentMsg" class="alert ok" role="status">
        <i class="ti ti-circle-check" aria-hidden="true"></i>
        <div class="alert-body">
          <span>{{ sentMsg }}</span>
          <RouterLink to="/account" class="alert-link">متابعة أسئلتي في حسابي الشخصي ←</RouterLink>
        </div>
      </div>

      <div v-if="errMsg" class="alert err" role="alert">
        <i class="ti ti-alert-circle" aria-hidden="true"></i>
        <span>{{ errMsg }}</span>
      </div>

      <form class="ask-card" @submit.prevent="submit">
        <div class="kind-row" role="group" aria-label="نوع الرسالة">
          <button type="button" :class="{ on: kind === 'question' }" @click="kind = 'question'">
            <i class="ti ti-message-question"></i> سؤال للشيخ
          </button>
          <button type="button" :class="{ on: kind === 'suggestion' }" @click="kind = 'suggestion'">
            <i class="ti ti-bulb"></i> اقتراح موضوع لدرس
          </button>
        </div>

        <label class="field">
          <span>الموضوع (اختياري)</span>
          <select v-model="topic">
            <option value="">— اختر الموضوع —</option>
            <option v-for="t in topics" :key="t.slug" :value="t.slug">{{ t.name }}</option>
          </select>
        </label>

        <label class="field">
          <span>{{ kind === 'question' ? 'نص السؤال' : 'تفاصيل الموضوع المقترح' }} *</span>
          <textarea
            v-model="body"
            rows="6"
            required
            minlength="10"
            maxlength="2000"
            :placeholder="kind === 'question' ? 'اكتب سؤالك بوضوح وإيجاز...' : 'اكتب الموضوع الذي تود أن يتناوله الشيخ في درس أو منشور...'"
          ></textarea>
        </label>

        <div class="ask-foot">
          <span class="hint"><i class="ti ti-lock" aria-hidden="true"></i> خصوصيتك محفوظة · الرد يظهر لك وحدك في حسابك</span>
          <button type="submit" class="btn-submit" :disabled="sending">
            <i class="ti ti-send" aria-hidden="true"></i>
            {{ sending ? 'جاري الإرسال...' : 'إرسال الرسالة' }}
          </button>
        </div>
      </form>
    </template>

    <!-- أرشيف الأسئلة والفتاوى العامة المجابة (مفتوح للجميع ومحركات الإجابة AEO) -->
    <section v-if="fatwas.length" class="faq-archive" aria-labelledby="faq-archive-title">
      <div class="faq-head">
        <h2 id="faq-archive-title">أسئلة وفتاوى مجابة</h2>
        <p>إجابات علمية مختارة من الشيخ {{ store.site.speaker || 'محمود الأزهري' }} نُشرت لتعميم الفائدة مع حفظ خصوصية السائلين.</p>
      </div>
      <div class="faq-list">
        <article v-for="f in fatwas" :key="f.id" class="faq-card">
          <div class="faq-meta">
            <RouterLink v-if="f.topic" :to="`/topics/${f.topic.slug}`" class="faq-topic">{{ f.topic.name }}</RouterLink>
            <span v-if="f.answeredAt" class="faq-date">{{ formatDate(f.answeredAt) }}</span>
          </div>
          <h3 class="faq-q">{{ f.question }}</h3>
          <div class="faq-a">
            <strong>إجابة الشيخ:</strong>
            <p>{{ f.answer }}</p>
          </div>
        </article>
      </div>
    </section>
  </div>
</template>

<style scoped>
.ask-page { max-width: 760px; gap: 18px; }

.gate-card {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 22px;
  padding: 32px 24px;
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  gap: 14px;
}
.gate-ico {
  width: 60px;
  height: 60px;
  border-radius: 18px;
  background: linear-gradient(135deg, #1d5443, #26604f);
  color: #ffffff;
  display: grid;
  place-items: center;
  font-size: 28px;
  box-shadow: 0 10px 24px rgba(38, 96, 79, 0.24);
}
.gate-card h2 { margin: 0; font-size: 21px; color: var(--text); }
.gate-card p { margin: 0; max-width: 480px; font-size: 14.5px; line-height: 1.75; color: var(--text-2); }

.gate-perks {
  list-style: none;
  margin: 4px 0;
  padding: 14px 18px;
  border-radius: 16px;
  background: var(--surface);
  border: 1px solid var(--border);
  display: flex;
  flex-direction: column;
  gap: 9px;
  text-align: right;
  width: 100%;
  max-width: 460px;
}
.gate-perks li {
  display: flex;
  align-items: center;
  gap: 9px;
  font-size: 13.5px;
  font-weight: 500;
  color: var(--text);
}
.gate-perks .ti { color: var(--primary); font-size: 18px; flex-shrink: 0; }

.gate-actions {
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 10px;
  margin-top: 4px;
}

.asker-bar {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding: 14px 16px;
  border-radius: 16px;
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
}
.ab-user { display: flex; align-items: center; gap: 10px; }
.ab-av {
  width: 40px;
  height: 40px;
  border-radius: 12px;
  background: var(--primary);
  color: var(--on-primary);
  display: grid;
  place-items: center;
  font-size: 17px;
  font-weight: 700;
  flex-shrink: 0;
}
.ab-txt { display: flex; flex-direction: column; line-height: 1.35; }
.ab-txt strong { font-size: 14.5px; color: var(--text); }
.ab-txt span { font-size: 12.5px; color: var(--text-3); }

.ab-link {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  padding: 8px 14px;
  border-radius: 12px;
  background: var(--primary-soft);
  color: var(--primary);
  font-size: 13.5px;
  font-weight: 700;
  transition: background 0.15s ease;
}
.ab-link:hover { background: var(--primary); color: var(--on-primary); }
.ab-badge {
  padding: 2px 7px;
  border-radius: 999px;
  background: #dc2626;
  color: #ffffff;
  font-size: 11px;
  font-weight: 700;
}

.alert {
  display: flex;
  align-items: flex-start;
  gap: 10px;
  padding: 14px 16px;
  border-radius: 14px;
  font-size: 14.5px;
}
.alert .ti { font-size: 20px; margin-top: 1px; flex-shrink: 0; }
.alert-body { display: flex; flex-direction: column; gap: 6px; }
.alert-link { font-size: 13.5px; font-weight: 700; color: inherit; text-decoration: underline; }
.alert.ok { background: var(--primary-soft); color: var(--primary); }
.alert.err { background: var(--danger-bg); color: var(--danger-text); }

.ask-card {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 20px;
  padding: 24px;
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.kind-row {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 8px;
}
.kind-row button {
  height: 44px;
  border-radius: 13px;
  border: 1px solid var(--border);
  background: var(--surface);
  color: var(--text-2);
  font-size: 14px;
  font-weight: 600;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  transition: background 0.15s ease, border-color 0.15s ease, color 0.15s ease;
}
.kind-row button.on {
  background: var(--primary-soft);
  border-color: var(--primary);
  color: var(--primary);
}

.field { display: flex; flex-direction: column; gap: 6px; }
.field span { font-size: 13.5px; font-weight: 600; color: var(--text-2); }
.field select,
.field textarea {
  padding: 11px 13px;
  border-radius: 13px;
  border: 1px solid var(--border);
  background: var(--surface);
  color: var(--text);
  font-family: inherit;
  font-size: 14.5px;
  outline: none;
  transition: border-color 0.15s ease, background 0.15s ease;
}
.field select:focus,
.field textarea:focus {
  border-color: var(--primary);
  background: var(--card);
}
.field textarea { resize: vertical; line-height: 1.75; }

.ask-foot {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  padding-top: 6px;
}
.hint {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12.5px;
  color: var(--text-3);
}

.btn-submit {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  height: 44px;
  padding: 0 22px;
  border-radius: 13px;
  background: var(--primary);
  color: var(--on-primary);
  font-size: 14.5px;
  font-weight: 700;
  box-shadow: 0 6px 18px rgba(38, 96, 79, 0.22);
  transition: background 0.15s ease, transform 0.12s ease;
}
.btn-submit:hover { background: var(--primary-hover); }
.btn-submit:disabled { opacity: 0.6; }

.btn-outline {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 7px;
  height: 44px;
  padding: 0 18px;
  border-radius: 13px;
  background: var(--surface);
  border: 1px solid var(--border);
  color: var(--text);
  font-size: 14px;
  font-weight: 600;
  transition: border-color 0.15s ease, color 0.15s ease, background 0.15s ease;
}
.btn-outline:hover { border-color: var(--primary); color: var(--primary); background: var(--primary-soft); }

@media (max-width: 600px) {
  .ask-card { padding: 18px; }
  .kind-row { grid-template-columns: 1fr; }
  .btn-submit, .btn-outline { width: 100%; }
}

.faq-archive {
  margin-top: 12px;
  display: flex;
  flex-direction: column;
  gap: 14px;
}
.faq-head h2 { margin: 0 0 4px; font-size: 20px; color: var(--text); }
.faq-head p { margin: 0; font-size: 13.5px; color: var(--text-3); }
.faq-list { display: flex; flex-direction: column; gap: 12px; }
.faq-card {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 18px;
  padding: 20px 22px;
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.faq-meta { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.faq-topic {
  font-size: 12px; font-weight: 600; color: var(--primary);
  background: var(--primary-soft); padding: 2px 10px; border-radius: 999px;
}
.faq-date { font-size: 12px; color: var(--text-3); }
.faq-q { margin: 0; font-size: 16px; line-height: 1.65; color: var(--text); font-weight: 700; }
.faq-a {
  background: var(--surface);
  border-inline-start: 3px solid var(--primary);
  border-radius: 12px;
  padding: 12px 14px;
  display: flex;
  flex-direction: column;
  gap: 6px;
}
.faq-a strong { font-size: 13px; color: var(--primary); }
.faq-a p { margin: 0; font-size: 14.5px; line-height: 1.85; color: var(--text-2); white-space: pre-line; }
</style>
