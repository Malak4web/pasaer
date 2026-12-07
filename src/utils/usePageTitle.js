import { watchEffect } from 'vue'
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

// يضبط عنوان التبويب ووسوم الوصف وOpen Graph لصفحات التفاصيل
export function usePageTitle(getTitle, getDescription) {
  const store = useSiteStore()
  watchEffect(() => {
    const t = typeof getTitle === 'function' ? getTitle() : getTitle
    if (t) {
      const full = `${t} · ${store.site.name}`
      document.title = full
      setMeta('property', 'og:title', full)
    }
    const d = typeof getDescription === 'function' ? getDescription() : getDescription
    if (d) {
      setMeta('name', 'description', d)
      setMeta('property', 'og:description', d)
    }
  })
}
