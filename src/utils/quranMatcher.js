/**
 * محرك مطابقة التلاوة القرآنية للرسم العثماني (لـ وضع التسميع والحفظ — بصائر)
 * يتعامل مع الرسم العثماني (مجمع الملك فهد + روايات فواز) والألف الخنجرية وعلامات الوقف
 */

// علامات الوقف والسجدة والربع والحزب والزخارف القرآنية التي لا تُنطق ككلمات مستقلة
const QURAN_MARKS_RE = /[\u06D6-\u06ED\u06DE\u06E9\u0610-\u061A\u0640\u06DD\uFD3E\uFD3F\u0600-\u0605]/g
const TASHKEEL_RE = /[\u064B-\u065F\u0670]/g
const NON_AR_WORD_RE = /[^\u0621-\u064A\s]/g

// قاموس سريع لأشهر اختلافات الرسم العثماني عن الإملاء القياسي (الذي يخرجه محرك الصوت)
const UTHMANI_FIXES = [
  ['الصلوه', 'الصلاه'],
  ['الزكوه', 'الزكاه'],
  ['الحيوه', 'الحياه'],
  ['الغدوه', 'الغداه'],
  ['مشكوه', 'مشكاه'],
  ['النجوه', 'النجاه'],
  ['الربوا', 'الربا'],
  ['السموت', 'السماوات'],
  ['سموت', 'سماوات'],
  ['الرحمن', 'الرحمان'],
  ['ذلك', 'ذالك'],
  ['هذا', 'هاذا'],
  ['هذه', 'هاذه'],
  ['هولاء', 'هاولاء'],
  ['اولئك', 'اولائك'],
  ['اولايك', 'اولائك'],
  ['الشيطن', 'الشيطان'],
  ['شيطن', 'شيطان'],
  ['العلمين', 'العالمين'],
  ['علمين', 'عالمين'],
  ['الكتب', 'الكتاب'],
  ['كتب', 'كتاب'],
  ['ابرهيم', 'ابراهيم'],
  ['اسمعيل', 'اسماعيل'],
  ['اسحق', 'اسحاق'],
  ['سليمن', 'سليمان'],
  ['هرون', 'هارون'],
  ['قارون', 'قارون'],
  ['ملكه', 'ملائكه'],
  ['الملكه', 'الملائكه'],
  ['المليكه', 'الملائكه'],
  ['يايها', 'ياايها'],
  ['ياايها', 'ياايها'],
  ['لكنه', 'لاكنه'],
  ['لكن', 'لاكن'],
  ['اله', 'الاه'],
  ['الاله', 'الالاه'],
  ['سبحن', 'سبحان'],
  ['انسن', 'انسان'],
  ['الانسن', 'الانسان'],
  ['الصراط', 'السراط'],
  ['صرط', 'صراط'],
  ['الصرط', 'الصراط'],
  ['يؤمنون', 'يومنون'],
  ['مؤمنين', 'مومنين'],
  ['قرءان', 'قران'],
  ['القرءان', 'القران'],
  ['شيا', 'شيئا'],
  ['سياه', 'سيئه'],
]

const UTHMANI_MAP = new Map(UTHMANI_FIXES)

/**
 * تطبيع كلمة أو جملة قرآنية لمطابقة الصوت بالنص العثماني بدقة عالية
 */
export function normalizeQuranText(str) {
  let s = String(str || '')
    .replace(QURAN_MARKS_RE, '')
    .replace(TASHKEEL_RE, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/ء/g, '')
    .replace(NON_AR_WORD_RE, ' ')
    .replace(/\s+/g, ' ')
    .trim()

  if (!s) return ''
  return s
    .split(' ')
    .map((w) => UTHMANI_MAP.get(w) || w)
    .join(' ')
}

/**
 * تطبيع خفيف إضافي (يحذف الألفات الوسطى للتطابق بين الرسم العثماني والإملائي مثل العلمين/العالمين)
 */
function skeleton(word) {
  if (!word || word.length <= 2) return word
  return word[0] + word.slice(1).replace(/ا/g, '')
}

