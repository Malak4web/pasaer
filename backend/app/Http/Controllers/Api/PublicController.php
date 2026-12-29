<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\ContentResource;
use App\Http\Resources\SeriesResource;
use App\Models\Audio;
use App\Models\Lesson;
use App\Models\Post;
use App\Models\Question;
use App\Models\SearchLog;
use App\Models\Series;
use App\Models\Setting;
use App\Models\Topic;
use App\Models\Video;
use App\Support\Arabic;
use App\Support\Feed;
use Illuminate\Http\Request;
use Illuminate\Pagination\LengthAwarePaginator;

/**
 * الـ API العام للواجهة (قراءة فقط، بدون مصادقة).
 */
class PublicController extends Controller
{
    /** بيانات تحتاجها الواجهة عند التحميل: الإعدادات والمواضيع */
    public function site()
    {
        $s = Setting::allValues();

        return [
            'name' => $s['site_name'],
            'tagline' => $s['tagline'],
            'speaker' => $s['speaker'],
            'youtubeChannelUrl' => $s['youtube_channel_url'],
            'verse' => ['text' => $s['verse_text'], 'ref' => $s['verse_ref']],
            'topics' => Topic::all()->map(fn ($t) => ['slug' => $t->slug, 'name' => $t->name, 'icon' => $t->icon]),
        ];
    }

    public function home(Request $request)
    {
        $featuredId = Setting::get('featured_video_id');
        $featured = ($featuredId ? Video::published()->with('topic', 'series')->find($featuredId) : null)
            ?? Video::published()->with('topic', 'series')->latest('published_at')->first();

        $latestAudios = Audio::published()->with('topic', 'series')->latest('published_at')->take(5)->get();
        $latestVideos = Video::published()->with('topic', 'series')->latest('published_at')->take(4)->get();
        $latestPosts = Post::published()->with('topic')->latest('published_at')->take(3)->get();

        // مختارات من المكتبة الأزهرية والتراثية + إجمالي الكتب
        $booksCount = 0;
        $featuredBooks = [];
        $catalogPath = base_path('database/data/azhari_turath_books.json');
        if (is_file($catalogPath)) {
            $catalog = json_decode((string) file_get_contents($catalogPath), true);
            $allBooks = is_array($catalog['books'] ?? null) ? $catalog['books'] : [];
            $booksCount = count($allBooks);

            $pickedIds = array_values(array_filter(array_map('intval', explode(',', (string) Setting::get('featured_book_ids', '')))));
            if (! empty($pickedIds)) {
                $byId = [];
                foreach ($allBooks as $b) {
                    $byId[(int) ($b['id'] ?? 0)] = $b;
                }
                foreach ($pickedIds as $bid) {
                    if (isset($byId[$bid])) {
                        $featuredBooks[] = $byId[$bid];
                    }
                }
            }

            if (empty($featuredBooks)) {
                $pickCats = ['tafsir', 'shafii', 'tazkiyah', 'hadith'];
                foreach ($pickCats as $slug) {
                    foreach ($allBooks as $b) {
                        if (($b['category_slug'] ?? '') === $slug) {
                            $featuredBooks[] = $b;
                            break;
                        }
                    }
                }
            }
        }

        // فائدة / خاطرة اليوم (تتغير يوميًا تلقائيًا من المنشورات المنشورة)
        $postsTotal = Post::published()->count();
        $dailyQuote = null;
        if ($postsTotal > 0) {
            $offset = ((int) date('z') + (int) date('Y')) % $postsTotal;
            $qPost = Post::published()->with('topic')->orderBy('id')->skip($offset)->first();
            if ($qPost) {
                $dailyQuote = new ContentResource($qPost);
            }
        }

        return [
            'featured' => $featured ? new ContentResource($featured) : null,
            'latestAudio' => $latestAudios->first() ? new ContentResource($latestAudios->first()) : null,
            'latestAudios' => ContentResource::collection($latestAudios),
            'latestVideos' => ContentResource::collection($latestVideos),
            'latestPosts' => ContentResource::collection($latestPosts),
            'dailyQuote' => $dailyQuote,
            'featuredBooks' => $featuredBooks,
            'counts' => [
                'videos' => Video::published()->count(),
                'audios' => Audio::published()->count(),
                'posts' => $postsTotal,
                'books' => $booksCount,
            ],
            'series' => SeriesResource::collection($this->featuredSeries()),
        ];
    }

