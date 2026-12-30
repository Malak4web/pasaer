<?php

use App\Http\Controllers\Admin\AudioController;
use App\Http\Controllers\Admin\AuthController;
use App\Http\Controllers\Admin\DashboardController;
use App\Http\Controllers\Admin\LessonController;
use App\Http\Controllers\Admin\PostController;
use App\Http\Controllers\Admin\QuestionController;
use App\Http\Controllers\Admin\ReaderController;
use App\Http\Controllers\Admin\SeriesController;
use App\Http\Controllers\Admin\SettingController;
use App\Http\Controllers\Admin\TopicController;
use App\Http\Controllers\Admin\UserController;
use App\Http\Controllers\Admin\VideoController;
use App\Http\Controllers\SeoController;
use Illuminate\Support\Facades\Route;

Route::redirect('/', '/admin');

// التحقق من جلسة المدير للواجهة الأمامية (لتفعيل الميزات التجريبية للمدير فقط)
Route::get('api/admin-session', [AuthController::class, 'sessionStatus'])->middleware('throttle:60,1');

// النمو والانتشار: robots.txt، خريطة الموقع المقسّمة، llms.txt، البودكاست RSS، ومعاينات المشاركة Open Graph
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

Route::prefix('admin')->name('admin.')->group(function () {
    Route::middleware('guest')->group(function () {
        Route::get('login', [AuthController::class, 'showLogin'])->name('login');
        Route::post('login', [AuthController::class, 'login'])->name('login.attempt');
    });

    Route::middleware(['auth', 'active'])->group(function () {
        Route::post('logout', [AuthController::class, 'logout'])->name('logout');
        Route::get('/', DashboardController::class)->name('dashboard');

        Route::get('account', [AuthController::class, 'editAccount'])->name('account');
        Route::put('account', [AuthController::class, 'updateAccount'])->name('account.update');

        // المحتوى: المدير والمحرر
        Route::resource('videos', VideoController::class)->except('show');
        Route::get('audios/organize', [AudioController::class, 'organize'])->name('audios.organize');
        Route::post('audios/recategorize', [AudioController::class, 'recategorize'])->name('audios.recategorize');
        Route::resource('audios', AudioController::class)->except('show');
        Route::resource('lessons', LessonController::class)->except('show');
        Route::resource('posts', PostController::class)->except('show');
        Route::resource('series', SeriesController::class)->except('show')->parameters(['series' => 'series']);
        Route::resource('topics', TopicController::class)->except('show');
        Route::get('questions', [QuestionController::class, 'index'])->name('questions.index');
        Route::put('questions/{question}', [QuestionController::class, 'update'])->name('questions.update');
        Route::delete('questions/{question}', [QuestionController::class, 'destroy'])->name('questions.destroy');
        Route::post('{resource}/{id}/toggle', [DashboardController::class, 'toggleStatus'])
            ->whereIn('resource', ['videos', 'audios', 'lessons', 'posts'])
            ->name('toggle');

        // للمدير فقط
        Route::middleware('admin')->group(function () {
            Route::get('readers', [ReaderController::class, 'index'])->name('readers.index');
            Route::delete('readers/{reader}', [ReaderController::class, 'destroy'])->name('readers.destroy');
            Route::resource('users', UserController::class)->except('show');
            Route::get('settings', [SettingController::class, 'edit'])->name('settings');
            Route::put('settings', [SettingController::class, 'update'])->name('settings.update');
        });
    });
});

// يحتاجه middleware المصادقة الافتراضي
Route::get('login', fn () => redirect()->route('admin.login'))->name('login');
