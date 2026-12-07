import { createApp } from 'vue'
import { createPinia } from 'pinia'
import '@tabler/icons-webfont/dist/tabler-icons.min.css'
import './styles/main.css'
import App from './App.vue'
import router from './router'
import { useThemeStore } from './stores/theme'

const pinia = createPinia()
const app = createApp(App).use(pinia).use(router)

useThemeStore(pinia)
app.mount('#app')

// تسجيل Service Worker لتحويل التطبيق إلى PWA حقيقية تعمل أوفلاين
if ('serviceWorker' in navigator && import.meta.env.PROD) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('/sw.js').catch(() => {})
  })
}
