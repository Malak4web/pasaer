<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Question extends Model
{
    public const STATUSES = [
        'new' => 'جديد',
        'reviewed' => 'قيد المراجعة',
        'answered' => 'تمت الإجابة',
        'archived' => 'مؤرشف',
    ];

    public const KINDS = [
        'question' => 'سؤال للشيخ',
        'suggestion' => 'اقتراح موضوع',
    ];

    protected $fillable = [
        'reader_id',
        'name',
        'topic_id',
        'kind',
        'body',
        'status',
        'is_public',
        'admin_note',
        'answer',
        'answered_at',
        'answer_read_at',
    ];

    protected function casts(): array
    {
        return [
            'is_public' => 'boolean',
            'answered_at' => 'datetime',
            'answer_read_at' => 'datetime',
        ];
    }

    public function reader(): BelongsTo
    {
        return $this->belongsTo(Reader::class);
    }

    public function topic(): BelongsTo
    {
        return $this->belongsTo(Topic::class);
    }
}
