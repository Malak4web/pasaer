<?php

namespace App\Http\Controllers;

use App\Models\Audio;
use App\Models\Lesson;
use App\Models\Post;
use App\Models\Question;
use App\Models\Series;
use App\Models\Setting;
use App\Models\Topic;
use App\Models\Video;
use App\Support\Arabic;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

/**
 * مسارات SEO و AEO و GEO:
 * - robots.txt (بما يشمل زواحف محركات الذكاء الاصطناعي)
 * - sitemap.xml (فهرس خرائط موقع مقسّم ومُخزَّن مؤقتاً)
 * - llms.txt (ملف GEO موحّد للنماذج التوليدية)
 * - podcast.xml (تغذية بودكاست RSS)
 * - share/{type}/{id} (معاينات المشاركة)
 * - spa() (حقن Meta + JSON-LD + HTML دلالي من السيرفر لصفحات Vue SPA)
 */
class SeoController extends Controller
{
    private const CACHE_TTL = 3600;

    private const SURAHS = [
        1 => 'الفاتحة', 2 => 'البقرة', 3 => 'آل عمران', 4 => 'النساء', 5 => 'المائدة', 6 => 'الأنعام',
        7 => 'الأعراف', 8 => 'الأنفال', 9 => 'التوبة', 10 => 'يونس', 11 => 'هود', 12 => 'يوسف',
        13 => 'الرعد', 14 => 'إبراهيم', 15 => 'الحجر', 16 => 'النحل', 17 => 'الإسراء', 18 => 'الكهف',
        19 => 'مريم', 20 => 'طه', 21 => 'الأنبياء', 22 => 'الحج', 23 => 'المؤمنون', 24 => 'النور',
        25 => 'الفرقان', 26 => 'الشعراء', 27 => 'النمل', 28 => 'القصص', 29 => 'العنكبوت', 30 => 'الروم',
        31 => 'لقمان', 32 => 'السجدة', 33 => 'الأحزاب', 34 => 'سبأ', 35 => 'فاطر', 36 => 'يس',
        37 => 'الصافات', 38 => 'ص', 39 => 'الزمر', 40 => 'غافر', 41 => 'فصلت', 42 => 'الشورى',
        43 => 'الزخرف', 44 => 'الدخان', 45 => 'الجاثية', 46 => 'الأحقاف', 47 => 'محمد', 48 => 'الفتح',
        49 => 'الحجرات', 50 => 'ق', 51 => 'الذاريات', 52 => 'الطور', 53 => 'النجم', 54 => 'القمر',
        55 => 'الرحمن', 56 => 'الواقعة', 57 => 'الحديد', 58 => 'المجادلة', 59 => 'الحشر', 60 => 'الممتحنة',
        61 => 'الصف', 62 => 'الجمعة', 63 => 'المنافقون', 64 => 'التغابن', 65 => 'الطلاق', 66 => 'التحريم',
        67 => 'الملك', 68 => 'القلم', 69 => 'الحاقة', 70 => 'المعارج', 71 => 'نوح', 72 => 'الجن',
        73 => 'المزمل', 74 => 'المدثر', 75 => 'القيامة', 76 => 'الإنسان', 77 => 'المرسلات', 78 => 'النبأ',
        79 => 'النازعات', 80 => 'عبس', 81 => 'التكوير', 82 => 'الانفطار', 83 => 'المطففين', 84 => 'الانشقاق',
        85 => 'البروج', 86 => 'الطارق', 87 => 'الأعلى', 88 => 'الغاشية', 89 => 'الفجر', 90 => 'البلد',
        91 => 'الشمس', 92 => 'الليل', 93 => 'الضحى', 94 => 'الشرح', 95 => 'التين', 96 => 'العلق',
        97 => 'القدر', 98 => 'البينة', 99 => 'الزلزلة', 100 => 'العاديات', 101 => 'القارعة', 102 => 'التكاثر',
        103 => 'العصر', 104 => 'الهمزة', 105 => 'الفيل', 106 => 'قريش', 107 => 'الماعون', 108 => 'الكوثر',
        109 => 'الكافرون', 110 => 'النصر', 111 => 'المسد', 112 => 'الإخلاص', 113 => 'الفلق', 114 => 'الناس',
    ];

    private function frontendUrl(string $path = ''): string
    {
        $base = rtrim((string) config('app.frontend_url', config('app.url')), '/');

        return $base . '/' . ltrim($path, '/');
    }

    private function defaultOgImage(): string
    {
        return $this->frontendUrl('og-cover.png');
    }

    private function safeCache(string $key, int $ttl, callable $callback): mixed
    {
        try {
            return Cache::remember($key, $ttl, $callback);
        } catch (\Throwable) {
            return $callback();
        }
    }

    private function loadBooksCatalog(): array
    {
        return $this->safeCache('seo_books_catalog_v1', self::CACHE_TTL, function () {
            $catalogPath = base_path('database/data/azhari_turath_books.json');
            if (! is_file($catalogPath)) {
                return [];
            }
            $catalog = json_decode((string) file_get_contents($catalogPath), true);

            return is_array($catalog['books'] ?? null) ? $catalog['books'] : [];
        });
    }

    private function isoDuration(?int $seconds): ?string
    {
        $s = max(0, (int) $seconds);
        if ($s <= 0) {
            return null;
        }
        $h = intdiv($s, 3600);
        $m = intdiv($s % 3600, 60);
        $rem = $s % 60;

        return 'PT' . ($h ? "{$h}H" : '') . ($m ? "{$m}M" : '') . ($rem || (! $h && ! $m) ? "{$rem}S" : '');
    }

    /** GET /robots.txt */
    public function robots(): Response
    {
        $sitemapUrl = $this->frontendUrl('sitemap.xml');
        $llmsUrl = $this->frontendUrl('llms.txt');

        $disallows = [
            'Disallow: /admin',
            'Disallow: /login',
            'Disallow: /api/',
            'Disallow: /saved',
            'Disallow: /notebook',
            'Disallow: /account',
            'Disallow: /search',
            'Disallow: /share/',
            'Disallow: /explore',
        ];

        $lines = array_merge(
            ['User-agent: *', 'Allow: /'],
            $disallows,
            [
                '',
                '# محركات البحث بالذكاء الاصطناعي (GEO / AEO)',
                'User-agent: OAI-SearchBot',
                'Allow: /',
                'Disallow: /admin',
                'Disallow: /api/',
                '',
                'User-agent: GPTBot',
                'Allow: /',
                'Disallow: /admin',
                'Disallow: /api/',
                '',
                'User-agent: PerplexityBot',
                'Allow: /',
                'Disallow: /admin',
                'Disallow: /api/',
                '',
                'User-agent: ClaudeBot',
                'Allow: /',
                'Disallow: /admin',
                'Disallow: /api/',
                '',
                'User-agent: Google-Extended',
                'Allow: /',
                '',
                "Sitemap: {$sitemapUrl}",
                "# LLMs: {$llmsUrl}",
                '',
            ]
        );

        return response(implode("\n", $lines), 200, [
            'Content-Type' => 'text/plain; charset=UTF-8',
            'Cache-Control' => 'public, max-age=1800, s-maxage=3600',
        ]);
    }

