<?php

namespace App\Console\Commands;

use App\Models\Post;
use App\Models\Topic;
use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

class ImportFacebookPosts extends Command
{
    protected $signature = 'posts:import
        {file : مسار ملف mahmoud_azhary_posts.json المصنّف}
        {--status=published : حالة النشر الافتراضية (draft أو published)}';

    protected $description = 'استيراد منشورات الشيخ المصنّفة من ملف JSON إلى قاعدة البيانات بدون تكرار';

    public function handle(): int
    {
        $path = $this->argument('file');
        if (! is_file($path)) {
            $this->error("الملف غير موجود: {$path}");

            return self::FAILURE;
        }

        $status = $this->option('status');
        if (! in_array($status, ['draft', 'published'], true)) {
            $this->error('قيمة --status لازم تكون draft أو published.');

            return self::FAILURE;
        }

        $raw = json_decode((string) file_get_contents($path), true);
        if (! is_array($raw)) {
            $this->error('تعذر قراءة ملف JSON.');

            return self::FAILURE;
        }

        $topicMap = Topic::pluck('id', 'slug')->all();
        $defaultTopics = [
            'tazkiyah' => ['التزكية', 'ti-heart', 4],
            'fiqh' => ['الفقه', 'ti-scale', 5],
            'tafsir' => ['التفسير', 'ti-book-2', 2],
            'seerah' => ['السيرة', 'ti-route', 3],
            'aqeedah' => ['العقيدة', 'ti-sun', 6],
            'family' => ['الأسرة', 'ti-home-heart', 7],
        ];
        foreach ($defaultTopics as $slug => [$name, $icon, $order]) {
            if (! isset($topicMap[$slug])) {
                $topicMap[$slug] = Topic::firstOrCreate(
                    ['slug' => $slug],
                    ['name' => $name, 'icon' => $icon, 'sort_order' => $order]
                )->id;
            }
        }

        $items = $raw['posts'] ?? (array_is_list($raw) ? $raw : []);
        $created = 0;
        $skipped = 0;

        foreach ($items as $item) {
            $title = trim((string) ($item['title'] ?? ''));
            $body = trim((string) ($item['body'] ?? ''));
            if ($title === '' || $body === '') {
                $skipped++;

                continue;
            }

            $limitedTitle = Str::limit($title, 250, '');
            // تجنّب التكرار عند إعادة التشغيل
            if (Post::where('title', $limitedTitle)->exists()) {
                $skipped++;

                continue;
            }

            $publishedAt = null;
            if (! empty($item['published_at'])) {
                try {
                    $publishedAt = Carbon::parse($item['published_at']);
                } catch (\Throwable) {
                    $publishedAt = now();
                }
            }

            Post::create([
                'title' => $limitedTitle,
                'excerpt' => Str::limit((string) ($item['excerpt'] ?? ''), 490, ''),
                'body' => $body,
                'read_minutes' => max(1, (int) ($item['read_minutes'] ?? 1)),
                'topic_id' => $topicMap[$item['topic_slug'] ?? ''] ?? null,
                'status' => $status,
                'published_at' => $status === 'published' ? ($publishedAt ?? now()) : $publishedAt,
            ]);

            $created++;
        }

        $this->info("تم استيراد المنشورات بنجاح: أُضيف {$created} منشور، وتُخطي {$skipped}.");

        return self::SUCCESS;
    }
}
