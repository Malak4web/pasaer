<script setup>
import { ref, watch } from 'vue'
import { useReaderStore } from '@/stores/reader'
import { useStudyNotesStore } from '@/stores/studyNotes'

const reader = useReaderStore()
const studyNotes = useStudyNotesStore()

const name = ref('')
const phone = ref('')
const password = ref('')
const showPass = ref(false)
const busy = ref(false)
const error = ref('')

watch(() => reader.authModalOpen, (open) => {
  if (open) {
    error.value = ''
    busy.value = false
  }
})

watch(() => reader.authTab, () => {
  error.value = ''
})

async function submit() {
  if (busy.value) return
  error.value = ''
  busy.value = true
  try {
    if (reader.authTab === 'register') {
      await reader.register(
        { name: name.value.trim(), phone: phone.value.trim(), password: password.value },
        (cloudNotes) => studyNotes.mergeLocalToCloud(cloudNotes)
      )
    } else {
      await reader.login(
        { phone: phone.value.trim(), password: password.value },
        (cloudNotes) => studyNotes.mergeLocalToCloud(cloudNotes)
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
</script>

<template>
  <Teleport to="body">
    <Transition name="ra-fade">
      <div
        v-if="reader.authModalOpen"
        class="ra-backdrop"
        role="dialog"
        aria-modal="true"
        aria-label="حساب طالب العلم"
        @click.self="reader.closeAuth()"
      >
        <div class="ra-card">
          <button type="button" class="ra-close" aria-label="إغلاق" @click="reader.closeAuth()">
            <i class="ti ti-x"></i>
          </button>

          <div class="ra-head">
            <span class="ra-ico"><i class="ti" :class="reader.authPromptMeta.icon || 'ti-user-circle'"></i></span>
            <h2>{{ reader.authPromptMeta.title || 'حسابك الشخصي في بصائر' }}</h2>
            <p>{{ reader.authPromptMeta.subtitle }}</p>
          </div>

          <div class="ra-seg" role="tablist">
            <button type="button" :class="{ on: reader.authTab === 'register' }" @click="reader.authTab = 'register'">
              حساب جديد
            </button>
            <button type="button" :class="{ on: reader.authTab === 'login' }" @click="reader.authTab = 'login'">
              تسجيل الدخول
            </button>
          </div>

          <div v-if="error" class="ra-err" role="alert">
            <i class="ti ti-alert-circle"></i>
            <span>{{ error }}</span>
          </div>

          <form class="ra-form" @submit.prevent="submit">
            <label v-if="reader.authTab === 'register'" class="ra-field">
              <span>الاسم</span>
              <div class="ra-input-wrap">
                <i class="ti ti-user"></i>
                <input v-model="name" type="text" required minlength="2" maxlength="120" placeholder="مثال: أحمد محمد" autocomplete="name" />
              </div>
            </label>

            <label class="ra-field">
              <span>رقم الموبايل</span>
              <div class="ra-input-wrap">
                <i class="ti ti-phone"></i>
                <input v-model="phone" type="tel" dir="ltr" required minlength="8" maxlength="20" placeholder="01012345678" autocomplete="tel" />
              </div>
            </label>

            <label class="ra-field">
              <span>كلمة المرور</span>
              <div class="ra-input-wrap">
                <i class="ti ti-lock"></i>
                <input
                  v-model="password"
                  :type="showPass ? 'text' : 'password'"
                  required
                  minlength="6"
                  maxlength="100"
                  placeholder="٦ أحرف أو أرقام على الأقل"
                  :autocomplete="reader.authTab === 'register' ? 'new-password' : 'current-password'"
                />
                <button type="button" class="ra-eye" :aria-label="showPass ? 'إخفاء' : 'إظهار'" @click="showPass = !showPass">
                  <i class="ti" :class="showPass ? 'ti-eye-off' : 'ti-eye'"></i>
                </button>
              </div>
            </label>

            <button type="submit" class="ra-submit" :disabled="busy">
              <i class="ti" :class="reader.authTab === 'register' ? 'ti-user-plus' : 'ti-login'"></i>
              <span>
                {{ busy ? 'جاري التنفيذ...' : (reader.authTab === 'register' ? 'إنشاء الحساب والمتابعة' : 'تسجيل الدخول والمتابعة') }}
              </span>
            </button>
          </form>
        </div>
      </div>
    </Transition>
  </Teleport>
</template>

<style scoped>
.ra-backdrop {
  position: fixed;
  inset: 0;
  z-index: 1200;
  background: rgba(11, 17, 15, 0.56);
  backdrop-filter: blur(8px);
  -webkit-backdrop-filter: blur(8px);
  display: grid;
  place-items: center;
  padding: 18px;
}

.ra-card {
  position: relative;
  width: min(420px, 100%);
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 24px;
  padding: 24px 22px 22px;
  box-shadow: var(--shadow-float, 0 20px 60px rgba(0, 0, 0, 0.28));
  display: flex;
  flex-direction: column;
  gap: 16px;
}

.ra-close {
  position: absolute;
  top: 14px;
  inset-inline-end: 14px;
  width: 34px;
  height: 34px;
  border-radius: 50%;
  background: var(--surface);
  color: var(--text-2);
  display: grid;
  place-items: center;
  font-size: 18px;
}

.ra-head {
  display: flex;
  flex-direction: column;
  align-items: center;
  text-align: center;
  gap: 6px;
}
.ra-ico {
  width: 52px;
  height: 52px;
  border-radius: 16px;
  background: linear-gradient(135deg, #1d5443, #26604f);
  color: #ffffff;
  display: grid;
  place-items: center;
  font-size: 26px;
  margin-bottom: 4px;
}
.ra-head h2 { font-size: 20px; margin: 0; color: var(--text); }
.ra-head p { font-size: 13.5px; color: var(--text-2); line-height: 1.65; margin: 0; max-width: 320px; }

.ra-seg {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 4px;
  padding: 4px;
  border-radius: 14px;
  background: var(--surface);
  border: 1px solid var(--border);
}
.ra-seg button {
  height: 38px;
  border-radius: 10px;
  font-size: 14px;
  font-weight: 700;
  color: var(--text-2);
  transition: background 0.16s ease, color 0.16s ease;
}
.ra-seg button.on {
  background: var(--card);
  color: var(--primary);
  box-shadow: var(--shadow-sm);
}

.ra-err {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 10px 12px;
  border-radius: 12px;
  background: var(--danger-bg);
  color: var(--danger-text);
  font-size: 13px;
  font-weight: 500;
}

.ra-form { display: flex; flex-direction: column; gap: 12px; }
.ra-field { display: flex; flex-direction: column; gap: 5px; }
.ra-field span { font-size: 13px; font-weight: 600; color: var(--text-2); }
.ra-input-wrap {
  display: flex;
  align-items: center;
  gap: 8px;
  height: 44px;
  padding: 0 12px;
  border-radius: 13px;
  background: var(--surface);
  border: 1px solid var(--border);
}
.ra-input-wrap:focus-within { border-color: var(--primary); background: var(--card); }
.ra-input-wrap .ti { font-size: 18px; color: var(--text-3); }
.ra-input-wrap input {
  flex: 1;
  min-width: 0;
  border: 0;
  background: none;
  outline: none;
  font-size: 14.5px;
  color: var(--text);
}
.ra-eye { color: var(--text-3); display: grid; place-items: center; padding: 4px; }

.ra-submit {
  margin-top: 4px;
  height: 46px;
  border-radius: 14px;
  background: var(--primary);
  color: var(--on-primary);
  font-size: 15px;
  font-weight: 700;
  display: inline-flex;
  align-items: center;
  justify-content: center;
  gap: 8px;
  box-shadow: 0 8px 22px rgba(38, 96, 79, 0.25);
}
.ra-submit:disabled { opacity: 0.6; }

.ra-fade-enter-active, .ra-fade-leave-active { transition: opacity 0.18s ease; }
.ra-fade-enter-active .ra-card, .ra-fade-leave-active .ra-card { transition: transform 0.22s cubic-bezier(0.22, 1, 0.36, 1), opacity 0.18s ease; }
.ra-fade-enter-from, .ra-fade-leave-to { opacity: 0; }
.ra-fade-enter-from .ra-card, .ra-fade-leave-to .ra-card { transform: translateY(14px) scale(0.97); opacity: 0; }
</style>