    /** GET /sitemap.xml — فهرس خرائط الموقع المقسّم (Sitemap Index) */
    public function sitemap(): Response
    {
        $xml = $this->safeCache('seo_sitemap_index_v2', self::CACHE_TTL, function () {
            $now = now()->toAtomString();
            $sections = [
                'pages',
                'videos',
                'audios',
                'lessons',
                'posts',
                'books',
            ];

            $out = '<?xml version="1.0" encoding="UTF-8"?>' . "\n";
            $out .= '<sitemapindex xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">' . "\n";
            foreach ($sections as $sec) {
                $out .= "  <sitemap>\n";
                $out .= '    <loc>' . e($this->frontendUrl("sitemap-{$sec}.xml")) . "</loc>\n";
                $out .= '    <lastmod>' . e($now) . "</lastmod>\n";
                $out .= "  </sitemap>\n";
            }
            $out .= '</sitemapindex>';

            return $out;
        });

        return response($xml, 200, [
            'Content-Type' => 'application/xml; charset=UTF-8',
            'Cache-Control' => 'public, max-age=1800, s-maxage=3600',
        ]);
    }

    /** GET /sitemap-{section}.xml — خرائط فرعية بلا حد 500 عنصر */
    public function sitemapSection(string $section): Response
    {
        $allowed = ['pages', 'videos', 'audios', 'lessons', 'posts', 'books'];
        if (! in_array($section, $allowed, true)) {
            abort(404);
        }

        $xml = $this->safeCache("seo_sitemap_{$section}_v2", self::CACHE_TTL, function () use ($section) {
            $urls = [];

            if ($section === 'pages') {
                $urls = [
                    ['loc' => $this->frontendUrl(), 'priority' => '1.0', 'changefreq' => 'daily'],
                    ['loc' => $this->frontendUrl('about'), 'priority' => '0.8', 'changefreq' => 'monthly'],
                    ['loc' => $this->frontendUrl('videos'), 'priority' => '0.9', 'changefreq' => 'daily'],
                    ['loc' => $this->frontendUrl('audio'), 'priority' => '0.9', 'changefreq' => 'daily'],
                    ['loc' => $this->frontendUrl('lessons'), 'priority' => '0.9', 'changefreq' => 'weekly'],
                    ['loc' => $this->frontendUrl('posts'), 'priority' => '0.9', 'changefreq' => 'daily'],
                    ['loc' => $this->frontendUrl('books'), 'priority' => '0.8', 'changefreq' => 'weekly'],
                    ['loc' => $this->frontendUrl('quran'), 'priority' => '0.9', 'changefreq' => 'monthly'],
                    ['loc' => $this->frontendUrl('tools'), 'priority' => '0.8', 'changefreq' => 'monthly'],
                    ['loc' => $this->frontendUrl('ask'), 'priority' => '0.8', 'changefreq' => 'weekly'],
                ];

                foreach (Topic::all(['slug', 'updated_at']) as $t) {
                    $urls[] = ['loc' => $this->frontendUrl("topics/{$t->slug}"), 'lastmod' => $t->updated_at?->toAtomString(), 'priority' => '0.7'];
                }
                foreach (Series::all(['id', 'title', 'updated_at']) as $s) {
                    $urls[] = ['loc' => $this->frontendUrl(Arabic::slugPath('series', $s->id, $s->title)), 'lastmod' => $s->updated_at?->toAtomString(), 'priority' => '0.8'];
                }
                foreach (self::SURAHS as $num => $name) {
                    $urls[] = ['loc' => $this->frontendUrl(Arabic::slugPath('quran', $num, "سورة {$name}")), 'priority' => '0.7', 'changefreq' => 'monthly'];
                }
            } elseif ($section === 'videos') {
                foreach (Video::published()->latest('published_at')->cursor() as $v) {
                    $urls[] = ['loc' => $this->frontendUrl(Arabic::slugPath('videos', $v->id, $v->title)), 'lastmod' => $v->updated_at?->toAtomString(), 'priority' => '0.8'];
                }
            } elseif ($section === 'audios') {
                foreach (Audio::published()->latest('published_at')->cursor() as $a) {
                    $urls[] = ['loc' => $this->frontendUrl(Arabic::slugPath('audio', $a->id, $a->title)), 'lastmod' => $a->updated_at?->toAtomString(), 'priority' => '0.8'];
                }
            } elseif ($section === 'lessons') {
                foreach (Lesson::published()->latest('published_at')->cursor() as $l) {
                    $urls[] = ['loc' => $this->frontendUrl(Arabic::slugPath('lessons', $l->id, $l->title)), 'lastmod' => $l->updated_at?->toAtomString(), 'priority' => '0.8'];
                }
                if (empty($urls)) {
                    $urls[] = ['loc' => $this->frontendUrl('lessons'), 'priority' => '0.9', 'changefreq' => 'weekly'];
                }
            } elseif ($section === 'posts') {
                foreach (Post::published()->latest('published_at')->cursor() as $p) {
                    $urls[] = ['loc' => $this->frontendUrl(Arabic::slugPath('posts', $p->id, $p->title)), 'lastmod' => $p->updated_at?->toAtomString(), 'priority' => '0.7'];
                }
            } elseif ($section === 'books') {
                foreach ($this->loadBooksCatalog() as $b) {
                    if (! empty($b['id'])) {
                        $urls[] = ['loc' => $this->frontendUrl(Arabic::slugPath('books', (int) $b['id'], $b['title'] ?? '')), 'priority' => '0.7', 'changefreq' => 'monthly'];
                    }
                }
            }

            $out = '<?xml version="1.0" encoding="UTF-8"?>' . "\n";
            $out .= '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">' . "\n";
            foreach ($urls as $u) {
                $out .= "  <url>\n";
                $out .= '    <loc>' . e($u['loc']) . "</loc>\n";
                if (! empty($u['lastmod'])) {
                    $out .= '    <lastmod>' . e($u['lastmod']) . "</lastmod>\n";
                }
                if (! empty($u['changefreq'])) {
                    $out .= '    <changefreq>' . e($u['changefreq']) . "</changefreq>\n";
                }
                if (! empty($u['priority'])) {
                    $out .= '    <priority>' . e($u['priority']) . "</priority>\n";
                }
                $out .= "  </url>\n";
            }
            $out .= '</urlset>';

            return $out;
        });

        return response($xml, 200, [
            'Content-Type' => 'application/xml; charset=UTF-8',
            'Cache-Control' => 'public, max-age=1800, s-maxage=3600',
        ]);
    }

