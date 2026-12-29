import { createRouter, createWebHistory } from 'vue-router'
import { setCanonical } from './utils/usePageTitle'

const routes = [
  { path: '/', name: 'home', component: () => import('./views/HomeView.vue'), meta: { title: 'الرئيسية' } },
  { path: '/videos', name: 'videos', component: () => import('./views/VideosView.vue'), meta: { title: 'المرئيات' } },
  { path: '/videos/:id', name: 'video', component: () => import('./views/VideoDetail.vue') },
  { path: '/audio', name: 'audio', component: () => import('./views/AudioView.vue'), meta: { title: 'الصوتيات' } },
  { path: '/audio/:id', name: 'audio-item', component: () => import('./views/AudioDetail.vue') },
  { path: '/lessons', name: 'lessons', component: () => import('./views/LessonsView.vue'), meta: { title: 'الدروس والسلاسل' } },
  { path: '/lessons/:id', name: 'lesson', component: () => import('./views/ReadView.vue'), props: { kind: 'lesson' } },
  { path: '/series/:id', name: 'series', component: () => import('./views/SeriesDetail.vue') },
  { path: '/posts', name: 'posts', component: () => import('./views/PostsView.vue'), meta: { title: 'المنشورات' } },
  { path: '/posts/:id', name: 'post', component: () => import('./views/ReadView.vue'), props: { kind: 'post' } },
  { path: '/books', name: 'books', component: () => import('./views/BooksView.vue'), meta: { title: 'المكتبة الأزهرية والتراثية' } },
  { path: '/books/:id', name: 'book-reader', component: () => import('./views/BookReaderView.vue'), meta: { title: 'قارئ الكتب' } },
  { path: '/quran', name: 'quran', component: () => import('./views/QuranView.vue'), meta: { title: 'المصحف الشريف' } },
  { path: '/tools', name: 'tools', component: () => import('./views/ToolsView.vue'), meta: { title: 'أدوات المسلم وإذاعة القرآن' } },
  { path: '/saved', name: 'saved', component: () => import('./views/SavedView.vue'), meta: { title: 'محفوظاتي ومكتبتي' } },
  { path: '/notebook', name: 'notebook', component: () => import('./views/NotebookView.vue'), meta: { title: 'دفتر طالب العلم' } },
  { path: '/account', name: 'account', component: () => import('./views/AccountView.vue'), meta: { title: 'حسابي الشخصي' } },
  { path: '/ask', name: 'ask', component: () => import('./views/AskView.vue'), meta: { title: 'اسأل الشيخ' } },
  { path: '/topics/:id', name: 'topic', component: () => import('./views/TopicView.vue') },
  { path: '/search', name: 'search', component: () => import('./views/SearchView.vue'), meta: { title: 'البحث' } },
  { path: '/explore', name: 'explore', component: () => import('./views/HomeView.vue'), meta: { title: 'استكشف بصائر' } },
  { path: '/:pathMatch(.*)*', name: 'not-found', component: () => import('./views/NotFound.vue'), meta: { title: 'الصفحة غير موجودة' } }
]

const router = createRouter({
  history: createWebHistory(),
  routes,
  scrollBehavior(to, from, saved) {
    if (to.name === 'quran' && from.name === 'quran') return false
    return saved || { top: 0 }
  }
})

router.afterEach((to) => {
  document.title = to.meta.title ? `${to.meta.title} · بصائر` : 'بصائر'
  setCanonical(window.location.origin + to.path)
  try { sessionStorage.removeItem('basaer:chunk-reload') } catch {}
})

// استعادة تلقائية عند تحديث ملفات الموقع (تغيّر أسماء الـ chunks بعد أي نشر جديد)
function recoverFromChunkError(targetPath) {
  const key = 'basaer:chunk-reload'
  const last = sessionStorage.getItem(key)
  const dest = targetPath || (window.location.pathname + window.location.search + window.location.hash)
  if (last === dest) return
  sessionStorage.setItem(key, dest)
  window.location.assign(dest)
}

router.onError((err, to) => {
  const msg = String(err?.message || err || '')
  if (
    msg.includes('Failed to fetch dynamically imported module') ||
    msg.includes('Importing a module script failed') ||
    msg.includes('Loading chunk') ||
    msg.includes('error loading dynamically imported module')
  ) {
    recoverFromChunkError(to?.fullPath)
  }
})

window.addEventListener('vite:preloadError', (event) => {
  event.preventDefault()
  recoverFromChunkError()
})

export default router
