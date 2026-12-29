<script setup>
import { computed } from 'vue'
import { useSiteStore } from '@/stores/site'
import { useJsonLd, useBreadcrumbJsonLd } from '@/utils/usePageTitle'

const store = useSiteStore()
const siteName = computed(() => store.site.name || 'بصائر')
const speaker = computed(() => store.site.speaker || 'محمود الأزهري')
const ytUrl = computed(() => store.site.youtubeChannelUrl || '')

useJsonLd(() => {
  const origin = window.location.origin
  const logo = `${origin}/og-cover.png`
  const sameAs = ytUrl.value ? [ytUrl.value] : undefined
  return {
    '@type': 'AboutPage',
    name: `عن الشيخ ${speaker.value} ومنصة ${siteName.value}`,
    description: `التعريف بالشيخ ${speaker.value} والمنهج العلمي والدعوي لمنصة ${siteName.value}.`,
    url: `${origin}/about`,
    inLanguage: 'ar',
    mainEntity: {
      '@type': 'Person',
      name: `الشيخ ${speaker.value}`,
      jobTitle: 'عالم وداعية أزهري',
      url: `${origin}/about`,
      sameAs,
      affiliation: {
        '@type': 'Organization',
        name: siteName.value,
        url: origin,
        logo: { '@type': 'ImageObject', url: logo },
      },
    },
  }
}, 'basaer-ld-about')

useBreadcrumbJsonLd(() => [{ name: 'عن الشيخ والمنصة', url: '/about' }])
</script>

<template>
  <div class="page about-page">
    <header class="about-hero">
      <span class="ah-kicker"><i class="ti ti-sparkles" aria-hidden="true"></i> الهوية والمنهج العلمي</span>
      <h1>عن الشيخ {{ speaker }} ومنصة {{ siteName }}</h1>
      <p>
        منصة <strong>{{ siteName }}</strong> هي المساحة العلمية والدعوية الرسمية لجمع وترتيب خطب ودروس وصوتيات ومرئيات ومنشورات
        <strong>الشيخ {{ speaker }}</strong>، مع توفير المصحف الشريف بـ ٨ روايات متواترة ومكتبة أزهرية وتراثية موثّقة لخدمة طالب العلم والقارئ المسلم.
      </p>
    </header>

    <section class="about-grid" aria-label="ركائز المنصة">
      <article class="about-card">
        <h2><i class="ti ti-school" aria-hidden="true"></i> المنهج الأزهري الوسطي</h2>
        <p>
          تعتمد المنصة منهجًا علميًا أزهريًا رصينًا يجمع بين الأصالة التراثية والوعي المعاصر، ويعتني بعلوم التفسير والحديث والفقه والعقيدة والتزكية بلغة ميسّرة وموثّقة.
        </p>
      </article>

      <article class="about-card">
        <h2><i class="ti ti-books" aria-hidden="true"></i> مصادر المكتبة والمصحف</h2>
        <p>
          تضم المكتبة الأزهرية والتراثية أمهات المصادر العلمية المعتمدة مع بحث فوري وفهارس أبواب دقيقة، كما يتيح المصحف الشريف القراءة بـ ٨ روايات مع التفاسير المعتمدة.
        </p>
      </article>

      <article class="about-card">
        <h2><i class="ti ti-message-question" aria-hidden="true"></i> التواصل العلمي والفتاوى</h2>
        <p>
          يمكنك إرسال استفسارك العلمي أو اقتراح موضوع لدرس قادم عبر صفحة
          <RouterLink to="/ask">اسأل الشيخ</RouterLink>، وتصفّح الأسئلة العامة المجابة لتعميم الفائدة.
        </p>
      </article>

      <article class="about-card">
        <h2><i class="ti ti-rss" aria-hidden="true"></i> القنوات الرسمية والتغذيات</h2>
        <ul class="about-links">
          <li v-if="ytUrl">
            <a :href="ytUrl" target="_blank" rel="noopener">
              <i class="ti ti-brand-youtube" aria-hidden="true"></i> قناة اليوتيوب الرسمية
            </a>
          </li>
          <li>
            <a href="/podcast.xml" target="_blank" rel="noopener">
              <i class="ti ti-podcast" aria-hidden="true"></i> تغذية البودكاست الصوتية (RSS)
            </a>
          </li>
          <li>
            <RouterLink to="/lessons">
              <i class="ti ti-book" aria-hidden="true"></i> تصفّح الدروس والسلاسل العلمية
            </RouterLink>
          </li>
        </ul>
      </article>
    </section>
  </div>
</template>

<style scoped>
.about-page { max-width: 920px; gap: 20px; }
.about-hero {
  background: linear-gradient(140deg, #1b5241 0%, #26604f 60%, #163d31 100%);
  color: #f4faf7;
  border-radius: 22px;
  padding: 28px 30px;
  display: flex;
  flex-direction: column;
  gap: 10px;
  box-shadow: 0 12px 30px rgba(24, 66, 53, 0.2);
}
.ah-kicker {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-size: 12.5px;
  font-weight: 600;
  color: #b7e6d6;
}
.about-hero h1 { margin: 0; font-size: clamp(22px, 2.5vw, 28px); line-height: 1.45; color: #fff; }
.about-hero p { margin: 0; font-size: 15px; line-height: 1.9; color: rgba(244, 250, 247, 0.9); }

.about-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 16px;
}
.about-card {
  background: var(--card);
  border: 1px solid var(--border);
  border-radius: 18px;
  padding: 20px 22px;
  box-shadow: var(--shadow-sm);
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.about-card h2 {
  margin: 0;
  font-size: 17px;
  color: var(--text);
  display: flex;
  align-items: center;
  gap: 8px;
}
.about-card h2 .ti { color: var(--primary); font-size: 20px; }
.about-card p { margin: 0; font-size: 14.5px; line-height: 1.85; color: var(--text-2); }
.about-card a { color: var(--primary); font-weight: 600; }

.about-links {
  list-style: none;
  padding: 0;
  margin: 0;
  display: flex;
  flex-direction: column;
  gap: 10px;
}
.about-links a {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  font-size: 14px;
}

@media (max-width: 720px) {
  .about-grid { grid-template-columns: 1fr; }
  .about-hero { padding: 22px 20px; }
}
</style>