    /** GET /llms.txt — ملف GEO لتعريف نماذج الذكاء الاصطناعي التوليدي بالمنصة ومحتواها */
    public function llms(): Response
    {
        $md = $this->safeCache('seo_llms_txt_v1', self::CACHE_TTL, function () {
            $s = Setting::allValues();
            $siteName = $s['site_name'] ?: 'بصائر';
            $speaker = $s['speaker'] ?: 'محمود الأزهري';
            $tagline = $s['tagline'] ?: 'المنصة العلمية والدعوية للشيخ محمود الأزهري: خطب ودروس ومرئيات وصوتيات ومنشورات علمية، مع المصحف الشريف بـ ٨ روايات والمكتبة الأزهرية والتراثية.';
            $yt = $s['youtube_channel_url'] ?? '';

            $lines = [
                "# {$siteName} — المنصة العلمية والدعوية للشيخ {$speaker}",
                '',
                "> {$tagline}",
                '',
                '## عن المنصة والشيخ',
                "- **الاسم:** {$siteName}",
                "- **الشيخ / المؤلف:** الشيخ {$speaker}",
                '- **المنهج:** وسطي أزهري علمي وتربوي يجمع بين الأصالة التراثية والخطاب المعاصر.',
                '- **اللغة:** العربية (ar)',
                '- **الصفحة التعريفية:** ' . $this->frontendUrl('about'),
            ];

            if ($yt) {
                $lines[] = "- **قناة اليوتيوب الرسمية:** {$yt}";
            }

            $lines[] = '';
            $lines[] = '## الأقسام الرئيسية';
            $lines[] = '- [الصفحة الرئيسية](' . $this->frontendUrl() . '): أحدث الصوتيات والمرئيات والمنشورات وفائدة اليوم.';
            $lines[] = '- [عن الشيخ والمنصة](' . $this->frontendUrl('about') . '): التعريف بالشيخ محمود الأزهري والمنهج العلمي للمنصة.';
            $lines[] = '- [المكتبة الصوتية](' . $this->frontendUrl('audio') . '): خطب الجمعة والدروس والمحاضرات الصوتية MP3.';
            $lines[] = '- [المرئيات](' . $this->frontendUrl('videos') . '): الدروس والمقاطع المرئية.';
            $lines[] = '- [الدروس والسلاسل العلمية](' . $this->frontendUrl('lessons') . '): شروح علمية منهجية ودروس مكتوبة.';
            $lines[] = '- [المنشورات والخواطر](' . $this->frontendUrl('posts') . '): فوائد علمية وخواطر إيمانية وتربوية.';
            $lines[] = '- [المكتبة الأزهرية والتراثية](' . $this->frontendUrl('books') . '): أمهات كتب التفسير والحديث والفقه والعقيدة والتزكية للقراءة والبحث الفوري.';
            $lines[] = '- [المصحف الشريف](' . $this->frontendUrl('quran') . '): المصحف كامل بـ ٨ روايات متواترة مع التفسير والتلاوة.';
            $lines[] = '- [اسأل الشيخ والفتاوى المجابة](' . $this->frontendUrl('ask') . '): إرسال الأسئلة العلمية وتصفح الأسئلة المجابة.';
            $lines[] = '- [أدوات المسلم وإذاعة القرآن](' . $this->frontendUrl('tools') . '): مواقيت الصلاة، الأذكار، حاسبة الزكاة، وإذاعة القرآن الكريم.';

            $topics = Topic::all(['slug', 'name']);
            if ($topics->isNotEmpty()) {
                $lines[] = '';
                $lines[] = '## التصنيفات والمواضيع العلمية';
                foreach ($topics as $t) {
                    $lines[] = '- [' . $t->name . '](' . $this->frontendUrl("topics/{$t->slug}") . ')';
                }
            }

            $series = Series::latest('id')->take(25)->get(['id', 'title', 'description']);
            if ($series->isNotEmpty()) {
                $lines[] = '';
                $lines[] = '## أبرز السلاسل العلمية';
                foreach ($series as $sr) {
                    $desc = $sr->description ? ': ' . Str::limit(trim(strip_tags($sr->description)), 120) : '';
                    $lines[] = '- [' . $sr->title . '](' . $this->frontendUrl(Arabic::slugPath('series', $sr->id, $sr->title)) . ')' . $desc;
                }
            }

            $lessons = Lesson::published()->latest('published_at')->take(15)->get(['id', 'title', 'excerpt']);
            if ($lessons->isNotEmpty()) {
                $lines[] = '';
                $lines[] = '## أحدث الدروس المكتوبة';
                foreach ($lessons as $l) {
                    $desc = $l->excerpt ? ': ' . Str::limit(trim($l->excerpt), 120) : '';
                    $lines[] = '- [' . $l->title . '](' . $this->frontendUrl(Arabic::slugPath('lessons', $l->id, $l->title)) . ')' . $desc;
                }
            }

            $books = array_slice($this->loadBooksCatalog(), 0, 20);
            if (! empty($books)) {
                $lines[] = '';
                $lines[] = '## مختارات من المكتبة الأزهرية والتراثية';
                foreach ($books as $b) {
                    if (empty($b['id']) || empty($b['title'])) {
                        continue;
                    }
                    $author = ! empty($b['author']) ? " — {$b['author']}" : '';
                    $lines[] = '- [' . $b['title'] . '](' . $this->frontendUrl(Arabic::slugPath('books', (int) $b['id'], $b['title'])) . ')' . $author;
                }
            }

            $lines[] = '';
            $lines[] = '## التغذيات والخرائط التقنية';
            $lines[] = '- Sitemap Index: ' . $this->frontendUrl('sitemap.xml');
            $lines[] = '- Podcast RSS: ' . $this->frontendUrl('podcast.xml');
            $lines[] = '';

            return implode("\n", $lines);
        });

        return response($md, 200, [
            'Content-Type' => 'text/markdown; charset=UTF-8',
            'Cache-Control' => 'public, max-age=1800, s-maxage=3600',
        ]);
    }

