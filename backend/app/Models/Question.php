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

    protected $fillable = ['name', 'topic_id', 'kind', 'body', 'status', 'admin_note'];

    public function topic(): BelongsTo
    {
        return $this->belongsTo(Topic::class);
    }
}