    /** قائمة مختلطة من كل الأنواع: ?topic=slug&type=video,audio&q=&page= */
    public function feed(Request $request)
    {
        $feed = Feed::paginate([
            'topic_id' => $this->topicId($request),
            'types' => $request->filled('type') ? explode(',', $request->type) : null,
            'q' => $request->q,
        ], min((int) $request->input('per_page', 12), 50), max(1, (int) $request->page));

        return $this->paginated($feed);
    }

    public function search(Request $request)
    {
        $request->validate(['q' => ['required', 'string', 'min:2', 'max:100']]);
        $term = trim((string) $request->q);
        $needle = Arabic::normalize($term);

        $page = Feed::paginate(['q' => $term], 50);

        // عدد النتائج لكل نوع للتبويبات
        $counts = collect(Feed::MODELS)->map(fn ($m) => $m::published()->search($term)->count())->filter()->all();

        // البحث في السلاسل
        $seriesMatches = Series::published()->with('topic')->orderBy('sort_order')->get()
            ->filter(fn (Series $s) => str_contains(Arabic::normalize($s->title . ' ' . ($s->description ?? '')), $needle))
            ->values();
        if ($seriesMatches->isNotEmpty()) {
            $counts['series'] = $seriesMatches->count();
        }

        // البحث في المكتبة التراثية والأزهرية
        $bookMatches = [];
        $catalogPath = base_path('database/data/azhari_turath_books.json');
        if (is_file($catalogPath) && $needle !== '') {
            $catalog = json_decode((string) file_get_contents($catalogPath), true);
            foreach ($catalog['books'] ?? [] as $b) {
                $hay = Arabic::normalize(($b['title'] ?? '') . ' ' . ($b['author'] ?? '') . ' ' . ($b['category_name'] ?? ''));
                if (str_contains($hay, $needle)) {
                    $bookMatches[] = $b;
                    if (count($bookMatches) >= 30) {
                        break;
                    }
                }
            }
        }
        if (! empty($bookMatches)) {
            $counts['book'] = count($bookMatches);
        }

        $totalAll = $page->total() + $seriesMatches->count() + count($bookMatches);
        SearchLog::record($term, $totalAll);

        $payload = $this->paginated($page);
        $payload['meta']['total'] = $totalAll;

        return $payload + [
            'counts' => $counts,
            'series' => SeriesResource::collection($seriesMatches),
            'books' => $bookMatches,
        ];
    }

    // ---------- المرئيات ----------

    public function videos(Request $request)
    {
        $q = Video::published()->with('topic', 'series')
            ->when($this->topicId($request), fn ($q, $v) => $q->where('topic_id', $v))
            ->when($request->filled('series'), fn ($q) => $q->where('series_id', (int) $request->series))
            ->when($request->filled('q'), fn ($q) => $q->search((string) $request->q))
            ->when($request->length === 'short', fn ($q) => $q->where('duration', '>', 0)->where('duration', '<', 600))
            ->when($request->length === 'medium', fn ($q) => $q->whereBetween('duration', [600, 1800]))
            ->when($request->length === 'long', fn ($q) => $q->where('duration', '>', 1800));

        if ($request->filled('series') && $request->sort !== 'popular') {
            $q = $q->orderBy('series_order')->orderBy('published_at');
        } else {
            $q = $request->sort === 'popular' ? $q->orderByDesc('views') : $q->latest('published_at');
        }

        $payload = $this->paginated($q->paginate(24));

        // تضمين السلاسل المرئية في الصفحة الأولى للفلترة السريعة
        if ((int) $request->input('page', 1) === 1) {
            $videoSeries = Series::where('kind', 'video')
                ->with('topic')
                ->withCount(['videos as items_count' => fn ($q) => $q->published()])
                ->having('items_count', '>', 0)
                ->orderBy('sort_order')
                ->get()
                ->map(fn (Series $s) => [
                    'id' => $s->id,
                    'title' => $s->title,
                    'count' => $s->items_count,
                    'topic' => $s->topic ? ['slug' => $s->topic->slug, 'name' => $s->topic->name] : null,
                ]);
            $payload['series'] = $videoSeries;
        }

        return $payload;
    }