    /** GET /podcast.xml — تغذية بودكاست متوافقة مع Apple Podcasts و Spotify */
    public function podcast(): Response
    {
        $s = Setting::allValues();
        $siteName = $s['site_name'] ?: 'بصائر';
        $speaker = $s['speaker'] ?: $siteName;
        $tagline = $s['tagline'] ?: 'صوتيات وخطب ودروس علمية';
        $siteLink = $this->frontendUrl();
        $feedUrl = url('/podcast.xml');

        $audios = Audio::published()
            ->with('topic', 'series')
            ->latest('published_at')
            ->take(100)
            ->get()
            ->filter(fn (Audio $a) => ! empty($a->srcUrl()));

        $itemsXml = '';
        foreach ($audios as $a) {
            $audioUrl = $a->srcUrl();
            if ($audioUrl && str_starts_with($audioUrl, '/')) {
                $audioUrl = url($audioUrl);
            }
            $link = $this->frontendUrl(Arabic::slugPath('audio', $a->id, $a->title));
            $desc = $a->description ?: ($a->series?->title ? "من سلسلة: {$a->series->title}" : $a->title);
            $pubDate = ($a->published_at ?? $a->created_at ?? now())->toRfc2822String();
            $dur = max(0, (int) $a->duration);

            $itemsXml .= "    <item>\n";
            $itemsXml .= '      <title>' . e($a->title) . "</title>\n";
            $itemsXml .= '      <link>' . e($link) . "</link>\n";
            $itemsXml .= '      <guid isPermaLink="true">' . e($link) . "</guid>\n";
            $itemsXml .= '      <pubDate>' . e($pubDate) . "</pubDate>\n";
            $itemsXml .= '      <description>' . e(Str::limit($desc, 400)) . "</description>\n";
            $itemsXml .= '      <enclosure url="' . e($audioUrl) . '" type="audio/mpeg" length="0" />' . "\n";
            if ($dur > 0) {
                $itemsXml .= '      <itunes:duration>' . $dur . "</itunes:duration>\n";
            }
            $itemsXml .= '      <itunes:author>' . e($speaker) . "</itunes:author>\n";
            $itemsXml .= "      <itunes:explicit>false</itunes:explicit>\n";
            $itemsXml .= "    </item>\n";
        }

        $xml = '<?xml version="1.0" encoding="UTF-8"?>' . "\n";
        $xml .= '<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd" xmlns:atom="http://www.w3.org/2005/Atom">' . "\n";
        $xml .= "  <channel>\n";
        $xml .= '    <title>' . e($siteName . ' — ' . $speaker) . "</title>\n";
        $xml .= '    <link>' . e($siteLink) . "</link>\n";
        $xml .= '    <atom:link href="' . e($feedUrl) . '" rel="self" type="application/rss+xml" />' . "\n";
        $xml .= "    <language>ar</language>\n";
        $xml .= '    <description>' . e($tagline) . "</description>\n";
        $xml .= '    <itunes:author>' . e($speaker) . "</itunes:author>\n";
        $xml .= '    <itunes:summary>' . e($tagline) . "</itunes:summary>\n";
        $xml .= '    <itunes:image href="' . e($this->defaultOgImage()) . '" />' . "\n";
        $xml .= "    <itunes:explicit>false</itunes:explicit>\n";
        $xml .= '    <itunes:category text="Religion &amp; Spirituality"><itunes:category text="Islam" /></itunes:category>' . "\n";
        $xml .= $itemsXml;
        $xml .= "  </channel>\n";
        $xml .= '</rss>';

        return response($xml, 200, [
            'Content-Type' => 'application/rss+xml; charset=UTF-8',
            'Cache-Control' => 'public, max-age=1800, s-maxage=3600',
        ]);
    }

    /** GET /share/{type}/{id} — صفحة بوسوم Open Graph لمعاينات واتساب وفيسبوك وتيليجرام + توجيه تلقائي للواجهة */
    public function share(string $type, int $id)
    {
        $s = Setting::allValues();
        $siteName = $s['site_name'] ?: 'بصائر';
        $title = $siteName;
        $desc = $s['tagline'] ?: '';
        $image = $this->defaultOgImage();
        $ogType = 'article';
        $targetPath = '';

        switch ($type) {
            case 'posts':
                $item = Post::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->excerpt ?: Str::limit(strip_tags((string) $item->body), 180);
                $targetPath = Arabic::slugPath('posts', $id, $item->title);
                break;
            case 'lessons':
                $item = Lesson::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->excerpt ?: Str::limit(strip_tags((string) $item->body), 180);
                $targetPath = Arabic::slugPath('lessons', $id, $item->title);
                break;
            case 'videos':
                $item = Video::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->description ? Str::limit($item->description, 180) : "درس مرئي — {$siteName}";
                if ($item->youtube_id) {
                    $image = "https://i.ytimg.com/vi/{$item->youtube_id}/hqdefault.jpg";
                }
                $ogType = 'video.other';
                $targetPath = Arabic::slugPath('videos', $id, $item->title);
                break;
            case 'audio':
                $item = Audio::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->description ? Str::limit($item->description, 180) : "درس صوتي — {$siteName}";
                $targetPath = Arabic::slugPath('audio', $id, $item->title);
                break;
            case 'series':
                $item = Series::findOrFail($id);
                $title = $item->title;
                $desc = $item->description ? Str::limit($item->description, 180) : "سلسلة علمية — {$siteName}";
                $targetPath = Arabic::slugPath('series', $id, $item->title);
                break;
            default:
                abort(404);
        }

        $targetUrl = $this->frontendUrl($targetPath);

        return response()->view('share', [
            'siteName' => $siteName,
            'title' => $title,
            'description' => $desc,
            'image' => $image,
            'ogType' => $ogType,
            'targetUrl' => $targetUrl,
            'canonicalUrl' => $targetUrl,
        ])->header('Cache-Control', 'public, max-age=300, s-maxage=600');
    }

