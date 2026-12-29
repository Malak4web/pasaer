<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Reader extends Model
{
    protected $fillable = [
        'name',
        'phone',
        'city',
        'bio',
        'daily_quran_goal',
        'preferences',
        'password',
        'last_login_at',
    ];

    protected $hidden = ['password'];

    protected function casts(): array
    {
        return [
            'password' => 'hashed',
            'last_login_at' => 'datetime',
            'preferences' => 'array',
            'daily_quran_goal' => 'integer',
        ];
    }

    public function notes(): HasMany
    {
        return $this->hasMany(StudyNote::class)->orderByDesc('updated_at_ms');
    }

    public function questions(): HasMany
    {
        return $this->hasMany(Question::class)->latest();
    }

    public function tarteelSessions(): HasMany
    {
        return $this->hasMany(TarteelSession::class)->orderByDesc('recorded_at_ms');
    }
}
