<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        $row = DB::table('settings')->where('key', 'speaker')->first();

        if (!$row) {
            DB::table('settings')->insert([
                'key' => 'speaker',
                'value' => 'محمود الأزهري',
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        } elseif (trim((string) $row->value) === '' || trim((string) $row->value) === 'اسم الشيخ') {
            DB::table('settings')->where('key', 'speaker')->update([
                'value' => 'محمود الأزهري',
                'updated_at' => now(),
            ]);
        }

        Cache::forget('settings');
    }

    public function down(): void
    {
        // لا حاجة لإرجاع القيمة الافتراضية القديمة
    }
};
