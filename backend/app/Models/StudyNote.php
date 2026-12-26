<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class StudyNote extends Model
{
    protected $fillable = ['reader_id', 'client_id', 'title', 'body', 'citations', 'updated_at_ms'];

    protected function casts(): array
    {
        return [
            'citations' => 'array',
            'updated_at_ms' => 'integer',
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
            'title' => $this->title,
            'body' => $this->body ?? '',
            'citations' => $this->citations ?? [],
            'updatedAt' => $this->updated_at_ms ?: ($this->updated_at?->getTimestampMs() ?? 0),
        ];
    }
}