    /**
     * حقن Meta Tags و Open Graph و JSON-LD و HTML دلالي من السيرفر داخل index.html
     * حتى ترى محركات البحث (Google/Bing) ومحركات الذكاء الاصطناعي (GPTBot/PerplexityBot/ClaudeBot)
     * ومواقع التواصل الاجتماعي المحتوى الكامل فورًا بدون الحاجة لتنفيذ JavaScript.
     */
    public function spa(Request $request): Response|RedirectResponse
    {
        $path = trim(rawurldecode($request->path()), '/');
        $segments = $path === '' ? [] : explode('/', $path);
        $first = $segments[0] ?? '';
        $second = $segments[1] ?? null;

        $extractId = static function (?string $seg): ?int {
            if ($seg === null || $seg === '') {
                return null;
            }

            return preg_match('/^(\d+)(?:-|$)/', $seg, $m) ? (int) $m[1] : null;
        };

        $maybeRedirect = function (string $canonicalPath) use ($path, $request): ?RedirectResponse {
            if ($path !== $canonicalPath) {
                $qs = $request->getQueryString();
                $encodedPath = implode('/', array_map('rawurlencode', explode('/', ltrim($canonicalPath, '/'))));
                $target = $this->frontendUrl($encodedPath) . ($qs ? "?{$qs}" : '');

                return redirect($target, 301)->header('Cache-Control', 'public, max-age=3600, s-maxage=3600');
            }

            return null;
        };

        $s = Setting::allValues();
        $siteName = $s['site_name'] ?: 'بصائر';
        $speaker = $s['speaker'] ?: 'محمود الأزهري';
        $tagline = $s['tagline'] ?: 'المنصة العلمية والدعوية للشيخ محمود الأزهري';
        $origin = $this->frontendUrl();
        $defaultImage = $this->defaultOgImage();

        $meta = [
            'title' => "{$siteName} — المنصة العلمية والدعوية للشيخ {$speaker}",
            'description' => $tagline,
            'canonical' => $this->frontendUrl($path),
            'robots' => 'index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1',
            'og_type' => 'website',
            'image' => $defaultImage,
            'status' => 200,
            'schemas' => [],
            'html' => '',
        ];

        $breadcrumb = function (array $trail) use ($origin, $siteName): array {
            $items = [['@type' => 'ListItem', 'position' => 1, 'name' => $siteName, 'item' => $origin]];
            $pos = 2;
            foreach ($trail as [$name, $url]) {
                $items[] = ['@type' => 'ListItem', 'position' => $pos++, 'name' => $name, 'item' => $url];
            }

            return ['@context' => 'https://schema.org', '@type' => 'BreadcrumbList', 'itemListElement' => $items];
        };

        $personSchema = array_filter([
            '@type' => 'Person',
            'name' => "الشيخ {$speaker}",
            'url' => $this->frontendUrl('about'),
            'sameAs' => ! empty($s['youtube_channel_url']) ? [$s['youtube_channel_url']] : null,
        ]);

        $orgSchema = [
            '@type' => 'Organization',
            'name' => $siteName,
            'url' => $origin,
            'logo' => ['@type' => 'ImageObject', 'url' => $defaultImage],
        ];

        $setNotFound = function () use (&$meta, $siteName): void {
            $meta['status'] = 404;
            $meta['title'] = "الصفحة غير موجودة · {$siteName}";
            $meta['description'] = 'الصفحة المطلوبة غير موجودة أو تم نقلها.';
            $meta['canonical'] = null;
            $meta['robots'] = 'noindex, nofollow';
            $meta['html'] = '<main><h1>الصفحة غير موجودة</h1><p>ربما تغيّر الرابط أو حُذف المحتوى.</p></main>';
        };

        switch ($first) {
            case 'posts':
                if (($itemId = $extractId($second)) !== null) {
                    $item = Post::published()->with('topic')->find($itemId);
                    if (! $item) {
                        $setNotFound();
                        break;
                    }
                    $canonPath = Arabic::slugPath('posts', $item->id, $item->title);
                    if ($redir = $maybeRedirect($canonPath)) {
                        return $redir;
                    }
                    $url = $this->frontendUrl($canonPath);
                    $desc = $item->excerpt ?: Str::limit(strip_tags((string) $item->body), 160);
                    $paragraphs = $item->paragraphs();
                    $wordCount = str_word_count(strip_tags((string) $item->body));

                    $meta['title'] = "{$item->title} · {$siteName}";
                    $meta['description'] = $desc;
                    $meta['canonical'] = $url;
                    $meta['og_type'] = 'article';
                    $meta['schemas'][] = array_filter([
                        '@context' => 'https://schema.org',
                        '@type' => 'Article',
                        'headline' => $item->title,
                        'description' => $desc,
                        'inLanguage' => 'ar',
                        'image' => $defaultImage,
                        'datePublished' => $item->published_at?->toIso8601String(),
                        'dateModified' => $item->updated_at?->toIso8601String(),
                        'articleSection' => $item->topic?->name,
                        'wordCount' => $wordCount > 0 ? $wordCount : null,
                        'author' => $personSchema,
                        'publisher' => $orgSchema,
                        'mainEntityOfPage' => $url,
                    ]);
                    $meta['schemas'][] = $breadcrumb([
                        ['المنشورات', $this->frontendUrl('posts')],
                        [$item->title, $url],
                    ]);
                    $bodyHtml = implode('', array_map(fn ($p) => '<p>' . e($p) . '</p>', $paragraphs));
                    $meta['html'] = '<main><article><h1>' . e($item->title) . '</h1>' . $bodyHtml . '</article></main>';
                } else {
                    $meta['title'] = "المنشورات والخواطر · {$siteName}";
                    $meta['description'] = "تصفّح أحدث المنشورات والخواطر الإيمانية والفوائد العلمية للشيخ {$speaker} على منصة {$siteName}.";
                    $meta['schemas'][] = $breadcrumb([['المنشورات', $this->frontendUrl('posts')]]);
                    $recent = Post::published()->latest('published_at')->take(12)->get(['id', 'title', 'excerpt']);
                    $links = $recent->map(fn ($p) => '<li><a href="/' . e(Arabic::slugPath('posts', $p->id, $p->title)) . '">' . e($p->title) . '</a></li>')->implode('');
                    $meta['html'] = '<main><h1>المنشورات والخواطر</h1><ul>' . $links . '</ul></main>';
                }
                break;

            case 'lessons':
                if (($itemId = $extractId($second)) !== null) {
                    $item = Lesson::published()->with('topic', 'series')->find($itemId);
                    if (! $item) {
                        $setNotFound();
                        break;
                    }
                    $canonPath = Arabic::slugPath('lessons', $item->id, $item->title);
                    if ($redir = $maybeRedirect($canonPath)) {
                        return $redir;
                    }
                    $url = $this->frontendUrl($canonPath);
                    $desc = $item->excerpt ?: Str::limit(strip_tags((string) $item->body), 160);
                    $paragraphs = $item->paragraphs();

                    $meta['title'] = "{$item->title} · {$siteName}";
                    $meta['description'] = $desc;
                    $meta['canonical'] = $url;
                    $meta['og_type'] = 'article';
                    $meta['schemas'][] = array_filter([
                        '@context' => 'https://schema.org',
                        '@type' => 'Article',
                        'headline' => $item->title,
                        'description' => $desc,
                        'inLanguage' => 'ar',
                        'image' => $defaultImage,
                        'datePublished' => $item->published_at?->toIso8601String(),
                        'dateModified' => $item->updated_at?->toIso8601String(),
                        'articleSection' => $item->topic?->name,
                        'author' => $personSchema,
                        'publisher' => $orgSchema,
                        'mainEntityOfPage' => $url,
                    ]);
                    $meta['schemas'][] = $breadcrumb([
                        ['الدروس والسلاسل', $this->frontendUrl('lessons')],
                        [$item->title, $url],
                    ]);
                    $bodyHtml = implode('', array_map(fn ($p) => '<p>' . e($p) . '</p>', $paragraphs));
                    $meta['html'] = '<main><article><h1>' . e($item->title) . '</h1>' . $bodyHtml . '</article></main>';
                } else {
                    $meta['title'] = "الدروس والسلاسل العلمية · {$siteName}";
                    $meta['description'] = "شروح منهجية وسلاسل علمية ودروس مكتوبة للشيخ {$speaker} في العقيدة والفقه والتفسير والتزكية.";
                    $meta['schemas'][] = $breadcrumb([['الدروس والسلاسل', $this->frontendUrl('lessons')]]);
                    $recent = Lesson::published()->latest('published_at')->take(12)->get(['id', 'title']);
                    $links = $recent->map(fn ($l) => '<li><a href="/' . e(Arabic::slugPath('lessons', $l->id, $l->title)) . '">' . e($l->title) . '</a></li>')->implode('');
                    $meta['html'] = '<main><h1>الدروس والسلاسل العلمية</h1><ul>' . $links . '</ul></main>';
                }
                break;

            case 'videos':
                if (($itemId = $extractId($second)) !== null) {
                    $item = Video::published()->with('topic', 'series')->find($itemId);
                    if (! $item) {
                        $setNotFound();
                        break;
                    }
                    $canonPath = Arabic::slugPath('videos', $item->id, $item->title);
                    if ($redir = $maybeRedirect($canonPath)) {
                        return $redir;
                    }
                    $url = $this->frontendUrl($canonPath);
                    $desc = $item->description ? Str::limit($item->description, 160) : "درس مرئي بعنوان {$item->title} — الشيخ {$speaker}.";
                    $thumb = $item->youtube_id ? "https://i.ytimg.com/vi/{$item->youtube_id}/hqdefault.jpg" : $defaultImage;

                    $meta['title'] = "{$item->title} · {$siteName}";
                    $meta['description'] = $desc;
                    $meta['canonical'] = $url;
                    $meta['og_type'] = 'video.other';
                    $meta['image'] = $thumb;
                    $meta['schemas'][] = array_filter([
                        '@context' => 'https://schema.org',
                        '@type' => 'VideoObject',
                        'name' => $item->title,
                        'description' => $desc,
                        'inLanguage' => 'ar',
                        'uploadDate' => $item->published_at?->toIso8601String(),
                        'duration' => $this->isoDuration($item->duration),
                        'thumbnailUrl' => $thumb,
                        'embedUrl' => $item->youtube_id ? "https://www.youtube-nocookie.com/embed/{$item->youtube_id}" : null,
                        'contentUrl' => $item->youtube_id ? "https://www.youtube.com/watch?v={$item->youtube_id}" : null,
                        'author' => $personSchema,
                        'publisher' => $orgSchema,
                    ]);
                    $meta['schemas'][] = $breadcrumb([
                        ['المرئيات', $this->frontendUrl('videos')],
                        [$item->title, $url],
                    ]);
                    $meta['html'] = '<main><article><h1>' . e($item->title) . '</h1><p>' . e($desc) . '</p></article></main>';
                } else {
                    $meta['title'] = "المرئيات · {$siteName}";
                    $meta['description'] = "مكتبة المرئيات والخطب والدروس المصورة للشيخ {$speaker} على منصة {$siteName}.";
                    $meta['schemas'][] = $breadcrumb([['المرئيات', $this->frontendUrl('videos')]]);
                    $recent = Video::published()->latest('published_at')->take(12)->get(['id', 'title']);
                    $links = $recent->map(fn ($v) => '<li><a href="/' . e(Arabic::slugPath('videos', $v->id, $v->title)) . '">' . e($v->title) . '</a></li>')->implode('');
                    $meta['html'] = '<main><h1>المرئيات</h1><ul>' . $links . '</ul></main>';
                }
                break;

            case 'audio':
                if (($itemId = $extractId($second)) !== null) {
                    $item = Audio::published()->with('topic', 'series')->find($itemId);
                    if (! $item) {
                        $setNotFound();
                        break;
                    }
                    $canonPath = Arabic::slugPath('audio', $item->id, $item->title);
                    if ($redir = $maybeRedirect($canonPath)) {
                        return $redir;
                    }
                    $url = $this->frontendUrl($canonPath);
                    $desc = $item->description ? Str::limit($item->description, 160) : "درس صوتي بعنوان {$item->title} — الشيخ {$speaker}.";

                    $meta['title'] = "{$item->title} · {$siteName}";
                    $meta['description'] = $desc;
                    $meta['canonical'] = $url;
                    $meta['og_type'] = 'music.song';
                    $meta['schemas'][] = array_filter([
                        '@context' => 'https://schema.org',
                        '@type' => 'AudioObject',
                        'name' => $item->title,
                        'description' => $desc,
                        'inLanguage' => 'ar',
                        'datePublished' => $item->published_at?->toIso8601String(),
                        'duration' => $this->isoDuration($item->duration),
                        'contentUrl' => $item->srcUrl() ?: null,
                        'encodingFormat' => 'audio/mpeg',
                        'author' => $personSchema,
                        'publisher' => $orgSchema,
                    ]);
                    $meta['schemas'][] = $breadcrumb([
                        ['الصوتيات', $this->frontendUrl('audio')],
                        [$item->title, $url],
                    ]);
                    $meta['html'] = '<main><article><h1>' . e($item->title) . '</h1><p>' . e($desc) . '</p></article></main>';
                } else {
                    $meta['title'] = "المكتبة الصوتية · {$siteName}";
                    $meta['description'] = "استمع وحمّل خطب الجمعة والدروس والمحاضرات الصوتية MP3 للشيخ {$speaker}.";
                    $meta['schemas'][] = $breadcrumb([['الصوتيات', $this->frontendUrl('audio')]]);
                    $recent = Audio::published()->latest('published_at')->take(12)->get(['id', 'title']);
                    $links = $recent->map(fn ($a) => '<li><a href="/' . e(Arabic::slugPath('audio', $a->id, $a->title)) . '">' . e($a->title) . '</a></li>')->implode('');
                    $meta['html'] = '<main><h1>المكتبة الصوتية</h1><ul>' . $links . '</ul></main>';
                }
                break;

            case 'series':
                if (($itemId = $extractId($second)) !== null) {
                    $sr = Series::with('topic')->find($itemId);
                    if (! $sr) {
                        $setNotFound();
                        break;
                    }
                    $canonPath = Arabic::slugPath('series', $sr->id, $sr->title);
                    if ($redir = $maybeRedirect($canonPath)) {
                        return $redir;
                    }
                    $url = $this->frontendUrl($canonPath);
                    $desc = $sr->description ?: "سلسلة علمية بعنوان {$sr->title} للشيخ {$speaker}.";

                    $meta['title'] = "{$sr->title} · {$siteName}";
                    $meta['description'] = Str::limit($desc, 160);
                    $meta['canonical'] = $url;
                    $meta['schemas'][] = [
                        '@context' => 'https://schema.org',
                        '@type' => 'Course',
                        'name' => $sr->title,
                        'description' => $desc,
                        'inLanguage' => 'ar',
                        'provider' => $orgSchema,
                        'instructor' => $personSchema,
                        'url' => $url,
                    ];
                    $meta['schemas'][] = $breadcrumb([
                        ['الدروس والسلاسل', $this->frontendUrl('lessons')],
                        [$sr->title, $url],
                    ]);
                    $meta['html'] = '<main><article><h1>' . e($sr->title) . '</h1><p>' . e($desc) . '</p></article></main>';
                } else {
                    $setNotFound();
                }
                break;

            case 'topics':
                if ($second !== null) {
                    $topic = Topic::where('slug', $second)->first();
                    if (! $topic) {
                        $setNotFound();
                        break;
                    }
                    $url = $this->frontendUrl("topics/{$topic->slug}");
                    $desc = "جميع الدروس والصوتيات والمرئيات والمنشورات في موضوع {$topic->name} للشيخ {$speaker}.";

                    $meta['title'] = "{$topic->name} · {$siteName}";
                    $meta['description'] = $desc;
                    $meta['canonical'] = $url;
                    $meta['schemas'][] = [
                        '@context' => 'https://schema.org',
                        '@type' => 'CollectionPage',
                        'name' => $topic->name,
                        'description' => $desc,
                        'inLanguage' => 'ar',
                        'url' => $url,
                    ];
                    $meta['schemas'][] = $breadcrumb([[$topic->name, $url]]);
                    $meta['html'] = '<main><h1>' . e($topic->name) . '</h1><p>' . e($desc) . '</p></main>';
                } else {
                    $setNotFound();
                }
                break;

            case 'books':
                if (($bookId = $extractId($second)) !== null) {
                    $book = null;
                    foreach ($this->loadBooksCatalog() as $b) {
                        if ((int) ($b['id'] ?? 0) === $bookId) {
                            $book = $b;
                            break;
                        }
                    }
                    if (! $book) {
                        $setNotFound();
                        break;
                    }
                    $canonPath = Arabic::slugPath('books', $bookId, $book['title'] ?? '');
                    if ($redir = $maybeRedirect($canonPath)) {
                        return $redir;
                    }
                    $url = $this->frontendUrl($canonPath);
                    $author = $book['author'] ?? '';
                    $cat = $book['category_name'] ?? 'المكتبة التراثية';
                    $desc = trim("{$book['title']} — تأليف {$author} ({$cat}). قراءة وبحث فوري في المكتبة الأزهرية والتراثية على منصة {$siteName}.");

                    $meta['title'] = "{$book['title']} · المكتبة الأزهرية · {$siteName}";
                    $meta['description'] = Str::limit($desc, 160);
                    $meta['canonical'] = $url;
                    $meta['og_type'] = 'book';
                    $meta['schemas'][] = array_filter([
                        '@context' => 'https://schema.org',
                        '@type' => 'Book',
                        'name' => $book['title'],
                        'author' => $author ? ['@type' => 'Person', 'name' => $author] : null,
                        'inLanguage' => 'ar',
                        'genre' => $cat,
                        'numberOfPages' => ! empty($book['page_count']) ? (int) $book['page_count'] : null,
                        'url' => $url,
                        'publisher' => $orgSchema,
                    ]);
                    $meta['schemas'][] = $breadcrumb([
                        ['المكتبة الأزهرية والتراثية', $this->frontendUrl('books')],
                        [$book['title'], $url],
                    ]);
                    $meta['html'] = '<main><article><h1>' . e($book['title']) . '</h1><p>' . e($desc) . '</p></article></main>';
                } else {
                    $meta['title'] = "المكتبة الأزهرية والتراثية · {$siteName}";
                    $meta['description'] = "تصفّح وابحث في أمهات الكتب الأزهرية والتراثية في التفسير والحديث والفقه والعقيدة والتزكية مجانًا على منصة {$siteName}.";
                    $meta['schemas'][] = $breadcrumb([['المكتبة الأزهرية والتراثية', $this->frontendUrl('books')]]);
                    $books = array_slice($this->loadBooksCatalog(), 0, 20);
                    $links = implode('', array_map(fn ($b) => '<li><a href="/' . e(Arabic::slugPath('books', (int) $b['id'], $b['title'] ?? '')) . '">' . e($b['title'] ?? '') . '</a></li>', $books));
                    $meta['html'] = '<main><h1>المكتبة الأزهرية والتراثية</h1><ul>' . $links . '</ul></main>';
                }
                break;

            case 'quran':
                if (($surahNum = $extractId($second)) !== null && isset(self::SURAHS[$surahNum])) {
                    $surahName = self::SURAHS[$surahNum];
                    $canonPath = Arabic::slugPath('quran', $surahNum, "سورة {$surahName}");
                    if ($redir = $maybeRedirect($canonPath)) {
                        return $redir;
                    }
                    $url = $this->frontendUrl($canonPath);
                    $desc = "اقرأ واستمع إلى سورة {$surahName} كاملة من المصحف الشريف بـ ٨ روايات متواترة مع التفسير الميسر والبحث الفوري على منصة {$siteName}.";

                    $meta['title'] = "سورة {$surahName} — المصحف الشريف · {$siteName}";
                    $meta['description'] = $desc;
                    $meta['canonical'] = $url;
                    $meta['schemas'][] = $breadcrumb([
                        ['المصحف الشريف', $this->frontendUrl('quran')],
                        ["سورة {$surahName}", $url],
                    ]);
                    $meta['html'] = '<main><h1>سورة ' . e($surahName) . '</h1><p>' . e($desc) . '</p></main>';
                } else {
                    $meta['title'] = "المصحف الشريف بـ ٨ روايات وتفسير · {$siteName}";
                    $meta['description'] = "تصفّح المصحف الشريف كاملًا بـ ٨ روايات متواترة (حفص، ورش، قالون، الدوري وغيرها) مع التفسير والتلاوة الصوتية على منصة {$siteName}.";
                    $meta['schemas'][] = $breadcrumb([['المصحف الشريف', $this->frontendUrl('quran')]]);
                    $surahLinks = '';
                    foreach (self::SURAHS as $num => $name) {
                        $surahLinks .= '<li><a href="/' . e(Arabic::slugPath('quran', $num, "سورة {$name}")) . '">سورة ' . e($name) . '</a></li>';
                    }
                    $meta['html'] = '<main><h1>المصحف الشريف</h1><ul>' . $surahLinks . '</ul></main>';
                }
                break;

            case 'tools':
                $meta['title'] = "أدوات المسلم وإذاعة القرآن · {$siteName}";
                $meta['description'] = "مواقيت الصلاة الدقيقة، أذكار الصباح والمساء، السبحة الإلكترونية، حاسبة الزكاة، وبث مباشر لإذاعة القرآن الكريم.";
                $meta['schemas'][] = $breadcrumb([['أدوات المسلم', $this->frontendUrl('tools')]]);
                $meta['html'] = '<main><h1>أدوات المسلم وإذاعة القرآن</h1><p>' . e($meta['description']) . '</p></main>';
                break;

            case 'ask':
                $url = $this->frontendUrl('ask');
                $meta['title'] = "اسأل الشيخ والفتاوى المجابة · {$siteName}";
                $meta['description'] = "أرسل سؤالك العلمي إلى الشيخ {$speaker} وتصفّح الأسئلة العلمية والشرعية المجابة على منصة {$siteName}.";
                $meta['schemas'][] = $breadcrumb([['اسأل الشيخ', $url]]);

                $faqHtml = '';
                if (Schema::hasTable('questions') && Schema::hasColumn('questions', 'is_public')) {
                    $publicQs = Question::where('is_public', true)
                        ->whereNotNull('answer')
                        ->where('answer', '!=', '')
                        ->latest('answered_at')
                        ->take(30)
                        ->get();

                    if ($publicQs->isNotEmpty()) {
                        $faqEntities = [];
                        foreach ($publicQs as $q) {
                            $faqEntities[] = [
                                '@type' => 'Question',
                                'name' => Str::limit(trim($q->body), 240),
                                'acceptedAnswer' => [
                                    '@type' => 'Answer',
                                    'text' => trim((string) $q->answer),
                                    'author' => $personSchema,
                                    'dateCreated' => $q->answered_at?->toIso8601String(),
                                ],
                            ];
                            $faqHtml .= '<article><h2>' . e($q->body) . '</h2><p>' . e((string) $q->answer) . '</p></article>';
                        }
                        $meta['schemas'][] = [
                            '@context' => 'https://schema.org',
                            '@type' => 'FAQPage',
                            'mainEntity' => $faqEntities,
                        ];
                    }
                }
                $meta['html'] = '<main><h1>اسأل الشيخ والأسئلة المجابة</h1><p>' . e($meta['description']) . '</p>' . $faqHtml . '</main>';
                break;

            case 'about':
                $url = $this->frontendUrl('about');
                $meta['title'] = "عن الشيخ {$speaker} ومنصة {$siteName} · {$siteName}";
                $meta['description'] = "التعريف بالشيخ {$speaker} والمنهج العلمي والدعوي لمنصة {$siteName}، ومصادر المكتبة الأزهرية والتراثية.";
                $meta['schemas'][] = [
                    '@context' => 'https://schema.org',
                    '@type' => 'AboutPage',
                    'name' => $meta['title'],
                    'description' => $meta['description'],
                    'url' => $url,
                    'inLanguage' => 'ar',
                    'mainEntity' => $personSchema,
                ];
                $meta['schemas'][] = $breadcrumb([['عن الشيخ والمنصة', $url]]);
                $meta['html'] = '<main><h1>عن الشيخ ' . e($speaker) . ' ومنصة ' . e($siteName) . '</h1><p>' . e($meta['description']) . '</p></main>';
                break;

            case 'explore':
                $meta['robots'] = 'noindex, follow';
                $meta['canonical'] = null;
                break;

            default:
                $setNotFound();
                break;
        }

        $cacheControl = $meta['status'] === 404
            ? 'no-cache, no-store, must-revalidate'
            : 'public, max-age=60, s-maxage=120';

        return response($this->injectIntoIndexHtml($meta), $meta['status'], [
            'Content-Type' => 'text/html; charset=UTF-8',
            'Cache-Control' => $cacheControl,
        ]);
    }