    public function video(int $id)
    {
        $video = Video::published()->with('topic', 'series')->findOrFail($id);

        $related = $video->series_id
            ? Video::published()->with('topic', 'series')->where('series_id', $video->series_id)->orderBy('series_order')->orderBy('published_at')->get()
            : Video::published()->with('topic', 'series')->where('topic_id', $video->topic_id)->latest('published_at')->take(6)->get();

        return [
            'item' => (new ContentResource($video))->withDetail(),
            'related' => ContentResource::collection($related->where('id', '!=', $video->id)->values()),
        ];
    }

    // ---------- الصوتيات ----------

    public function audios(Request $request)
    {
        $q = Audio::published()->with('topic', 'series')
            ->when($this->topicId($request), fn ($q, $v) => $q->where('topic_id', $v))
            ->when($request->filled('series'), fn ($q) => $q->where('series_id', (int) $request->series))
            ->when($request->filled('q'), fn ($q) => $q->search((string) $request->q));

        if ($request->filled('series') && ! $request->filled('sort')) {
            $q = $q->orderBy('series_order')->orderBy('published_at');
        } elseif ($request->sort === 'popular') {
            $q = $q->orderByDesc('plays')->latest('published_at');
        } elseif ($request->sort === 'oldest') {
            $q = $q->oldest('published_at');
        } else {
            $q = $q->latest('published_at');
        }

        $payload = $this->paginated($q->paginate(30));

        if ((int) $request->input('page', 1) === 1) {
            $payload['topics'] = Topic::withCount(['audios as audios_count' => fn ($q) => $q->published()])
                ->get()
                ->filter(fn (Topic $t) => $t->audios_count > 0)
                ->values()
                ->map(fn (Topic $t) => [
                    'slug' => $t->slug,
                    'name' => $t->name,
                    'icon' => $t->icon,
                    'count' => (int) $t->audios_count,
                ]);

            $payload['series'] = Series::where('kind', 'audio')
                ->with('topic')
                ->withCount(['audios as items_count' => fn ($q) => $q->published()])
                ->orderBy('sort_order')
                ->get()
                ->filter(fn (Series $s) => $s->items_count > 0)
                ->values()
                ->map(fn (Series $s) => [
                    'id' => $s->id,
                    'title' => $s->title,
                    'count' => (int) $s->items_count,
                    'topic' => $s->topic ? ['slug' => $s->topic->slug, 'name' => $s->topic->name] : null,
                ]);
        }

        return $payload;
    }

    public function audio(int $id)
    {
        $audio = Audio::published()->with('topic', 'series')->findOrFail($id);

        $queue = $audio->series_id
            ? Audio::published()->with('topic', 'series')->where('series_id', $audio->series_id)->orderBy('series_order')->orderBy('published_at')->get()
            : Audio::published()->with('topic', 'series')->where('topic_id', $audio->topic_id)->latest('published_at')->take(20)->get();

        return [
            'item' => (new ContentResource($audio))->withDetail(),
            'queue' => ContentResource::collection($queue),
        ];
    }

    /** تسجيل تشغيل (للإحصائيات) */
    public function audioPlayed(int $id)
    {
        Audio::published()->whereKey($id)->increment('plays');

        return response()->noContent();
    }

    // ---------- الدروس والمنشورات ----------

    public function lessons(Request $request)
    {
        $q = Lesson::published()->with('topic', 'series')
            ->when($this->topicId($request), fn ($q, $v) => $q->where('topic_id', $v))
            ->when($request->filled('q'), fn ($q) => $q->search((string) $request->q))
            ->latest('published_at');

        return $this->paginated($q->paginate(20));
    }

    public function lesson(int $id)
    {
        $lesson = Lesson::published()->with('topic', 'series')->findOrFail($id);
        $siblings = $lesson->series_id
            ? Lesson::published()->where('series_id', $lesson->series_id)->orderBy('series_order')->orderBy('published_at')->get(['id', 'title', 'series_order', 'published_at'])
            : collect();

        return ['item' => (new ContentResource($lesson))->withDetail()] + $this->neighbours($siblings, $lesson->id, 'lesson');
    }

