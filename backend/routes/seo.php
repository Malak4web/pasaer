<?php

use App\Http\Controllers\SeoController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| مسارات SEO / AEO / GEO العامّة (بدون Session أو Cookies أو CSRF)
|--------------------------------------------------------------------------
| فصل هذه المسارات عن middleware مجموعة web يمنع إنشاء جلسات في MySQL
| لكل طلب زاحف أو بوت ذكاء اصطناعي، ويتيح للـ CDN تخزينها مؤقتاً بأمان.
*/

Route::get('robots.txt', [SeoController::class, 'robots'])->name('seo.robots');
Route::get('sitemap.xml', [SeoController::class, 'sitemap'])->name('seo.sitemap');
Route::get('sitemap-{section}.xml', [SeoController::class, 'sitemapSection'])
    ->whereIn('section', ['pages', 'videos', 'audios', 'lessons', 'posts', 'books'])
    ->name('seo.sitemap.section');
Route::get('llms.txt', [SeoController::class, 'llms'])->name('seo.llms');
Route::get('podcast.xml', [SeoController::class, 'podcast'])->name('seo.podcast');
Route::get('share/{type}/{id}', [SeoController::class, 'share'])
    ->whereIn('type', ['posts', 'lessons', 'videos', 'audio', 'series'])
    ->whereNumber('id')
    ->name('seo.share');

// حقن Meta + JSON-LD + HTML دلالي من السيرفر لصفحات الواجهة (SEO / AEO / GEO)
Route::get('{spaPath}', [SeoController::class, 'spa'])
    ->where('spaPath', '^(posts|lessons|videos|audio|series|books|topics|quran|tools|ask|about|explore)(/.*)?$')
    ->name('seo.spa');
