<?php

namespace App\Models;

use App\Support\Arabic;
use Illuminate\Database\Eloquent\Model;

class SearchLog extends Model
{
    protected $fillable = ['query', 'normalized_query', 'results_count', 'hits', 'last_searched_at'];

    protected $casts = [
        'last_searched_at' => 'datetime',
    ];

    public static function record(string $rawQuery, int $resultsCount): void
    {
        $clean = trim(mb_substr($rawQuery, 0, 120));
        $norm = trim(mb_substr(Arabic::normalize($clean), 0, 120));
        if (mb_strlen($norm) < 2) {
            return;
        }

        try {
            $log = static::query()->where('normalized_query', $norm)->first();
            if ($log) {
                $log->increment('hits');
                $log->update([
                    'query' => $clean,
                    'results_count' => $resultsCount,
                    'last_searched_at' => now(),
                ]);
            } else {
                static::create([
                    'query' => $clean,
                    'normalized_query' => $norm,
                    'results_count' => $resultsCount,
                    'hits' => 1,
                    'last_searched_at' => now(),
                ]);
            }
        } catch (\Throwable) {
            // لا نوقف البحث لو جدول السجلات لم يُنشأ بعد
        }
    }
}
