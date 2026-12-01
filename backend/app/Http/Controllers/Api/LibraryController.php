<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;

class LibraryController extends Controller
{
    private const CATALOG_PATH = 'database/data/azhari_turath_books.json';

    private function safeCache(string $key, int $ttl, callable $callback): mixed
    {
        try {
            return Cache::remember($key, $ttl, $callback);
        } catch (\Throwable) {
            return $callback();
        }
    }

    private function loadCatalog(): array
    {
        return $this->safeCache('azhari_turath_catalog_v1', 3600, function () {
            $path = base_path(self::CATALOG_PATH);
            if (! is_file($path)) {
                return ['categories' => [], 'books' => []];
            }

            $raw = json_decode((string) file_get_contents($path), true);

            return is_array($raw) ? $raw : ['categories' => [], 'books' => []];
        });
    }

    private function normalizeArabic(string $s): string
    {
        $s = mb_strtolower(trim($s), 'UTF-8');
        $s = preg_replace('/[\x{064B}-\x{065F}\x{0670}\x{0640}]/u', '', $s) ?? $s;
        $s = str_replace(['أ', 'إ', 'آ'], 'ا', $s);
        $s = str_replace(['ى'], 'ي', $s);
        $s = str_replace(['ة'], 'ه', $s);

        return $s;
    }

    private function findCuratedBook(int $id): ?array
    {
        $catalog = $this->loadCatalog();
        foreach ($catalog['books'] ?? [] as $b) {
            if ((int) ($b['id'] ?? 0) === $id) {
                return $b;
            }
        }

        return null;
    }

    /** فهرس المكتبة الأزهرية والتراثية مع الفلترة والبحث */
    public function books(Request $request)
    {
        $catalog = $this->loadCatalog();
        $allBooks = $catalog['books'] ?? [];
        $categories = $catalog['categories'] ?? [];

        $counts = [];
        foreach ($allBooks as $b) {
            $slug = $b['category_slug'] ?? '';
            $counts[$slug] = ($counts[$slug] ?? 0) + 1;
        }

        $catsWithCounts = [];
        foreach ($categories as $c) {
            $cnt = $counts[$c['slug']] ?? 0;
            if ($cnt > 0) {
                $catsWithCounts[] = $c + ['count' => $cnt];
            }
        }

        $filtered = $allBooks;

        if ($request->filled('category')) {
            $cat = (string) $request->category;
            $filtered = array_values(array_filter($filtered, fn ($b) => ($b['category_slug'] ?? '') === $cat));
        }

        if ($request->filled('q')) {
            $needle = $this->normalizeArabic((string) $request->q);
            $filtered = array_values(array_filter($filtered, function ($b) use ($needle) {
                $hay = $this->normalizeArabic(($b['title'] ?? '') . ' ' . ($b['author'] ?? ''));

                return str_contains($hay, $needle);
            }));
        }

        $perPage = 24;
        $page = max(1, (int) $request->input('page', 1));
        $total = count($filtered);
        $lastPage = max(1, (int) ceil($total / $perPage));
        $slice = array_slice($filtered, ($page - 1) * $perPage, $perPage);

        $payload = [
            'data' => $slice,
            'meta' => [
                'page' => $page,
                'lastPage' => $lastPage,
                'total' => $total,
            ],
        ];

        if ($page === 1) {
            $payload['categories'] = $catsWithCounts;
        }

        return response()->json($payload);
    }

    /** بيانات كتاب واحد وفهرس أبوابه من Turath API (بدون تخزين على السيرفر) */
    public function book(int $id)
    {
        $curated = $this->findCuratedBook($id);
        if (! $curated) {
            return response()->json(['message' => 'الكتاب غير موجود في فهرس المكتبة.'], 404);
        }

        $remote = $this->safeCache("turath_book_v3_{$id}", 86400, function () use ($id) {
            $res = Http::timeout(20)
                ->withHeaders(['User-Agent' => 'BasaerAzhariLibrary/1.0'])
                ->get('https://api.turath.io/book', [
                    'id' => $id,
                    'include' => 'indexes',
                    'ver' => 3,
                ]);

            return $res->successful() ? $res->json() : null;
        });

        if (! is_array($remote)) {
            return response()->json(['message' => 'تعذّر جلب فهرس الكتاب من المصدر حاليًا.'], 502);
        }

        $meta = $remote['meta'] ?? [];
        $indexes = $remote['indexes'] ?? [];

        return response()->json([
            'book' => $curated + [
                'info' => $meta['info'] ?? '',
                'info_long' => $meta['info_long'] ?? '',
                'printed' => $meta['printed'] ?? null,
                'volumes' => $indexes['volumes'] ?? [],
                'volume_bounds' => $indexes['volume_bounds'] ?? [],
                'headings' => $indexes['headings'] ?? [],
                'total_pages' => max(1, (int) ($curated['page_count'] ?? 1)),
            ],
        ]);
    }

    /** جلب صفحة واحدة من الكتاب مباشرة من Turath API */
    public function page(int $id, int $pg)
    {
        $curated = $this->findCuratedBook($id);
        if (! $curated) {
            return response()->json(['message' => 'الكتاب غير موجود في فهرس المكتبة.'], 404);
        }

        $pg = max(1, $pg);

        $remote = $this->safeCache("turath_page_v3_{$id}_{$pg}", 86400, function () use ($id, $pg) {
            $res = Http::timeout(15)
                ->withHeaders(['User-Agent' => 'BasaerAzhariLibrary/1.0'])
                ->get('https://api.turath.io/page', [
                    'book_id' => $id,
                    'pg' => $pg,
                    'ver' => 3,
                ]);

            return $res->successful() ? $res->json() : null;
        });

        if (! is_array($remote)) {
            return response()->json(['message' => 'تعذّر تحميل الصفحة من المصدر حاليًا.'], 502);
        }

        return response()->json([
            'book_id' => $id,
            'pg' => $pg,
            'meta' => $remote['meta'] ?? [],
            'text' => $remote['text'] ?? '',
        ]);
    }

    /** البحث النصي الفوري داخل كتاب معيّن */
    public function searchBook(int $id, Request $request)
    {
        $curated = $this->findCuratedBook($id);
        if (! $curated) {
            return response()->json(['message' => 'الكتاب غير موجود في فهرس المكتبة.'], 404);
        }

        $q = trim((string) $request->input('q', ''));
        if (mb_strlen($q) < 2) {
            return response()->json(['count' => 0, 'results' => []]);
        }

        $res = Http::timeout(15)
            ->withHeaders(['User-Agent' => 'BasaerAzhariLibrary/1.0'])
            ->get('https://api.turath.io/search', [
                'q' => $q,
                'book_id' => $id,
                'ver' => 3,
            ]);

        if (! $res->successful()) {
            return response()->json(['message' => 'تعذّر البحث في الكتاب حاليًا.'], 502);
        }

        $json = $res->json() ?? [];
        $rows = [];
        foreach (array_slice($json['data'] ?? [], 0, 30) as $row) {
            $m = is_string($row['meta'] ?? null) ? (json_decode($row['meta'], true) ?? []) : [];
            $rows[] = [
                'page_id' => (int) ($m['page_id'] ?? 1),
                'page' => $m['page'] ?? null,
                'vol' => $m['vol'] ?? null,
                'headings' => $m['headings'] ?? [],
                'snip' => $row['snip'] ?? '',
            ];
        }

        return response()->json([
            'count' => (int) ($json['count'] ?? count($rows)),
            'results' => $rows,
        ]);
    }
}
