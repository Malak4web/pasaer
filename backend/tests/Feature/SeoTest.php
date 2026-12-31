<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class SeoTest extends TestCase
{
    use RefreshDatabase;

    public function test_robots_txt_allows_ai_bots_and_disallows_private_routes(): void
    {
        $response = $this->get('/robots.txt');

        $response->assertOk();
        $response->assertSee('User-agent: OAI-SearchBot', false);
        $response->assertSee('User-agent: PerplexityBot', false);
        $response->assertSee('Disallow: /notebook', false);
        $response->assertSee('Disallow: /account', false);
        $response->assertSee('Disallow: /search', false);
        $response->assertSee('Sitemap:', false);
    }

    public function test_sitemap_index_and_pages_section_return_valid_xml(): void
    {
        $index = $this->get('/sitemap.xml');
        $index->assertOk();
        $index->assertSee('<sitemapindex', false);
        $index->assertSee('sitemap-pages.xml', false);

        $pages = $this->get('/sitemap-pages.xml');
        $pages->assertOk();
        $pages->assertSee('<urlset', false);
        $pages->assertSee('/about', false);
        $pages->assertSee('/quran/1-', false);
        $pages->assertSee('/quran/114-', false);
    }

    public function test_llms_txt_returns_markdown_overview(): void
    {
        $response = $this->get('/llms.txt');

        $response->assertOk();
        $response->assertSee('بصائر', false);
        $response->assertSee('Sitemap Index:', false);
    }

    public function test_ssr_spa_returns_real_404_for_missing_content(): void
    {
        $response = $this->get('/posts/999999');

        $response->assertStatus(404);
        $response->assertSee('noindex, nofollow', false);
        $response->assertDontSee('rel="canonical"', false);
        $this->assertStringContainsString('no-store', (string) $response->headers->get('Cache-Control'));
    }

    public function test_ssr_spa_injects_meta_and_schema_for_about_and_surah(): void
    {
        $about = $this->get('/about');
        $about->assertOk();
        $about->assertSee('AboutPage', false);
        $about->assertSee('BreadcrumbList', false);
        $about->assertCookieMissing('basaer-session');
        $this->assertStringContainsString('public', (string) $about->headers->get('Cache-Control'));

        // Bare surah ID redirects 301 to RFC-compliant percent-encoded slugged URL
        $redir = $this->get('/quran/2');
        $redir->assertStatus(301);
        $location = (string) $redir->headers->get('Location');
        $this->assertMatchesRegularExpression('/^[\x20-\x7E]+$/', $location);
        $this->assertStringContainsString('/quran/2-', $location);

        $surah = $this->get('/quran/2-سورة-البقرة');
        $surah->assertOk();
        $surah->assertSee('سورة البقرة', false);
    }

    public function test_seo_endpoints_are_stateless_and_cacheable(): void
    {
        foreach (['/robots.txt', '/sitemap.xml', '/llms.txt', '/podcast.xml'] as $path) {
            $res = $this->get($path);
            $res->assertOk();
            $res->assertCookieMissing('basaer-session');
            $res->assertCookieMissing('XSRF-TOKEN');
            $this->assertStringContainsString('public', (string) $res->headers->get('Cache-Control'));
        }
    }

    public function test_public_questions_api_endpoint_works(): void
    {
        $response = $this->getJson('/api/questions/public');

        $response->assertOk();
        $response->assertJsonStructure(['data', 'meta' => ['page', 'lastPage', 'total']]);
    }

    public function test_podcast_rss_returns_valid_xml(): void
    {
        $response = $this->get('/podcast.xml');

        $response->assertOk();
        $response->assertSee('<rss version="2.0"', false);
    }
}