    public function posts(Request $request)
    {
        $q = Post::published()->with('topic')
            ->when($this->topicId($request), fn ($q, $v) => $q->where('topic_id', $v))
            ->when($request->filled('q'), fn ($q) => $q->search((string) $request->q))
            ->when($request->filled('year'), fn ($q) => $q->whereYear('published_at', (int) $request->year))
            ->when($request->filled('month'), fn ($q) => $q->whereMonth('published_at', (int) $request->month))
            ->when($request->filled('from'), fn ($q) => $q->whereDate('published_at', '>=', (string) $request->from))
            ->when($request->filled('to'), fn ($q) => $q->whereDate('published_at', '<=', (string) $request->to));

        $q = $request->sort === 'oldest' ? $q->oldest('published_at') : $q->latest('published_at');

        $payload = $this->paginated($q->paginate(20));

        if ((int) $request->input('page', 1) === 1) {
            $payload['topics'] = Topic::withCount(['posts as posts_count' => fn ($q) => $q->published()])
                ->get()
                ->filter(fn (Topic $t) => $t->posts_count > 0)
                ->values()
                ->map(fn (Topic $t) => [
                    'slug' => $t->slug,
                    'name' => $t->name,
                    'icon' => $t->icon,
                    'count' => (int) $t->posts_count,
                ]);

            $payload['years'] = Post::published()
                ->whereNotNull('published_at')
                ->pluck('published_at')
                ->map(fn ($dt) => (int) $dt->format('Y'))
                ->unique()
                ->sortDesc()
                ->values()
                ->all();
        }

        return $payload;
    }

    public function post(int $id)
    {
        return ['item' => (new ContentResource(Post::published()->with('topic')->findOrFail($id)))->withDetail()];
    }

    // ---------- السلاسل والمواضيع ----------

    public function seriesIndex()
    {
        return ['data' => SeriesResource::collection(Series::published()->with('topic')->orderBy('sort_order')->orderBy('id')->get())];
    }

    public function series(int $id)
    {
        $series = Series::published()->with('topic')->findOrFail($id);

        return [
            'series' => new SeriesResource($series),
            'items' => ContentResource::collection($series->publishedItems()->each->load('series')),
        ];
    }

    public function topic(string $slug, Request $request)
    {
        $topic = Topic::where('slug', $slug)->firstOrFail();
        $feed = Feed::paginate(['topic_id' => $topic->id], 30, max(1, (int) $request->page));

        return [
            'topic' => ['slug' => $topic->slug, 'name' => $topic->name, 'icon' => $topic->icon],
            'series' => SeriesResource::collection(Series::published()->with('topic')->where('topic_id', $topic->id)->orderBy('sort_order')->get()),
        ] + $this->paginated($feed);
    }

    // ---------- أدوات ----------

    private function featuredSeries()
    {
        $featured = Series::published()->with('topic')->where('is_featured', true)->orderBy('sort_order')->take(8)->get();

        return $featured->isNotEmpty() ? $featured : Series::published()->with('topic')->orderBy('sort_order')->take(4)->get();
    }

    private function topicId(Request $request): ?int
    {
        return $request->filled('topic') ? Topic::where('slug', $request->topic)->value('id') ?? -1 : null;
    }

    private function paginated(LengthAwarePaginator $p): array
    {
        return [
            'data' => ContentResource::collection($p->getCollection()),
            'meta' => ['page' => $p->currentPage(), 'lastPage' => $p->lastPage(), 'total' => $p->total()],
        ];
    }

    private function neighbours($siblings, int $id, string $type): array
    {
        $i = $siblings->search(fn ($s) => $s->id === $id);
        if ($i === false) {
            return ['position' => null, 'total' => 0, 'prev' => null, 'next' => null];
        }
        $pick = fn ($s) => $s ? ['id' => $s->id, 'title' => $s->title, 'type' => $type] : null;

        return [
            'position' => $i + 1,
            'total' => $siblings->count(),
            'prev' => $pick($siblings->get($i - 1)),
            'next' => $pick($siblings->get($i + 1)),
        ];
    }

