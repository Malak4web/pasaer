/**
 * توليد رابط عربي صديق لمحركات البحث (SEO Slug) بصيغة {id}-{slug}
 */
export function slugify(text, maxLen = 75) {
  const s = String(text || '')
    .trim()
    // إزالة التشكيل والتطويل
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    // الإبقاء على الحروف العربية والإنجليزية والأرقام وتحويل الباقي لمسافة
    .replace(/[^\p{L}\p{N}]+/gu, '-')
    .replace(/^-+|-+$/g, '')
    .replace(/-{2,}/g, '-')

  if (!s) return ''
  if (s.length <= maxLen) return s
  const cut = s.slice(0, maxLen)
  const lastDash = cut.lastIndexOf('-')
  return lastDash > 20 ? cut.slice(0, lastDash) : cut
}

/** استخراج المعرف الرقمي من باراميتر الرابط مثل "551-عنوان-الدرس" -> 551 */
export function extractId(param) {
  const m = String(param || '').match(/^(\d+)/)
  return m ? Number(m[1]) : 0
}

/** بناء المسار الكامل للعنصر بصيغة /{base}/{id}-{slug} */
export function slugPath(base, id, title) {
  const num = extractId(id)
  if (!num) return `/${base}`
  const slug = slugify(title)
  return slug ? `/${base}/${num}-${slug}` : `/${base}/${num}`
}

export function itemPath(item) {
  if (!item) return '/'
  const map = { video: 'videos', audio: 'audio', lesson: 'lessons', post: 'posts', series: 'series', book: 'books' }
  const base = map[item.type] || item.type || 'posts'
  return slugPath(base, item.id, item.title || item.name)
}
