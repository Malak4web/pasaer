<?php

namespace App\Http\Controllers;

use App\Models\Audio;
use App\Models\Lesson;
use App\Models\Post;
use App\Models\Series;
use App\Models\Setting;
use App\Models\Topic;
use App\Models\Video;
use Illuminate\Http\Response;
use Illuminate\Support\Str;

/**
 * مسارات النمو والانتشار: خريطة الموقع Sitemap، بودكاست RSS، وصفحات المشاركة بوسوم Open Graph.
 */
class SeoController extends Controller
{
    private function frontendUrl(string $path = ''): string
    {
        $base = rtrim((string) config('app.frontend_url', config('app.url')), '/');

        return $base . ($path ? '/' . ltrim($path, '/') : '');
    }

    /** GET /robots.txt */
    public function robots(): Response
    {
        $sitemapUrl = $this->frontendUrl('sitemap.xml');
        $body = implode("\n", [
            'User-agent: *',
            'Allow: /',
            'Disallow: /admin',
            'Disallow: /login',
            'Disallow: /api/',
            'Disallow: /saved',
            '',
            "Sitemap: {$sitemapUrl}",
            '',
        ]);

        return response($body, 200, ['Content-Type' => 'text/plain; charset=UTF-8']);
    }

    /** GET /sitemap.xml */
    public function sitemap(): Response
    {
        $urls = [
            ['loc' => $this->frontendUrl(), 'priority' => '1.0', 'changefreq' => 'daily'],
            ['loc' => $this->frontendUrl('videos'), 'priority' => '0.9', 'changefreq' => 'daily'],
            ['loc' => $this->frontendUrl('audio'), 'priority' => '0.9', 'changefreq' => 'daily'],
            ['loc' => $this->frontendUrl('lessons'), 'priority' => '0.9', 'changefreq' => 'weekly'],
            ['loc' => $this->frontendUrl('posts'), 'priority' => '0.9', 'changefreq' => 'daily'],
            ['loc' => $this->frontendUrl('books'), 'priority' => '0.8', 'changefreq' => 'weekly'],
            ['loc' => $this->frontendUrl('quran'), 'priority' => '0.9', 'changefreq' => 'monthly'],
            ['loc' => $this->frontendUrl('tools'), 'priority' => '0.8', 'changefreq' => 'monthly'],
        ];

        foreach (Topic::all(['slug', 'updated_at']) as $t) {
            $urls[] = ['loc' => $this->frontendUrl("topics/{$t->slug}"), 'lastmod' => $t->updated_at?->toAtomString(), 'priority' => '0.7'];
        }
        foreach (Series::all(['id', 'updated_at']) as $s) {
            $urls[] = ['loc' => $this->frontendUrl("series/{$s->id}"), 'lastmod' => $s->updated_at?->toAtomString(), 'priority' => '0.8'];
        }
        foreach (Video::published()->latest('published_at')->take(500)->get(['id', 'updated_at']) as $v) {
            $urls[] = ['loc' => $this->frontendUrl("videos/{$v->id}"), 'lastmod' => $v->updated_at?->toAtomString(), 'priority' => '0.8'];
        }
        foreach (Audio::published()->latest('published_at')->take(500)->get(['id', 'updated_at']) as $a) {
            $urls[] = ['loc' => $this->frontendUrl("audio/{$a->id}"), 'lastmod' => $a->updated_at?->toAtomString(), 'priority' => '0.8'];
        }
        foreach (Lesson::published()->latest('published_at')->take(500)->get(['id', 'updated_at']) as $l) {
            $urls[] = ['loc' => $this->frontendUrl("lessons/{$l->id}"), 'lastmod' => $l->updated_at?->toAtomString(), 'priority' => '0.8'];
        }
        foreach (Post::published()->latest('published_at')->take(500)->get(['id', 'updated_at']) as $p) {
            $urls[] = ['loc' => $this->frontendUrl("posts/{$p->id}"), 'lastmod' => $p->updated_at?->toAtomString(), 'priority' => '0.7'];
        }

        // تضمين كتب المكتبة الأزهرية والتراثية في خريطة الموقع
        $catalogPath = base_path('database/data/azhari_turath_books.json');
        if (is_file($catalogPath)) {
            $catalog = json_decode((string) file_get_contents($catalogPath), true);
            foreach ($catalog['books'] ?? [] as $b) {
                if (! empty($b['id'])) {
                    $urls[] = ['loc' => $this->frontendUrl("books/{$b['id']}"), 'priority' => '0.7', 'changefreq' => 'monthly'];
                }
            }
        }

        $xml = '<?xml version="1.0" encoding="UTF-8"?>' . "\n";
        $xml .= '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">' . "\n";
        foreach ($urls as $u) {
            $xml .= "  <url>\n";
            $xml .= '    <loc>' . e($u['loc']) . "</loc>\n";
            if (! empty($u['lastmod'])) {
                $xml .= '    <lastmod>' . e($u['lastmod']) . "</lastmod>\n";
            }
            if (! empty($u['changefreq'])) {
                $xml .= '    <changefreq>' . e($u['changefreq']) . "</changefreq>\n";
            }
            if (! empty($u['priority'])) {
                $xml .= '    <priority>' . e($u['priority']) . "</priority>\n";
            }
            $xml .= "  </url>\n";
        }
        $xml .= '</urlset>';

        return response($xml, 200, ['Content-Type' => 'application/xml; charset=UTF-8']);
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
            ->filter(fn (Audio $a) => ! empty($a->streamUrl()));

        $itemsXml = '';
        foreach ($audios as $a) {
            $audioUrl = $a->streamUrl();
            if ($audioUrl && str_starts_with($audioUrl, '/')) {
                $audioUrl = url($audioUrl);
            }
            $link = $this->frontendUrl("audio/{$a->id}");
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
            $itemsXml .= '      <itunes:explicit>false</itunes:explicit>' . "\n";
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
        $xml .= "    <itunes:explicit>false</itunes:explicit>\n";
        $xml .= '    <itunes:category text="Religion &amp; Spirituality"><itunes:category text="Islam" /></itunes:category>' . "\n";
        $xml .= $itemsXml;
        $xml .= "  </channel>\n";
        $xml .= '</rss>';

        return response($xml, 200, ['Content-Type' => 'application/rss+xml; charset=UTF-8']);
    }

    /** GET /share/{type}/{id} — صفحة بوسوم Open Graph لمعاينات واتساب وفيسبوك وتيليجرام + توجيه تلقائي للواجهة */
    public function share(string $type, int $id)
    {
        $s = Setting::allValues();
        $siteName = $s['site_name'] ?: 'بصائر';
        $title = $siteName;
        $desc = $s['tagline'] ?: '';
        $image = null;
        $ogType = 'article';
        $targetPath = '';

        switch ($type) {
            case 'posts':
                $item = Post::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->excerpt ?: Str::limit(strip_tags($item->body), 180);
                $targetPath = "posts/{$id}";
                break;
            case 'lessons':
                $item = Lesson::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->excerpt ?: Str::limit(strip_tags($item->body), 180);
                $targetPath = "lessons/{$id}";
                break;
            case 'videos':
                $item = Video::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->description ? Str::limit($item->description, 180) : "درس مرئي — {$siteName}";
                $image = $item->youtube_id ? "https://i.ytimg.com/vi/{$item->youtube_id}/hqdefault.jpg" : null;
                $ogType = 'video.other';
                $targetPath = "videos/{$id}";
                break;
            case 'audio':
                $item = Audio::published()->findOrFail($id);
                $title = $item->title;
                $desc = $item->description ? Str::limit($item->description, 180) : "درس صوتي — {$siteName}";
                $targetPath = "audio/{$id}";
                break;
            case 'series':
                $item = Series::findOrFail($id);
                $title = $item->title;
                $desc = $item->description ? Str::limit($item->description, 180) : "سلسلة علمية — {$siteName}";
                $targetPath = "series/{$id}";
                break;
            default:
                abort(404);
        }

        return view('share', [
            'siteName' => $siteName,
            'title' => $title,
            'description' => $desc,
            'image' => $image,
            'ogType' => $ogType,
            'targetUrl' => $this->frontendUrl($targetPath),
            'canonicalUrl' => url("/share/{$type}/{$id}"),
        ]);
    }
}
