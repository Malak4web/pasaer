import { watchEffect, onBeforeUnmount } from 'vue'
import { useSiteStore } from '@/stores/site'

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

export function setCanonical(url) {
  if (!url || typeof document === 'undefined') return
  let link = document.querySelector('link[rel="canonical"]')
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
    el.textContent = JSON.stringify({ '@context': 'https://schema.org', ...schema })
  })

  onBeforeUnmount(() => {
    const el = document.getElementById(scriptId)
    if (el) el.remove()
  })
}

// يضبط عنوان التبويب ووسوم الوصف وOpen Graph لصفحات التفاصيل
export function usePageTitle(getTitle, getDescription) {
  const store = useSiteStore()
  watchEffect(() => {
    const t = typeof getTitle === 'function' ? getTitle() : getTitle
    if (t) {
      const full = `${t} · ${store.site.name}`
      document.title = full
      setMeta('property', 'og:title', full)
      setMeta('name', 'twitter:title', full)
    }
    const d = typeof getDescription === 'function' ? getDescription() : getDescription
    if (d) {
      setMeta('name', 'description', d)
      setMeta('property', 'og:description', d)
      setMeta('name', 'twitter:description', d)
    }
  })
}