    private function injectIntoIndexHtml(array $meta): string
    {
        $candidates = [
            dirname(base_path()) . '/public_html/index.html',
            base_path('../dist/index.html'),
            base_path('../index.html'),
            public_path('index.html'),
        ];

        $html = null;
        foreach ($candidates as $file) {
            if (is_file($file)) {
                $html = (string) file_get_contents($file);
                break;
            }
        }

        if (! $html) {
            $html = '<!doctype html><html lang="ar" dir="rtl"><head><meta charset="UTF-8"><title>بصائر</title></head><body><div id="app"></div></body></html>';
        }

        $title = e($meta['title']);
        $desc = e($meta['description']);
        $canonical = $meta['canonical'] ? e($meta['canonical']) : null;
        $robots = e($meta['robots']);
        $ogType = e($meta['og_type']);
        $image = e($meta['image']);

        $html = preg_replace('/<title>.*?<\/title>/is', "<title>{$title}</title>", $html, 1) ?? $html;

        $replaceOrAppendMeta = function (string $doc, string $pattern, string $tag): string {
            if (preg_match($pattern, $doc)) {
                return preg_replace($pattern, $tag, $doc, 1) ?? $doc;
            }

            return str_replace('</head>', "    {$tag}\n  </head>", $doc);
        };

        $html = $replaceOrAppendMeta($html, '/<meta\s+name="description"[^>]*>/i', "<meta name=\"description\" content=\"{$desc}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+name="robots"[^>]*>/i', "<meta name=\"robots\" content=\"{$robots}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+property="og:type"[^>]*>/i', "<meta property=\"og:type\" content=\"{$ogType}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+property="og:title"[^>]*>/i', "<meta property=\"og:title\" content=\"{$title}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+property="og:description"[^>]*>/i', "<meta property=\"og:description\" content=\"{$desc}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+property="og:image"[^>]*>/i', "<meta property=\"og:image\" content=\"{$image}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+name="twitter:title"[^>]*>/i', "<meta name=\"twitter:title\" content=\"{$title}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+name="twitter:description"[^>]*>/i', "<meta name=\"twitter:description\" content=\"{$desc}\" />");
        $html = $replaceOrAppendMeta($html, '/<meta\s+name="twitter:image"[^>]*>/i', "<meta name=\"twitter:image\" content=\"{$image}\" />");

        if ($canonical !== null) {
            $html = $replaceOrAppendMeta($html, '/<meta\s+property="og:url"[^>]*>/i', "<meta property=\"og:url\" content=\"{$canonical}\" />");
            $html = $replaceOrAppendMeta($html, '/<link\s+rel="canonical"[^>]*>/i', "<link rel=\"canonical\" href=\"{$canonical}\" />");
        } else {
            $html = preg_replace('/\s*<meta\s+property="og:url"[^>]*>\s*/i', "\n", $html) ?? $html;
            $html = preg_replace('/\s*<link\s+rel="canonical"[^>]*>\s*/i', "\n", $html) ?? $html;
        }

        if (! empty($meta['schemas'])) {
            $scripts = '';
            foreach ($meta['schemas'] as $idx => $schema) {
                $json = json_encode($schema, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
                if ($json) {
                    $scripts .= "    <script type=\"application/ld+json\" id=\"basaer-ssr-ld-{$idx}\">{$json}</script>\n";
                }
            }
            $html = str_replace('</head>', $scripts . '  </head>', $html);
        }

        if (! empty($meta['html'])) {
            $html = preg_replace('/<div\s+id="app"><\/div>/i', '<div id="app">' . $meta['html'] . '</div>', $html, 1) ?? $html;
        }

        return $html;
    }
}