/**
 * مسافة ليفنشتاين بين كلمتين
 */
export function levenshtein(a, b) {
  if (a === b) return 0
  if (!a) return b.length
  if (!b) return a.length
  const m = a.length
  const n = b.length
  const dp = new Array(n + 1)
  for (let j = 0; j <= n; j++) dp[j] = j
  for (let i = 1; i <= m; i++) {
    let prev = dp[0]
    dp[0] = i
    for (let j = 1; j <= n; j++) {
      const tmp = dp[j]
      const cost = a[i - 1] === b[j - 1] ? 0 : 1
      dp[j] = Math.min(dp[j] + 1, dp[j - 1] + 1, prev + cost)
      prev = tmp
    }
  }
  return dp[n]
}

/**
 * درجة التشابه بين كلمة منطوقة وكلمة قرآنية متوقعة (0 إلى 1)
 */
export function wordSimilarity(spokenNorm, targetNorm) {
  if (!spokenNorm || !targetNorm) return 0
  if (spokenNorm === targetNorm) return 1

  const skS = skeleton(spokenNorm)
  const skT = skeleton(targetNorm)
  if (skS && skS === skT) return 0.94

  const maxLen = Math.max(spokenNorm.length, targetNorm.length)
  const dist = levenshtein(spokenNorm, targetNorm)
  const sim = 1 - dist / maxLen

  // مقارنة الهيكل الصامت (بدون ألفات مد)
  const skMax = Math.max(skS.length, skT.length)
  const skSim = skMax > 0 ? 1 - levenshtein(skS, skT) / skMax : 0

  return Math.max(sim, skSim * 0.92)
}

/**
 * هل الكلمة المنطوقة تطابق الكلمة المتوقعة؟
 */
export function isWordMatch(spokenNorm, targetNorm) {
  if (!spokenNorm || !targetNorm) return false
  if (spokenNorm === targetNorm) return true
  const minLen = Math.min(spokenNorm.length, targetNorm.length)
  const sim = wordSimilarity(spokenNorm, targetNorm)
  if (minLen <= 2) return sim >= 0.9
  if (minLen <= 4) return sim >= 0.72
  return sim >= 0.68
}

/**
 * تقطيع آيات الصفحة إلى قائمة كلمات مرقّمة جاهزة للتسميع
 * @param {Array} pageAyahs - آيات الصفحة من QuranView
 * @returns {Array<{id:string, idx:number, ayahKey:string, ayahWordIdx:number, surahNumber:number, surahName:string, numberInSurah:number, raw:string, norm:string, isMarkOnly:boolean}>}
 */
export function tokenizePageAyahs(pageAyahs) {
  const tokens = []
  let idx = 0

  for (const a of pageAyahs || []) {
    const rawParts = String(a.text || '').trim().split(/\s+/).filter(Boolean)
    let ayahWordIdx = 0
    for (const raw of rawParts) {
      const norm = normalizeQuranText(raw)
      const isMarkOnly = !norm
      tokens.push({
        id: `${a.key}:${ayahWordIdx}`,
        idx,
        ayahKey: a.key,
        ayahWordIdx,
        surahNumber: a.surahNumber,
        surahName: a.surahName,
        numberInSurah: a.numberInSurah,
        raw,
        norm,
        isMarkOnly,
      })
      idx += 1
      ayahWordIdx += 1
    }
  }
  return tokens
}

/**
 * مطابقة دفعة كلمات منطوقة مع مصفوفة كلمات الصفحة بدءًا من المؤشر الحالي
 * يدعم:
 * - التطابق المباشر (correct)
 * - دمج كلمتين في كلمة واحدة أو تقسيم كلمة في النطق (مثل "يا أيها" <-> "يأيها")
 * - تخطي كلمة أو اثنتين (missed)
 * - كشف الكلمة المغلوطة / المبدلة (wrong) عند الثبات على خطأ في النتائج النهائية
 */
