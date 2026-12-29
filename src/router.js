import { createRouter, createWebHistory } from 'vue-router'
import { setCanonical, setDescription, setOgImage, setRobots } from './utils/usePageTitle'

const routes = [
  {
    path: '/',
    name: 'home',
    component: () => import('./views/HomeView.vue'),
    meta: {
      title: 'الرئيسية',
      description: 'بصائر — المنصة العلمية والدعوية للشيخ محمود الأزهري: خطب ودروس ومرئيات وصوتيات ومنشورات علمية، مع المصحف الشريف بـ ٨ روايات والمكتبة الأزهرية والتراثية.',
    },
  },
  {
    path: '/about',
    name: 'about',
    component: () => import('./views/AboutView.vue'),
    meta: {
      title: 'عن الشيخ والمنصة',
      description: 'التعريف بالشيخ محمود الأزهري والمنهج العلمي والدعوي لمنصة بصائر، ومصادر المكتبة الأزهرية والتراثية والوسائل الرسمية للتواصل.',
    },
  },
  {
    path: '/privacy',
    name: 'privacy',
    component: () => import('./views/PrivacyView.vue'),
    meta: {
      title: 'سياسة الخصوصية وحذف الحساب',
      description: 'سياسة الخصوصية وحماية البيانات وآلية حذف الحساب في منصة وتطبيق بصائر.',
    },
  },
  {
    path: '/videos',
    name: 'videos',
    component: () => import('./views/VideosView.vue'),
    meta: {
      title: 'المرئيات',
      description: 'مكتبة المرئيات والخطب والدروس المصورة للشيخ محمود الأزهري على منصة بصائر.',
    },
  },
  { path: '/videos/:id', name: 'video', component: () => import('./views/VideoDetail.vue') },
  {
    path: '/audio',
    name: 'audio',
    component: () => import('./views/AudioView.vue'),
    meta: {
      title: 'الصوتيات',
      description: 'استمع وحمّل خطب الجمعة والدروس والمحاضرات الصوتية MP3 للشيخ محمود الأزهري.',
    },
  },
  { path: '/audio/:id', name: 'audio-item', component: () => import('./views/AudioDetail.vue') },
  {
    path: '/lessons',
    name: 'lessons',
    component: () => import('./views/LessonsView.vue'),
    meta: {
      title: 'الدروس والسلاسل',
      description: 'سلاسل علمية منهجية ودروس مكتوبة في العقيدة والفقه والتفسير والتزكية للشيخ محمود الأزهري.',
    },
  },
  { path: '/lessons/:id', name: 'lesson', component: () => import('./views/ReadView.vue'), props: { kind: 'lesson' } },
  { path: '/series/:id', name: 'series', component: () => import('./views/SeriesDetail.vue') },
  {
    path: '/posts',
    name: 'posts',
    component: () => import('./views/PostsView.vue'),
    meta: {
      title: 'المنشورات',
      description: 'خواطر إيمانية وفوائد علمية ومنشورات تربوية متجددة للشيخ محمود الأزهري.',
    },
  },
  { path: '/posts/:id', name: 'post', component: () => import('./views/ReadView.vue'), props: { kind: 'post' } },
  {
    path: '/books',
    name: 'books',
    component: () => import('./views/BooksView.vue'),
    meta: {
      title: 'المكتبة الأزهرية والتراثية',
      description: 'تصفّح وابحث في أمهات الكتب الأزهرية والتراثية في التفسير والحديث والفقه والعقيدة والتزكية مجانًا.',
    },
  },
  {
    path: '/books/:id',
    name: 'book-reader',
    component: () => import('./views/BookReaderView.vue'),
    meta: { title: 'قارئ الكتب' },
  },
  {
    path: '/quran',
    name: 'quran',
    component: () => import('./views/QuranView.vue'),
    meta: {
      title: 'المصحف الشريف',
      description: 'المصحف الشريف كاملًا بـ ٨ روايات متواترة (حفص، ورش، قالون، الدوري وغيرها) مع التفسير والتلاوة الصوتية.',
    },
  },
  {
    path: '/quran/:surah',
    name: 'quran-surah',
    component: () => import('./views/QuranView.vue'),
    meta: {
      title: 'المصحف الشريف',
      description: 'اقرأ واستمع إلى سور القرآن الكريم بـ ٨ روايات متواترة مع التفسير الميسر والبحث الفوري.',
    },
  },
  {
    path: '/tools',
    name: 'tools',
    component: () => import('./views/ToolsView.vue'),
    meta: {
      title: 'أدوات المسلم وإذاعة القرآن',
      description: 'مواقيت الصلاة، أذكار الصباح والمساء، السبحة الإلكترونية، حاسبة الزكاة، وبث مباشر لإذاعة القرآن الكريم.',
    },
  },
  {
    path: '/saved',
    name: 'saved',
    component: () => import('./views/SavedView.vue'),
    meta: { title: 'محفوظاتي ومكتبتي', noindex: true },
  },
  {
    path: '/notebook',
    name: 'notebook',
    component: () => import('./views/NotebookView.vue'),
    meta: { title: 'دفتر طالب العلم', noindex: true },
  },
  {
    path: '/account',
    name: 'account',
    component: () => import('./views/AccountView.vue'),
    meta: { title: 'حسابي الشخصي', noindex: true },
  },
  {
    path: '/ask',
    name: 'ask',
    component: () => import('./views/AskView.vue'),
    meta: {
      title: 'اسأل الشيخ والفتاوى المجابة',
      description: 'أرسل استفسارك العلمي إلى الشيخ محمود الأزهري وتصفّح أرشيف الأسئلة والفتاوى العامة المجابة.',
    },
  },
  { path: '/topics/:id', name: 'topic', component: () => import('./views/TopicView.vue') },
  {
    path: '/search',
    name: 'search',
    component: () => import('./views/SearchView.vue'),
    meta: { title: 'البحث', noindex: true },
  },
  {
    path: '/explore',
    name: 'explore',
    component: () => import('./views/HomeView.vue'),
    meta: { title: 'استكشف بصائر', noindex: true, canonicalPath: '/' },
  },
  {
    path: '/:pathMatch(.*)*',
    name: 'not-found',
    component: () => import('./views/NotFound.vue'),
    meta: { title: 'الصفحة غير موجودة', noindex: true, noCanonical: true },
  },
]

const router = createRouter({
  history: createWebHistory(),
  routes,
  scrollBehavior(to, from, saved) {
    if ((to.name === 'quran' || to.name === 'quran-surah') && (from.name === 'quran' || from.name === 'quran-surah')) {
      return false
    }
    return saved || { top: 0 }
  },
})

router.afterEach((to) => {
  const fullTitle = to.meta.title ? `${to.meta.title} · بصائر` : 'بصائر'
  document.title = fullTitle
  setDescription(to.meta.description)
  setOgImage()
  setRobots(to.meta.noindex ? 'noindex, follow' : undefined)

  if (to.meta.noCanonical) {
    setCanonical(null)
  } else {
    const canonPath = to.meta.canonicalPath || to.path
    setCanonical(window.location.origin + canonPath)
  }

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
