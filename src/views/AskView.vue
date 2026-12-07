<script setup>
import { ref, computed } from 'vue'
import { api } from '@/api'
import { useSiteStore } from '@/stores/site'

const store = useSiteStore()
const topics = computed(() => store.topics)

const kind = ref('question')
const name = ref('')
const topic = ref('')
const body = ref('')
const sending = ref(false)
const sentMsg = ref('')
const errMsg = ref('')

async function submit() {
  if (sending.value) return
  errMsg.value = ''
  sentMsg.value = ''
  if (body.value.trim().length < 10) {
    errMsg.value = 'اكتب سؤالك أو اقتراحك بوضوح (١٠ أحرف على الأقل).'
    return
  }
  sending.value = true
  try {
    const res = await api.submitQuestion({
      kind: kind.value,
      name: name.value.trim() || null,
      topic: topic.value || null,
      body: body.value.trim(),
    })
    sentMsg.value = res?.message || 'تم استلام رسالتك بنجاح.'
    name.value = ''
    topic.value = ''
    body.value = ''
  } catch (e) {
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
      <p>أرسل استفسارك العلمي أو اقترح موضوعًا لدرس أو خاطرة قادمة — تُراجَع الرسائل بعناية ويُجاب عن أبرزها ضمن محتوى المنصة.</p>
    </header>

    <div v-if="sentMsg" class="alert ok" role="status">
      <i class="ti ti-circle-check" aria-hidden="true"></i>
      <span>{{ sentMsg }}</span>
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

      <div class="row-2">
        <label class="field">
          <span>الاسم (اختياري)</span>
          <input v-model="name" type="text" maxlength="100" placeholder="يمكنك تركه فارغًا" />
        </label>

        <label class="field">
          <span>الموضوع (اختياري)</span>
          <select v-model="topic">
            <option value="">— اختر الموضوع —</option>
            <option v-for="t in topics" :key="t.slug" :value="t.slug">{{ t.name }}</option>
          </select>
        </label>
      </div>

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
        <span class="hint">لا يتطلب تسجيل دخول · خصوصيتك محفوظة</span>
        <button type="submit" class="btn-submit" :disabled="sending">
          <i class="ti ti-send" aria-hidden="true"></i>
          {{ sending ? 'جاري الإرسال...' : 'إرسال الرسالة' }}
        </button>
      </div>
    </form>
  </div>
</template>

<style scoped>
.ask-page { max-width: 760px; gap: 20px; }
.alert {
  display: flex; align-items: center; gap: 10px;
  padding: 14px 16px; border-radius: 14px; font-size: 14.5px;
}
.alert.ok { background: var(--primary-soft); color: var(--primary); }
.alert.err { background: var(--danger-bg); color: var(--danger-text); }

.ask-card {
  background: var(--card); border: 1px solid var(--border);
  border-radius: 20px; padding: 24px; box-shadow: var(--shadow-sm);
  display: flex; flex-direction: column; gap: 18px;
}
.kind-row { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
.kind-row button {
  display: flex; align-items: center; justify-content: center; gap: 8px;
  padding: 12px 14px; border-radius: 14px;
  background: var(--surface); border: 1px solid var(--border);
  font-size: 14.5px; font-weight: 500; color: var(--text-2);
}
.kind-row button.on { background: var(--primary-soft); border-color: var(--primary); color: var(--primary); font-weight: 700; }

.row-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 14px; }
.field { display: flex; flex-direction: column; gap: 6px; }
.field span { font-size: 13.5px; font-weight: 600; color: var(--text-2); }
.field input, .field select, .field textarea {
  width: 100%; padding: 11px 14px; border-radius: 12px;
  background: var(--surface); border: 1px solid var(--border);
  color: var(--text); font: inherit; font-size: 14.5px; outline: none;
}
.field input:focus, .field select:focus, .field textarea:focus {
  border-color: var(--primary); background: var(--bg);
}
.field textarea { resize: vertical; line-height: 1.8; }

.ask-foot { display: flex; align-items: center; justify-content: space-between; flex-wrap: wrap; gap: 12px; }
.hint { font-size: 13px; color: var(--text-3); }
.btn-submit {
  display: inline-flex; align-items: center; gap: 8px;
  height: 44px; padding: 0 24px; border-radius: 999px;
  background: var(--primary); color: var(--on-primary);
  font-size: 15px; font-weight: 600;
}
.btn-submit:hover { background: var(--primary-hover); }
.btn-submit:disabled { opacity: 0.65; cursor: wait; }

@media (max-width: 600px) {
  .row-2, .kind-row { grid-template-columns: 1fr; }
  .ask-card { padding: 18px; }
}
</style>
