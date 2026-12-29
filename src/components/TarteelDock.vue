<script setup>
import { ref } from 'vue'
import { toArDigits } from '@/utils/format'
import { useReaderStore } from '@/stores/reader'

const props = defineProps({
  tarteel: { type: Object, required: true },
  currentPage: { type: Number, required: true },
})

const emit = defineEmits(['play-ayah-key', 'next-page', 'jump-page'])

const reader = useReaderStore()
const reportTab = ref('current') // 'current' | 'history'

function formatSessionDate(ms) {
  if (!ms) return ''
  try {
    return new Intl.DateTimeFormat('ar-EG', { month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit' }).format(new Date(ms))
  } catch {
    return ''
  }
}

function promptCloudSync() {
  reader.promptAuth(() => {
    props.tarteel.syncSessionsWithCloud()
  }, 'login', {
    icon: 'ti-cloud-upload',
    title: 'مزامنة سجل التسميع والأخطاء',
    subtitle: 'سجّل الدخول لحفظ جلسات التسميع والأخطاء المتكررة ومراجعتها من أي جهاز.',
  })
}
</script>

<template>
  <!-- شريط التحكم في التسميع والحفظ (ترتيل) -->
  <section
    class="tarteel-dock"
    :class="{ listening: tarteel.isListening.value, flash: tarteel.mistakeFlash.value }"
    aria-label="أدوات التسميع والحفظ"
  >
    <div class="td-top">
      <button
        type="button"
        class="td-mic-btn"
        :class="{ active: tarteel.isListening.value }"
        @click="tarteel.toggleListening()"
      >
        <span class="td-mic-ring" :style="{ '--lvl': (tarteel.micLevel.value || 0) / 100 }">
          <i class="ti" :class="tarteel.isListening.value ? 'ti-player-stop-filled' : 'ti-microphone'"></i>
        </span>
        <span class="td-mic-txt">
          <strong>{{ tarteel.isListening.value ? 'إيقاف التسميع' : 'ابدأ التسميع' }}</strong>
          <small v-if="tarteel.isListening.value && tarteel.isProcessing.value">جاري التحليل بترتيل AI...</small>
          <small v-else-if="tarteel.isListening.value">تفضّل بالقراءة الآن...</small>
          <small v-else>{{ tarteel.engine.value === 'tarteel' ? 'نموذج ترتيل القرآني AI' : 'التعرف الصوتي الفوري' }}</small>
        </span>
      </button>

      <!-- مؤشرات فورية -->
      <div class="td-stats">
        <span class="td-stat ok" title="نسبة الدقة">
          <i class="ti ti-circle-check"></i>
          {{ toArDigits(tarteel.accuracyPercent.value) }}٪
        </span>
        <span class="td-stat err" :class="{ zero: tarteel.totalMistakes.value === 0 }" title="عدد الأخطاء">
          <i class="ti ti-alert-circle"></i>
          {{ toArDigits(tarteel.totalMistakes.value) }}
        </span>
        <span class="td-stat prog" title="التقدم في الصفحة">
          {{ toArDigits(tarteel.progressPercent.value) }}٪
        </span>
      </div>

      <button
        type="button"
        class="td-close-btn"
        title="إنهاء وضع التسميع"
        aria-label="إنهاء وضع التسميع"
        @click="tarteel.toggleMode()"
      >
        <i class="ti ti-x"></i>
      </button>
    </div>

    <!-- شريط التقدم الرفيع -->
    <div class="td-bar-track" aria-hidden="true">
      <div class="td-bar-fill" :style="{ width: tarteel.progressPercent.value + '%' }"></div>
    </div>

    <!-- شريط تحميل نموذج ترتيل القرآني (أول مرة فقط — يُحفظ في الكاش) -->
    <div v-if="tarteel.engine.value === 'tarteel' && tarteel.modelStatus.value === 'loading'" class="td-model-dl">
      <div class="td-dl-row">
        <span>
          <i class="ti ti-brain"></i>
          جاري تجهيز نموذج ترتيل القرآني (يُحمّل مرة واحدة فقط ويُحفظ للعمل بدون إنترنت)...
        </span>
        <strong>{{ toArDigits(tarteel.modelProgress.value) }}٪</strong>
      </div>
      <div class="td-dl-track">
        <div class="td-dl-fill" :style="{ width: tarteel.modelProgress.value + '%' }"></div>
      </div>
    </div>

    <!-- رسالة خطأ إن وجدت -->
    <div v-if="tarteel.errorMsg.value" class="td-error" role="alert">
      <i class="ti ti-alert-triangle"></i>
      <span>{{ tarteel.errorMsg.value }}</span>
    </div>

    <!-- صف الإعدادات السريعة: المحرك + وضع الإخفاء + أدوات التلميح -->
    <div class="td-controls">
      <!-- اختيار المحرك -->
      <div class="td-seg" role="group" aria-label="محرك الصوت">
        <button
          type="button"
          :class="{ on: tarteel.engine.value === 'tarteel' }"
          title="نموذج ترتيل القرآني المفتوح المصدر (tarteel-ai/whisper-base-ar-quran) يعمل محليًا في متصفحك"
          @click="tarteel.engine.value = 'tarteel'"
        >
          <i class="ti ti-sparkles"></i>
          <span>ترتيل AI</span>
          <em v-if="tarteel.modelStatus.value === 'ready'" class="td-dot-ready" title="النموذج جاهز"></em>
        </button>
        <button
          type="button"
          :class="{ on: tarteel.engine.value === 'webspeech' }"
          :disabled="!tarteel.hasWebSpeech"
          title="التعرف الصوتي الفوري المدمج في المتصفح (سريع بدون تحميل)"
          @click="tarteel.engine.value = 'webspeech'"
        >
          <i class="ti ti-bolt"></i>
          <span>فوري</span>
        </button>
      </div>

      <!-- وضع إخفاء الآيات -->
      <div class="td-seg" role="group" aria-label="وضع إخفاء الآيات">
        <button type="button" :class="{ on: tarteel.hideMode.value === 'all' }" @click="tarteel.hideMode.value = 'all'">
          إخفاء الكل
        </button>
        <button type="button" :class="{ on: tarteel.hideMode.value === 'first-word' }" @click="tarteel.hideMode.value = 'first-word'">
          أول كلمة
        </button>
        <button type="button" :class="{ on: tarteel.hideMode.value === 'follow' }" @click="tarteel.hideMode.value = 'follow'">
          متابعة
        </button>
      </div>

      <!-- أدوات التسميع السريعة -->
      <div class="td-actions">
        <button type="button" class="td-act-btn" title="كشف الكلمة التالية" @click="tarteel.peekNextWord()">
          <i class="ti ti-eye"></i>
          <span>تلميح كلمة</span>
        </button>
        <button type="button" class="td-act-btn" title="كشف الآية الحالية" @click="tarteel.peekNextAyah()">
          <i class="ti ti-bulb"></i>
          <span>تلميح آية</span>
        </button>
        <button type="button" class="td-act-btn" title="إعادة التسميع من أول الصفحة" @click="tarteel.resetSession()">
          <i class="ti ti-refresh"></i>
          <span class="hide-sm">إعادة</span>
        </button>
        <button type="button" class="td-act-btn primary" title="عرض تقرير الدقة والأخطاء" @click="tarteel.openReport()">
          <i class="ti ti-chart-bar"></i>
          <span>التقرير</span>
        </button>
      </div>
    </div>

    <!-- شريط ما التقطه المحرك لحظيًا -->
    <div v-if="tarteel.lastHeard.value" class="td-heard">
      <i class="ti ti-wave-sine"></i>
      <span class="td-heard-lbl">آخر ما سُمِع:</span>
      <span class="td-heard-txt">{{ tarteel.lastHeard.value }}</span>
    </div>
  </section>

  <!-- نافذة تقرير التسميع والأخطاء -->
  <Transition name="fade">
    <div v-if="tarteel.showReport.value" class="tr-backdrop" @click="tarteel.showReport.value = false"></div>
  </Transition>
  <Transition name="slide-up">
    <aside v-if="tarteel.showReport.value" class="tr-modal" role="dialog" aria-label="تقرير التسميع والحفظ">
      <div class="tr-head">
        <div>
          <strong>تقرير التسميع — صفحة {{ toArDigits(currentPage) }}</strong>
          <small>
            {{ tarteel.isComplete.value ? 'أحسنت! أتممت تسميع الصفحة' : 'ملخص جلسة التسميع والسجل السحابي' }}
          </small>
        </div>
        <button type="button" class="td-close-btn" aria-label="إغلاق" @click="tarteel.showReport.value = false">
          <i class="ti ti-x"></i>
        </button>
      </div>

      <div class="tr-tabs">
        <button type="button" :class="{ on: reportTab === 'current' }" @click="reportTab = 'current'">
          <i class="ti ti-chart-bar"></i> الجلسة الحالية
        </button>
        <button type="button" :class="{ on: reportTab === 'history' }" @click="reportTab = 'history'">
          <i class="ti ti-history"></i> سجل الحفظ ({{ toArDigits(tarteel.recentSessions.value.length) }})
        </button>
      </div>

      <div v-if="reportTab === 'current'" class="tr-body">
        <!-- بطاقة النتيجة الرئيسية -->
        <div class="tr-score-hero">
          <div class="tr-ring" :style="{ '--p': tarteel.accuracyPercent.value + '%' }">
            <span>{{ toArDigits(tarteel.accuracyPercent.value) }}٪</span>
          </div>
          <div class="tr-kpis">
            <div class="tr-kpi">
              <strong class="ok">{{ toArDigits(tarteel.correctCount.value) }}</strong>
              <small>كلمة صحيحة</small>
            </div>
            <div class="tr-kpi">
              <strong class="err">{{ toArDigits(tarteel.totalMistakes.value) }}</strong>
              <small>أخطاء</small>
            </div>
            <div class="tr-kpi">
              <strong class="warn">{{ toArDigits(tarteel.peekCount.value) }}</strong>
              <small>تلميحات</small>
            </div>
            <div class="tr-kpi">
              <strong>{{ toArDigits(tarteel.progressPercent.value) }}٪</strong>
              <small>من الصفحة</small>
            </div>
          </div>
        </div>

        <!-- قائمة الأخطاء للمراجعة -->
        <div class="tr-sec">
          <h3>
            <i class="ti ti-list-check"></i>
            مراجعة الأخطاء ({{ toArDigits(tarteel.mistakes.value.length) }})
          </h3>

          <div v-if="!tarteel.mistakes.value.length" class="tr-empty">
            <i class="ti ti-sparkles"></i>
            ما شاء الله! لا توجد أخطاء مسجلة في هذه الجلسة.
          </div>

          <div v-else class="tr-mistakes">
            <div v-for="m in tarteel.mistakes.value" :key="m.id" class="tr-mistake-row">
              <div class="tr-m-info">
                <span class="tr-m-badge" :class="m.type">
                  {{ m.type === 'missed' ? 'كلمة ساقطة' : 'نطق مختلف' }}
                </span>
                <strong>{{ m.surahName }} — آية {{ toArDigits(m.numberInSurah) }}</strong>
                <div class="tr-m-words">
                  <span>الصواب: <b class="q-word">{{ m.expected }}</b></span>
                  <span v-if="m.heard" class="heard">· سُمِع: {{ m.heard }}</span>
                </div>
              </div>
              <button
                type="button"
                class="tr-play-btn"
                title="استمع للآية بصوت القارئ"
                @click="emit('play-ayah-key', m.ayahKey)"
              >
                <i class="ti ti-volume"></i>
                استماع
              </button>
            </div>
          </div>
        </div>

        <!-- أزرار الإجراء -->
        <div class="tr-foot">
          <button type="button" class="tr-btn" @click="tarteel.resetSession()">
            <i class="ti ti-refresh"></i>
            إعادة تسميع الصفحة
          </button>
          <button
            v-if="currentPage < 604"
            type="button"
            class="tr-btn primary"
            @click="tarteel.showReport.value = false; emit('next-page')"
          >
            الصفحة التالية
            <i class="ti ti-chevron-left"></i>
          </button>
        </div>
      </div>

      <!-- تبويب سجل الحفظ السحابي والأخطاء المتكررة -->
      <div v-else class="tr-body">
        <div class="tr-cloud-bar" :class="{ synced: reader.isLoggedIn }">
          <template v-if="reader.isLoggedIn">
            <i class="ti ti-cloud-check"></i>
            <span>
              {{ tarteel.syncingCloud.value ? 'جاري المزامنة مع حسابك...' : 'متزامن سحابيًا مع حسابك في بصائر' }}
            </span>
          </template>
          <template v-else>
            <i class="ti ti-cloud-off"></i>
            <span>السجل محفوظ على هذا الجهاز فقط</span>
            <button type="button" class="tr-sync-btn" @click="promptCloudSync">
              تسجيل للمزامنة
            </button>
          </template>
        </div>

        <!-- أكثر الأخطاء تكرارًا -->
        <div v-if="tarteel.repeatedMistakes.value.length" class="tr-sec">
          <h3>
            <i class="ti ti-repeat"></i>
            كلمات تحتاج مراجعة ({{ toArDigits(tarteel.repeatedMistakes.value.length) }})
          </h3>
          <div class="tr-mistakes">
            <div v-for="rm in tarteel.repeatedMistakes.value.slice(0, 8)" :key="rm.key" class="tr-mistake-row">
              <div class="tr-m-info">
                <strong>{{ rm.surahName }} — آية {{ toArDigits(rm.numberInSurah) }}</strong>
                <div class="tr-m-words">
                  <b class="q-word">{{ rm.expected }}</b>
                  <span class="heard">· تكرر {{ toArDigits(rm.count) }} مرة</span>
                </div>
              </div>
              <button
                type="button"
                class="tr-play-btn"
                @click="tarteel.showReport.value = false; emit('jump-page', rm.page, rm.ayahKey)"
              >
                ص {{ toArDigits(rm.page) }}
              </button>
            </div>
          </div>
        </div>

        <!-- جلسات التسميع السابقة -->
        <div class="tr-sec">
          <h3>
            <i class="ti ti-calendar-stats"></i>
            الجلسات السابقة ({{ toArDigits(tarteel.recentSessions.value.length) }})
          </h3>
          <div v-if="!tarteel.recentSessions.value.length" class="tr-empty">
            لا توجد جلسات محفوظة بعد — أتمم تسميع صفحة لتُحفظ تلقائيًا هنا.
          </div>
          <div v-else class="tr-mistakes">
            <div v-for="s in tarteel.recentSessions.value" :key="s.id" class="tr-mistake-row">
              <div class="tr-m-info">
                <strong>صفحة {{ toArDigits(s.page) }} <template v-if="s.surahName">· {{ s.surahName }}</template></strong>
                <div class="tr-m-words">
                  <span>الدقة <b>{{ toArDigits(s.accuracy) }}٪</b></span>
                  <span> · أخطاء {{ toArDigits(s.mistakes) }}</span>
                  <span v-if="s.at"> · {{ formatSessionDate(s.at) }}</span>
                </div>
              </div>
              <div class="tr-row-acts">
                <button
                  type="button"
                  class="tr-play-btn"
                  @click="tarteel.showReport.value = false; emit('jump-page', s.page)"
                >
                  مراجعة
                </button>
                <button
                  type="button"
                  class="td-close-btn"
                  aria-label="حذف الجلسة"
                  @click="tarteel.deleteSession(s.id)"
                >
                  <i class="ti ti-trash"></i>
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </aside>
  </Transition>
</template>

<style scoped>
.tarteel-dock {
  max-width: 820px;
  width: 100%;
  margin: 0 auto;
  padding: 12px 14px;
  border-radius: var(--radius);
  background: var(--card);
  border: 1px solid var(--border);
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  gap: 10px;
  transition: border-color 0.2s ease, box-shadow 0.2s ease;
}
.tarteel-dock.listening {
  border-color: var(--primary);
  box-shadow: 0 0 0 3px color-mix(in srgb, var(--primary) 16%, transparent);
}
.tarteel-dock.flash {
  border-color: #d9534f;
  box-shadow: 0 0 0 3px rgba(217, 83, 79, 0.22);
}

.td-top {
  display: flex;
  align-items: center;
  gap: 10px;
  flex-wrap: wrap;
}
.td-mic-btn {
  display: inline-flex;
  align-items: center;
  gap: 10px;
  padding: 6px 14px 6px 16px;
  border-radius: 999px;
  background: var(--primary);
  color: var(--on-primary);
  flex: 1;
  min-width: 200px;
  text-align: right;
  transition: transform 0.15s ease, background 0.15s ease;
}
.td-mic-btn:hover { filter: brightness(1.06); }
.td-mic-btn.active {
  background: #b91c1c;
  color: #fff;
}
.td-mic-ring {
  width: 38px;
  height: 38px;
  border-radius: 50%;
  background: rgba(255, 255, 255, 0.18);
  display: grid;
  place-items: center;
  font-size: 20px;
  flex-shrink: 0;
  box-shadow: 0 0 0 calc(var(--lvl, 0) * 10px) rgba(255, 255, 255, 0.22);
  transition: box-shadow 0.08s linear;
}
.td-mic-txt {
  display: flex;
  flex-direction: column;
  line-height: 1.25;
}
.td-mic-txt strong { font-size: 14.5px; }
.td-mic-txt small { font-size: 11.5px; opacity: 0.88; }

.td-stats {
  display: inline-flex;
  align-items: center;
  gap: 6px;
}
.td-stat {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  height: 34px;
  padding: 0 10px;
  border-radius: 999px;
  font-size: 13px;
  font-weight: 700;
  background: var(--surface);
  color: var(--text);
  border: 1px solid var(--border);
}
.td-stat.ok { color: #15803d; border-color: rgba(21, 128, 61, 0.25); background: rgba(21, 128, 61, 0.08); }
.td-stat.err { color: #b91c1c; border-color: rgba(185, 28, 28, 0.25); background: rgba(185, 28, 28, 0.08); }
.td-stat.err.zero { color: var(--text-3); border-color: var(--border); background: var(--surface); }
.td-stat.prog { color: var(--primary); }

.td-close-btn {
  width: 34px;
  height: 34px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  background: var(--surface);
  color: var(--text-2);
  flex-shrink: 0;
}
.td-close-btn:hover { background: var(--surface-2); color: var(--text); }

.td-bar-track {
  height: 4px;
  border-radius: 999px;
  background: var(--surface-2, rgba(128, 128, 128, 0.16));
  overflow: hidden;
}
.td-bar-fill {
  height: 100%;
  border-radius: 999px;
  background: var(--primary);
  transition: width 0.25s ease;
}

.td-model-dl {
  background: var(--primary-soft);
  border: 1px solid color-mix(in srgb, var(--primary) 26%, transparent);
  border-radius: 12px;
  padding: 9px 12px;
  display: flex;
  flex-direction: column;
  gap: 6px;
  font-size: 12.5px;
  color: var(--primary);
}
.td-dl-row { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
.td-dl-row span { display: inline-flex; align-items: center; gap: 6px; }
.td-dl-track { height: 6px; border-radius: 999px; background: rgba(0, 0, 0, 0.08); overflow: hidden; }
.td-dl-fill { height: 100%; background: var(--primary); transition: width 0.2s ease; }

.td-error {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 8px 12px;
  border-radius: 10px;
  background: rgba(185, 28, 28, 0.09);
  border: 1px solid rgba(185, 28, 28, 0.24);
  color: #b91c1c;
  font-size: 13px;
}

.td-controls {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
  flex-wrap: wrap;
}
.td-seg {
  display: inline-flex;
  align-items: center;
  gap: 2px;
  padding: 3px;
  border-radius: 10px;
  background: var(--surface);
  border: 1px solid var(--border);
}
.td-seg button {
  display: inline-flex;
  align-items: center;
  gap: 4px;
  height: 30px;
  padding: 0 10px;
  border-radius: 8px;
  font-size: 12.5px;
  font-weight: 600;
  color: var(--text-2);
}
.td-seg button.on {
  background: var(--primary);
  color: var(--on-primary);
}
.td-seg button:disabled { opacity: 0.4; cursor: not-allowed; }
.td-dot-ready {
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: #22c55e;
  display: inline-block;
}

.td-actions {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  flex-wrap: wrap;
}
.td-act-btn {
  display: inline-flex;
  align-items: center;
  gap: 5px;
  height: 32px;
  padding: 0 10px;
  border-radius: 9px;
  background: var(--surface);
  border: 1px solid var(--border);
  color: var(--text-2);
  font-size: 12.5px;
  font-weight: 600;
}
.td-act-btn:hover { border-color: var(--primary); color: var(--primary); }
.td-act-btn.primary { background: var(--primary-soft); color: var(--primary); border-color: color-mix(in srgb, var(--primary) 30%, transparent); }

.td-heard {
  display: flex;
  align-items: center;
  gap: 6px;
  padding: 6px 10px;
  border-radius: 9px;
  background: var(--surface);
  font-size: 12.5px;
  color: var(--text-2);
  overflow: hidden;
}
.td-heard .ti { color: var(--primary); flex-shrink: 0; }
.td-heard-lbl { color: var(--text-3); flex-shrink: 0; }
.td-heard-txt { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; font-weight: 600; color: var(--text); }

/* نافذة التقرير */
.tr-backdrop { position: fixed; inset: 0; background: rgba(0, 0, 0, 0.45); backdrop-filter: blur(3px); z-index: 55; }
.tr-modal {
  position: fixed; inset-inline: 0; bottom: 0; z-index: 60;
  max-width: 580px; width: 100%; margin: 0 auto;
  max-height: 85vh; background: var(--card); border-radius: 22px 22px 0 0;
  border-top: 1px solid var(--border); box-shadow: 0 -14px 40px rgba(0, 0, 0, 0.22);
  display: flex; flex-direction: column; overflow: hidden;
}
.tr-head {
  display: flex; align-items: center; justify-content: space-between;
  padding: 16px 20px; border-bottom: 1px solid var(--border);
}
.tr-head strong { display: block; font-size: 16px; }
.tr-head small { color: var(--text-3); font-size: 12.5px; }
.tr-body {
  padding: 16px 20px calc(24px + env(safe-area-inset-bottom));
  overflow-y: auto; display: flex; flex-direction: column; gap: 16px;
}
.tr-score-hero {
  display: flex; align-items: center; gap: 16px; flex-wrap: wrap;
  padding: 14px; border-radius: 16px; background: var(--surface); border: 1px solid var(--border);
}
.tr-ring {
  width: 78px; height: 78px; border-radius: 50%; flex-shrink: 0;
  background: conic-gradient(var(--primary) var(--p, 0%), rgba(128, 128, 128, 0.18) 0);
  display: grid; place-items: center;
}
.tr-ring span {
  width: 62px; height: 62px; border-radius: 50%; background: var(--card);
  display: grid; place-items: center; font-size: 18px; font-weight: 800; color: var(--primary);
}
.tr-kpis {
  display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; flex: 1; min-width: 220px;
}
.tr-kpi {
  text-align: center; padding: 8px 6px; border-radius: 12px; background: var(--card); border: 1px solid var(--border);
}
.tr-kpi strong { display: block; font-size: 18px; }
.tr-kpi strong.ok { color: #15803d; }
.tr-kpi strong.err { color: #b91c1c; }
.tr-kpi strong.warn { color: #b45309; }
.tr-kpi small { font-size: 11.5px; color: var(--text-3); }

.tr-sec h3 {
  display: flex; align-items: center; gap: 6px; font-size: 14.5px; margin: 0 0 10px;
}
.tr-empty {
  padding: 18px; border-radius: 14px; text-align: center;
  background: rgba(21, 128, 61, 0.08); color: #15803d; font-weight: 600; font-size: 14px;
  display: flex; align-items: center; justify-content: center; gap: 8px;
}
.tr-mistakes { display: flex; flex-direction: column; gap: 8px; max-height: 36vh; overflow-y: auto; }
.tr-mistake-row {
  display: flex; align-items: center; justify-content: space-between; gap: 10px;
  padding: 10px 12px; border-radius: 12px; background: var(--surface); border: 1px solid var(--border);
}
.tr-m-info { display: flex; flex-direction: column; gap: 3px; min-width: 0; }
.tr-m-info strong { font-size: 13.5px; }
.tr-m-badge {
  display: inline-block; align-self: flex-start;
  font-size: 11px; font-weight: 700; padding: 2px 8px; border-radius: 999px;
}
.tr-m-badge.missed { background: rgba(180, 83, 9, 0.14); color: #b45309; }
.tr-m-badge.wrong { background: rgba(185, 28, 28, 0.14); color: #b91c1c; }
.tr-m-words { font-size: 13px; color: var(--text-2); }
.tr-m-words .q-word { font-family: 'UthmanicHafs', serif; font-size: 18px; color: var(--text); }
.tr-m-words .heard { color: #b91c1c; margin-inline-start: 4px; }
.tr-play-btn {
  display: inline-flex; align-items: center; gap: 5px;
  height: 34px; padding: 0 12px; border-radius: 999px; flex-shrink: 0;
  background: var(--primary-soft); color: var(--primary); font-size: 12.5px; font-weight: 600;
}
.tr-play-btn:hover { background: var(--primary); color: var(--on-primary); }

.tr-foot { display: flex; gap: 8px; justify-content: flex-end; }
.tr-btn {
  display: inline-flex; align-items: center; gap: 6px;
  height: 40px; padding: 0 16px; border-radius: 12px;
  background: var(--surface); border: 1px solid var(--border); color: var(--text); font-size: 13.5px; font-weight: 600;
}
.tr-btn.primary { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }

.tr-tabs {
  display: grid; grid-template-columns: 1fr 1fr; gap: 6px;
  padding: 10px 20px 0;
}
.tr-tabs button {
  display: inline-flex; align-items: center; justify-content: center; gap: 6px;
  height: 36px; border-radius: 10px; background: var(--surface); color: var(--text-2);
  font-size: 13px; font-weight: 600; border: 1px solid var(--border);
}
.tr-tabs button.on { background: var(--primary); border-color: var(--primary); color: var(--on-primary); }

.tr-cloud-bar {
  display: flex; align-items: center; gap: 8px; flex-wrap: wrap;
  padding: 10px 12px; border-radius: 12px;
  background: var(--surface); border: 1px solid var(--border);
  font-size: 13px; color: var(--text-2);
}
.tr-cloud-bar.synced {
  background: rgba(21, 128, 61, 0.08);
  border-color: rgba(21, 128, 61, 0.25);
  color: #15803d;
}
.tr-sync-btn {
  margin-inline-start: auto;
  height: 30px; padding: 0 12px; border-radius: 999px;
  background: var(--primary); color: var(--on-primary); font-size: 12px; font-weight: 600;
}
.tr-row-acts { display: inline-flex; align-items: center; gap: 6px; flex-shrink: 0; }

@media (max-width: 640px) {
  .hide-sm { display: none; }
  .tr-kpis { grid-template-columns: repeat(2, 1fr); }
}
</style>
