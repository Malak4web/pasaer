<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class TarteelSession extends Model
{
    protected $fillable = [
        'reader_id',
        'client_id',
        'page',
        'surah_name',
        'accuracy',
        'correct_count',
        'mistakes_count',
        'peeks_count',
        'engine',
        'mistakes',
        'recorded_at_ms',
    ];

    protected function casts(): array
    {
        return [
            'page' => 'integer',
            'accuracy' => 'integer',
            'correct_count' => 'integer',
            'mistakes_count' => 'integer',
            'peeks_count' => 'integer',
            'mistakes' => 'array',
            'recorded_at_ms' => 'integer',
        ];
    }

    public function reader(): BelongsTo
    {
        return $this->belongsTo(Reader::class);
    }

    public function toFrontend(): array
    {
        return [
            'id' => $this->client_id,
            'page' => (int) $this->page,
            'surahName' => $this->surah_name ?? '',
            'accuracy' => (int) $this->accuracy,
            'correct' => (int) $this->correct_count,
            'mistakes' => (int) $this->mistakes_count,
            'peeks' => (int) $this->peeks_count,
            'engine' => $this->engine ?: 'webspeech',
            'mistakesList' => is_array($this->mistakes) ? $this->mistakes : [],
            'at' => (int) $this->recorded_at_ms,
        ];
    }
}