    /** استقبال سؤال أو اقتراح موضوع من الأعضاء المسجلين (يُراجع ويُجاب عنه في لوحة التحكم) */
    public function submitQuestion(Request $request)
    {
        $reader = ReaderController::resolveFromRequest($request);
        if (! $reader) {
            return response()->json([
                'message' => 'يرجى تسجيل الدخول أو إنشاء حساب أولًا لإرسال سؤالك ومتابعة رد الشيخ في حسابك الشخصي.',
            ], 401);
        }

        $data = $request->validate([
            'name' => ['nullable', 'string', 'max:100'],
            'topic' => ['nullable', 'string', 'max:100'],
            'kind' => ['nullable', 'in:question,suggestion'],
            'body' => ['required', 'string', 'min:10', 'max:2000'],
        ]);

        $topicId = ! empty($data['topic'])
            ? Topic::where('slug', $data['topic'])->value('id')
            : null;

        $question = Question::create([
            'reader_id' => $reader->id,
            'name' => trim((string) ($data['name'] ?? '')) ?: $reader->name,
            'topic_id' => $topicId,
            'kind' => $data['kind'] ?? 'question',
            'body' => trim($data['body']),
            'status' => 'new',
        ]);

        return response()->json([
            'message' => 'شكرًا لك، تم استلام رسالتك بنجاح وسيصلك رد الشيخ مباشرةً في حسابك الشخصي.',
            'question_id' => $question->id,
        ], 201);
    }

    /** أرشيف الأسئلة والفتاوى العامة المجابة (بدون إظهار بيانات السائل) — للزوار ومحركات الإجابة AEO */
    public function publicQuestions(Request $request)
    {
        $q = Question::with('topic')
            ->where('is_public', true)
            ->whereNotNull('answer')
            ->where('answer', '!=', '')
            ->latest('answered_at');

        if ($request->filled('topic')) {
            $slug = (string) $request->input('topic');
            $q->whereHas('topic', fn ($t) => $t->where('slug', $slug));
        }

        $p = $q->paginate(20);

        return [
            'data' => collect($p->items())->map(fn (Question $item) => [
                'id' => $item->id,
                'question' => $item->body,
                'answer' => $item->answer,
                'topic' => $item->topic ? ['slug' => $item->topic->slug, 'name' => $item->topic->name] : null,
                'answeredAt' => $item->answered_at?->toIso8601String(),
            ])->values(),
            'meta' => [
                'page' => $p->currentPage(),
                'lastPage' => $p->lastPage(),
                'total' => $p->total(),
            ],
        ];
    }

    /** دمج وبث نطاق آيات محدد كملف MP3 واحد مباشر بدون أي تخزين على السيرفر */
    public function quranDownloadRange(Request $request)
    {
        $allowedReciters = [
            'ar.husary',
            'ar.minshawi',
            'ar.abdulbasitmurattal',
            'ar.alafasy',
            'ar.abdurrahmaansudais',
            'ar.shaatree',
            'ar.ahmedajamy',
            'ar.hudhaify',
        ];

        $data = $request->validate([
            'reciter' => ['required', 'string', 'in:'.implode(',', $allowedReciters)],
            'from' => ['required', 'integer', 'min:1', 'max:6236'],
            'to' => ['required', 'integer', 'min:1', 'max:6236', 'gte:from'],
            'name' => ['nullable', 'string', 'max:80'],
        ]);

        $from = (int) $data['from'];
        $to = (int) $data['to'];
        if (($to - $from + 1) > 60) {
            return response()->json(['message' => 'الحد الأقصى للدمج المباشر 60 آية في المرة الواحدة (لتحميل سورة كاملة استخدم زر تحميل السورة).'], 422);
        }

        $reciter = $data['reciter'];
        $safeName = preg_replace('/[^a-zA-Z0-9._-]/', '', (string) ($data['name'] ?? "quran-{$from}-{$to}.mp3"));
        if (! str_ends_with($safeName, '.mp3')) {
            $safeName .= '.mp3';
        }

        return response()->streamDownload(function () use ($reciter, $from, $to) {
            $ctx = stream_context_create([
                'http' => [
                    'timeout' => 12,
                    'header' => "User-Agent: Mozilla/5.0\r\n",
                ],
            ]);

            for ($n = $from; $n <= $to; $n++) {
                $chunk = @file_get_contents("https://cdn.islamic.network/quran/audio/128/{$reciter}/{$n}.mp3", false, $ctx);
                if ($chunk === false) {
                    $chunk = @file_get_contents("https://cdn.islamic.network/quran/audio/64/{$reciter}/{$n}.mp3", false, $ctx);
                }
                if ($chunk !== false) {
                    echo $chunk;
                    if (ob_get_level() > 0) {
                        @ob_flush();
                    }
                    flush();
                }
            }
        }, $safeName, [
            'Content-Type' => 'audio/mpeg',
            'Cache-Control' => 'no-store',
        ]);
    }
}
