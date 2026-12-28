<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('posts')) {
            return;
        }

        $path = database_path('data/pruned_facebook_post_titles.json');
        if (! is_file($path)) {
            return;
        }

        $titles = json_decode((string) file_get_contents($path), true);
        if (! is_array($titles) || $titles === []) {
            return;
        }

        $normalized = array_values(array_unique(array_filter(array_map(
            static fn ($t) => Str::limit(trim((string) $t), 250, ''),
            $titles
        ))));

        foreach (array_chunk($normalized, 100) as $chunk) {
            DB::table('posts')->whereIn('title', $chunk)->delete();
        }
    }

    public function down(): void
    {
        // لا يُعاد استيراد المنشورات الشخصية وغير المرتبطة بمحتوى الموقع
    }
};
