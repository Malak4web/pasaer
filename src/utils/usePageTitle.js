import { watchEffect, onBeforeUnmount } from 'vue'
import { useSiteStore } from '@/stores/site'

const DEFAULT_ROBOTS = 'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1'
const DEFAULT_DESCRIPTION =
  'بصائر — المنصة العلمية والدعوية للشيخ محمود الأزهري: مرئيات وصوتيات وخطب ودروس ومنشورات، مع المصحف الشريف بـ ٨ روايات والمكتبة الأزهرية والتراثية وأدوات المسلم.'

function setMeta(attr, key, content) {
  if (!content || typeof document === 'undefined') return
  let el = document.querySelector(`meta[${attr}="${key}"]`)
  if (!el) {
    el = document.createElement('meta')
    el.setAttribute(attr, key)
    document.head.appendChild(el)
  }
  el.setAttribute('content', content)
}

export function setRobots(content = DEFAULT_ROBOTS) {
  setMeta('name', 'robots', content || DEFAULT_ROBOTS)
}

export function setDescription(desc) {
  const d = (desc || '').trim() || DEFAULT_DESCRIPTION
  setMeta('name', 'description', d)
  setMeta('property', 'og:description', d)
  setMeta('name', 'twitter:description', d)
}

export function setOgImage(url) {
  if (typeof document === 'undefined') return
  const img = url || `${window.location.origin}/og-cover.png`
  setMeta('property', 'og:image', img)
  setMeta('name', 'twitter:image', img)
}

export function setCanonical(url) {
  if (typeof document === 'undefined') return
  let link = document.querySelector('link[rel="canonical"]')
  if (!url) {
    if (link) link.remove()
    return
  }
  if (!link) {
    link = document.createElement('link')
    link.setAttribute('rel', 'canonical')
    document.head.appendChild(link)
  }
  link.setAttribute('href', url)
  setMeta('property', 'og:url', url)
}

export function isoDuration(seconds) {
  const s = Math.max(0, Math.round(Number(seconds) || 0))
  if (!s) return undefined
  const h = Math.floor(s / 3600)
  const m = Math.floor((s % 3600) / 60)
  const rem = s % 60
  return `PT${h ? h + 'H' : ''}${m ? m + 'M' : ''}${rem || (!h && !m) ? rem + 'S' : ''}`
}

export function useJsonLd(getSchema, scriptId = 'basaer-ld-page') {
  watchEffect(() => {
    if (typeof document === 'undefined') return
    const schema = typeof getSchema === 'function' ? getSchema() : getSchema
    let el = document.getElementById(scriptId)
    if (!schema) {
      if (el) el.remove()
      return
    }
    if (!el) {
      el = document.createElement('script')
      el.type = 'application/ld+json'
      el.id = scriptId
      document.head.appendChild(el)
    }
    // منع تكرار مخططات JSON-LD المحقونة من السيرفر بعد تفعيل الواجهة
    if (scriptId === 'basaer-ld-page' || scriptId === 'basaer-ld-breadcrumb') {
      document.querySelectorAll('script[id^="basaer-ssr-ld-"]').forEach((n) => n.remove())
    }
    const payload = schema['@context'] ? schema : { '@context': 'https://schema.org', ...schema }
    el.textContent = JSON.stringify(payload)
  })

  onBeforeUnmount(() => {
    const el = document.getElementById(scriptId)
    if (el) el.remove()
  })
}

export function useBreadcrumbJsonLd(getTrail) {
  const store = useSiteStore()
  useJsonLd(() => {
    const trail = typeof getTrail === 'function' ? getTrail() : getTrail
    if (!Array.isArray(trail) || !trail.length || typeof window === 'undefined') return null
    const origin = window.location.origin
    const items = [
      { '@type': 'ListItem', position: 1, name: store.site.name || 'بصائر', item: origin },
      ...trail.map((step, i) => ({
        '@type': 'ListItem',
        position: i + 2,
        name: step.name,
        item: step.url ? (step.url.startsWith('http') ? step.url : origin + step.url) : window.location.href,
      })),
    ]
    return {
      '@type': 'BreadcrumbList',
      itemListElement: items,
    }
  }, 'basaer-ld-breadcrumb')
}

// يضبط عنوان التبويب ووسوم الوصف وOpen Graph لصفحات التفاصيل
export function usePageTitle(getTitle, getDescription, getImage) {
  const store = useSiteStore()
  watchEffect(() => {
    const t = typeof getTitle === 'function' ? getTitle() : getTitle
    if (t) {
      const full = `${t} · ${store.site.name || 'بصائر'}`
      document.title = full
      setMeta('property', 'og:title', full)
      setMeta('name', 'twitter:title', full)
    }
    const d = typeof getDescription === 'function' ? getDescription() : getDescription
    if (d) {
      setDescription(d)
    }
    if (getImage) {
      const img = typeof getImage === 'function' ? getImage() : getImage
      if (img) setOgImage(img)
    }
  })
}
