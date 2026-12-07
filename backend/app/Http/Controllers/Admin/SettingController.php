<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Setting;
use App\Models\Video;
use Illuminate\Http\Request;

class SettingController extends Controller
{
    public function edit()
    {
        $books = [];
        $catalogPath = base_path('database/data/azhari_turath_books.json');
        if (is_file($catalogPath)) {
            $catalog = json_decode((string) file_get_contents($catalogPath), true);
            $books = is_array($catalog['books'] ?? null) ? $catalog['books'] : [];
        }

        $values = Setting::allValues();
        $selectedBookIds = array_values(array_filter(array_map('intval', explode(',', (string) ($values['featured_book_ids'] ?? '')))));

        return view('admin.settings', [
            'values' => $values,
            'fields' => Setting::DEFAULTS,
            'videos' => Video::published()->latest('published_at')->get(['id', 'title']),
            'books' => $books,
            'selectedBookIds' => $selectedBookIds,
        ]);
    }

    public function update(Request $request)
    {
        $data = $request->validate([
            'site_name' => ['required', 'string', 'max:100'],
            'tagline' => ['nullable', 'string', 'max:255'],
            'speaker' => ['nullable', 'string', 'max:100'],
            'youtube_channel_url' => ['nullable', 'url', 'max:255'],
            'verse_text' => ['nullable', 'string', 'max:255'],
            'verse_ref' => ['nullable', 'string', 'max:100'],
            'featured_video_id' => ['nullable', 'exists:videos,id'],
            'featured_book_ids' => ['nullable', 'array', 'max:4'],
            'featured_book_ids.*' => ['nullable', 'integer'],
        ]);

        $bookIds = array_values(array_unique(array_filter(array_map('intval', $data['featured_book_ids'] ?? []))));
        $data['featured_book_ids'] = implode(',', array_slice($bookIds, 0, 4));

        Setting::put($data);

        return back()->with('success', 'تم حفظ الإعدادات.');
    }
}
