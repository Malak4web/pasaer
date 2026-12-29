<?php

use App\Http\Controllers\Api\DeviceTokenController as D;
use App\Http\Controllers\Api\LibraryController as L;
use App\Http\Controllers\Api\PublicController as P;
use App\Http\Controllers\Api\ReaderController as R;
use Illuminate\Support\Facades\Route;

// API عام للواجهة — قراءة فقط
Route::middleware('throttle:120,1')->group(function () {
    Route::get('site', [P::class, 'site']);
    Route::get('home', [P::class, 'home']);
    Route::get('feed', [P::class, 'feed']);
    Route::get('search', [P::class, 'search']);

    Route::get('videos', [P::class, 'videos']);
    Route::get('videos/{id}', [P::class, 'video'])->whereNumber('id');

    Route::get('audios', [P::class, 'audios']);
    Route::get('audios/{id}', [P::class, 'audio'])->whereNumber('id');
    Route::post('audios/{id}/played', [P::class, 'audioPlayed'])->whereNumber('id')->middleware('throttle:20,1');

    Route::get('lessons', [P::class, 'lessons']);
    Route::get('lessons/{id}', [P::class, 'lesson'])->whereNumber('id');

    Route::get('posts', [P::class, 'posts']);
    Route::get('posts/{id}', [P::class, 'post'])->whereNumber('id');

    Route::get('series', [P::class, 'seriesIndex']);
    Route::get('series/{id}', [P::class, 'series'])->whereNumber('id');

    Route::get('topics/{slug}', [P::class, 'topic']);
    Route::get('quran/download-range', [P::class, 'quranDownloadRange'])->middleware('throttle:15,1');
    Route::get('questions/public', [P::class, 'publicQuestions']);
    Route::post('questions', [P::class, 'submitQuestion'])->middleware('throttle:5,1');

    // المكتبة التراثية والأزهرية (بدون تخزين ملفات على السيرفر)
    Route::get('library/books', [L::class, 'books']);
    Route::get('library/books/{id}', [L::class, 'book'])->whereNumber('id');
    Route::get('library/books/{id}/page/{pg}', [L::class, 'page'])->whereNumber('id')->whereNumber('pg');
    Route::get('library/books/{id}/search', [L::class, 'searchBook'])->whereNumber('id');

    // حسابات القراء ودفتر طالب العلم السحابي
    Route::post('reader/register', [R::class, 'register'])->middleware('throttle:10,1');
    Route::post('reader/login', [R::class, 'login'])->middleware('throttle:15,1');
    Route::get('reader/me', [R::class, 'me']);
    Route::post('reader/logout', [R::class, 'logout']);
    Route::post('reader/logout-others', [R::class, 'logoutOthers']);
    Route::put('reader/profile', [R::class, 'updateProfile']);
    Route::put('reader/password', [R::class, 'updatePassword']);
    Route::delete('reader/account', [R::class, 'deleteAccount']);
    Route::get('reader/questions', [R::class, 'questions']);
    Route::post('reader/questions/{id}/read', [R::class, 'markQuestionRead'])->whereNumber('id');
    Route::delete('reader/questions/{id}', [R::class, 'deleteQuestion'])->whereNumber('id');
    Route::post('reader/notes/bulk', [R::class, 'bulkSync']);
    Route::put('reader/notes/{clientId}', [R::class, 'upsertNote']);
    Route::delete('reader/notes/{clientId}', [R::class, 'deleteNote']);

    // سجل التسميع والحفظ السحابي (ترتيل)
    Route::get('reader/tarteel/sessions', [R::class, 'tarteelSessions']);
    Route::post('reader/tarteel/sessions/bulk', [R::class, 'bulkSyncTarteelSessions']);
    Route::put('reader/tarteel/sessions/{clientId}', [R::class, 'upsertTarteelSession']);
    Route::delete('reader/tarteel/sessions/{clientId}', [R::class, 'deleteTarteelSession']);

    // تسجيل أجهزة تطبيق الموبايل لإشعارات Firebase Cloud Messaging
    Route::post('devices/token', [D::class, 'store'])->middleware('throttle:30,1');
    Route::delete('devices/token', [D::class, 'destroy'])->middleware('throttle:30,1');
});