export function alignSpokenWords({
  spokenText,
  tokens,
  cursor,
  statuses,
  isFinal = true,
  lookahead = 5,
}) {
  const clean = normalizeQuranText(spokenText)
  if (!clean) {
    return { nextCursor: cursor, matched: [], missed: [], mistakes: [] }
  }

  const spokenWords = clean.split(' ').filter(Boolean)
  let pos = cursor
  const matched = []
  const missed = []
  const mistakes = []

  // تخطي أي علامات وقف منفصلة لا تُنطق
  const advancePastMarks = () => {
    while (pos < tokens.length && tokens[pos].isMarkOnly) {
      matched.push(pos)
      pos += 1
    }
  }

  advancePastMarks()

  for (let i = 0; i < spokenWords.length && pos < tokens.length; i++) {
    advancePastMarks()
    if (pos >= tokens.length) break

    const sw = spokenWords[i]
    const target = tokens[pos]

    // 1. تطابق مباشر مع الكلمة الحالية
    if (isWordMatch(sw, target.norm)) {
      matched.push(pos)
      pos += 1
      advancePastMarks()
      continue
    }

    // 2. دمج كلمتين من النطق مع كلمة عثمانية واحدة (مثل "يا" + "ايها" = "ياايها")
    if (i + 1 < spokenWords.length) {
      const mergedSpoken = sw + spokenWords[i + 1]
      if (isWordMatch(mergedSpoken, target.norm)) {
        matched.push(pos)
        pos += 1
        i += 1
        advancePastMarks()
        continue
      }
    }

    // 3. دمج كلمتين من المصحف مع كلمة منطوقة واحدة
    if (pos + 1 < tokens.length && !tokens[pos + 1].isMarkOnly) {
      const mergedTarget = target.norm + tokens[pos + 1].norm
      if (isWordMatch(sw, mergedTarget)) {
        matched.push(pos, pos + 1)
        pos += 2
        advancePastMarks()
        continue
      }
    }

    // 4. البحث في نافذة أمامية (هل نسي القارئ كلمة أو كلمتين وقفز لما بعدها؟)
    let foundAhead = -1
    const maxLook = Math.min(tokens.length - 1, pos + lookahead)
    for (let k = pos + 1; k <= maxLook; k++) {
      if (tokens[k].isMarkOnly) continue
      if (isWordMatch(sw, tokens[k].norm)) {
        // لو القفزة أكثر من كلمتين، نتأكد إن الكلمة التالية أيضاً متقاربة أو النتيجة نهائية
        if (k - pos <= 2 || isFinal) {
          foundAhead = k
          break
        }
      }
    }

    if (foundAhead !== -1) {
      for (let m = pos; m < foundAhead; m++) {
        if (tokens[m].isMarkOnly) {
          matched.push(m)
        } else {
          missed.push(m)
          mistakes.push({
            type: 'missed',
            wordIdx: m,
            ayahKey: tokens[m].ayahKey,
            surahName: tokens[m].surahName,
            numberInSurah: tokens[m].numberInSurah,
            expected: tokens[m].raw,
            heard: '',
          })
        }
      }
      matched.push(foundAhead)
      pos = foundAhead + 1
      advancePastMarks()
      continue
    }

    // 5. لو النتيجة نهائية والكلمة لم تطابق شيئاً في النافذة → خطأ استبدال/نطق على الكلمة الحالية
    if (isFinal && sw.length >= 2) {
      // تجنب تسجيل خطأ مكرر لو القارئ يكرر كلمة سابقة للاستدراك
      const prev1 = pos > 0 ? tokens[pos - 1]?.norm : ''
      const prev2 = pos > 1 ? tokens[pos - 2]?.norm : ''
      if (isWordMatch(sw, prev1) || isWordMatch(sw, prev2)) {
        continue
      }

      mistakes.push({
        type: 'wrong',
        wordIdx: pos,
        ayahKey: target.ayahKey,
        surahName: target.surahName,
        numberInSurah: target.numberInSurah,
        expected: target.raw,
        heard: sw,
      })
    }
  }

  return { nextCursor: pos, matched, missed, mistakes }
}
