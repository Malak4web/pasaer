<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Question;
use App\Models\Reader;
use App\Models\StudyNote;
use App\Models\TarteelSession;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class ReaderController extends Controller
{
    private function normalizePhone(string $raw): string
    {
        // Convert Arabic-Indic digits to Western digits and keep only digits
        $arabic = ['٠','١','٢','٣','٤','٥','٦','٧','٨','٩','۰','۱','۲','۳','۴','۵','۶','۷','۸','۹'];
        $latin  = ['0','1','2','3','4','5','6','7','8','9','0','1','2','3','4','5','6','7','8','9'];
        $str = str_replace($arabic, $latin, $raw);
        return preg_replace('/\D+/', '', $str) ?? '';
    }

    private function issueToken(Reader $reader): string
    {
        $plain = Str::random(60);
        DB::table('reader_tokens')->insert([
            'reader_id' => $reader->id,
            'token_hash' => hash('sha256', $plain),
            'last_used_at' => now(),
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        return $plain;
    }

    public static function resolveFromRequest(Request $request): ?Reader
    {
        $bearer = $request->bearerToken();
        if (!$bearer) return null;

        $hash = hash('sha256', $bearer);
        $row = DB::table('reader_tokens')->where('token_hash', $hash)->first();
        if (!$row) return null;

        DB::table('reader_tokens')->where('id', $row->id)->update(['last_used_at' => now()]);
        return Reader::find($row->reader_id);
    }

    private function resolveReader(Request $request): ?Reader
    {
        return self::resolveFromRequest($request);
    }

    private function readerPayload(Reader $reader): array
    {
        $unreadReplies = $reader->questions()
            ->whereNotNull('answer')
            ->where('answer', '!=', '')
            ->whereNull('answer_read_at')
            ->count();

        $sessionsCount = DB::table('reader_tokens')
            ->where('reader_id', $reader->id)
            ->count();

        return [
            'id' => $reader->id,
            'name' => $reader->name,
            'phone' => $reader->phone,
            'city' => $reader->city ?? '',
            'bio' => $reader->bio ?? '',
            'daily_quran_goal' => (int) ($reader->daily_quran_goal ?: 5),
            'preferences' => $reader->preferences ?? [],
            'created_at' => $reader->created_at?->toIso8601String(),
            'last_login_at' => $reader->last_login_at?->toIso8601String(),
            'questions_count' => $reader->questions()->count(),
            'unread_replies_count' => $unreadReplies,
            'sessions_count' => $sessionsCount,
        ];
    }

    private function formatQuestion(Question $q): array
    {
        return [
            'id' => $q->id,
            'kind' => $q->kind,
            'kind_label' => Question::KINDS[$q->kind] ?? $q->kind,
            'topic' => $q->topic ? ['slug' => $q->topic->slug, 'name' => $q->topic->name] : null,
            'body' => $q->body,
            'status' => $q->status,
            'status_label' => Question::STATUSES[$q->status] ?? $q->status,
            'answer' => $q->answer,
            'answered_at' => $q->answered_at?->toIso8601String(),
            'answer_read_at' => $q->answer_read_at?->toIso8601String(),
            'is_unread_reply' => filled($q->answer) && $q->answer_read_at === null,
            'created_at' => $q->created_at?->toIso8601String(),
        ];
    }

    public function register(Request $request): JsonResponse
    {
        $phone = $this->normalizePhone((string) $request->input('phone', ''));
        $request->merge(['phone' => $phone]);

        $data = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:120'],
            'phone' => ['required', 'string', 'min:8', 'max:16', 'unique:readers,phone'],
            'password' => ['required', 'string', 'min:6', 'max:100'],
        ], [
            'name.required' => 'من فضلك اكتب اسمك.',
            'name.min' => 'الاسم يجب أن يكون حرفين على الأقل.',
            'phone.required' => 'من فضلك اكتب رقم الموبايل.',
            'phone.min' => 'رقم الموبايل غير صحيح.',
            'phone.unique' => 'رقم الموبايل مسجّل بالفعل — يمكنك تسجيل الدخول مباشرة.',
            'password.required' => 'من فضلك اكتب كلمة المرور.',
            'password.min' => 'كلمة المرور يجب أن تكون ٦ أحرف على الأقل.',
        ]);

        $reader = Reader::create([
            'name' => trim($data['name']),
            'phone' => $data['phone'],
            'password' => $data['password'],
            'last_login_at' => now(),
        ]);

        $token = $this->issueToken($reader);

        return response()->json([
            'token' => $token,
            'reader' => $this->readerPayload($reader),
            'notes' => [],
        ], 201);
    }

    public function login(Request $request): JsonResponse
    {
        $phone = $this->normalizePhone((string) $request->input('phone', ''));
        $password = (string) $request->input('password', '');

        if (strlen($phone) < 8 || $password === '') {
            return response()->json(['message' => 'أدخل رقم الموبايل وكلمة المرور بشكل صحيح.'], 422);
        }

        $reader = Reader::where('phone', $phone)->first();
        if (!$reader || !Hash::check($password, $reader->password)) {
            return response()->json(['message' => 'رقم الموبايل أو كلمة المرور غير صحيحة.'], 401);
        }

        $reader->update(['last_login_at' => now()]);
        $token = $this->issueToken($reader);

        return response()->json([
            'token' => $token,
            'reader' => $this->readerPayload($reader),
            'notes' => $reader->notes()->get()->map->toFrontend()->values(),
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'غير مصرح.'], 401);
        }

        return response()->json([
            'reader' => $this->readerPayload($reader),
            'notes' => $reader->notes()->get()->map->toFrontend()->values(),
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $bearer = $request->bearerToken();
        if ($bearer) {
            DB::table('reader_tokens')->where('token_hash', hash('sha256', $bearer))->delete();
        }
        return response()->json(['ok' => true]);
    }

    public function logoutOthers(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $currentHash = hash('sha256', (string) $request->bearerToken());
        $deleted = DB::table('reader_tokens')
            ->where('reader_id', $reader->id)
            ->where('token_hash', '!=', $currentHash)
            ->delete();

        return response()->json([
            'ok' => true,
            'revoked' => $deleted,
            'reader' => $this->readerPayload($reader->fresh()),
            'message' => $deleted > 0
                ? 'تم تسجيل الخروج من جميع الأجهزة الأخرى بنجاح.'
                : 'لا توجد جلسات أخرى نشطة على حسابك.',
        ]);
    }

    public function updateProfile(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $data = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:120'],
            'city' => ['nullable', 'string', 'max:100'],
            'bio' => ['nullable', 'string', 'max:300'],
            'daily_quran_goal' => ['nullable', 'integer', 'min:1', 'max:604'],
            'preferences' => ['nullable', 'array'],
        ], [
            'name.required' => 'الاسم مطلوب.',
            'name.min' => 'الاسم يجب أن يكون حرفين على الأقل.',
        ]);

        $reader->update([
            'name' => trim($data['name']),
            'city' => isset($data['city']) ? (trim($data['city']) ?: null) : $reader->city,
            'bio' => isset($data['bio']) ? (trim($data['bio']) ?: null) : $reader->bio,
            'daily_quran_goal' => $data['daily_quran_goal'] ?? $reader->daily_quran_goal ?? 5,
            'preferences' => array_key_exists('preferences', $data) ? $data['preferences'] : $reader->preferences,
        ]);

        return response()->json([
            'reader' => $this->readerPayload($reader->fresh()),
            'message' => 'تم حفظ بيانات ملفك الشخصي بنجاح.',
        ]);
    }

    public function updatePassword(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $data = $request->validate([
            'current_password' => ['required', 'string'],
            'new_password' => ['required', 'string', 'min:6', 'max:100', 'confirmed'],
        ], [
            'current_password.required' => 'أدخل كلمة المرور الحالية.',
            'new_password.required' => 'أدخل كلمة المرور الجديدة.',
            'new_password.min' => 'كلمة المرور الجديدة يجب أن تكون ٦ أحرف على الأقل.',
            'new_password.confirmed' => 'تأكيد كلمة المرور الجديدة غير متطابق.',
        ]);

        if (!Hash::check($data['current_password'], $reader->password)) {
            return response()->json(['message' => 'كلمة المرور الحالية غير صحيحة.'], 422);
        }

        $reader->update(['password' => $data['new_password']]);

        return response()->json(['message' => 'تم تغيير كلمة المرور بنجاح.']);
    }

    public function questions(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $items = $reader->questions()->with('topic')->get();

        return response()->json([
            'questions' => $items->map(fn (Question $q) => $this->formatQuestion($q))->values(),
            'unread_replies_count' => $items->filter(fn (Question $q) => filled($q->answer) && $q->answer_read_at === null)->count(),
        ]);
    }

    public function markQuestionRead(Request $request, int $id): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $question = $reader->questions()->with('topic')->whereKey($id)->firstOrFail();
        if (filled($question->answer) && $question->answer_read_at === null) {
            $question->update(['answer_read_at' => now()]);
        }

        $unread = $reader->questions()
            ->whereNotNull('answer')
            ->where('answer', '!=', '')
            ->whereNull('answer_read_at')
            ->count();

        return response()->json([
            'question' => $this->formatQuestion($question->fresh('topic')),
            'unread_replies_count' => $unread,
        ]);
    }

    public function deleteQuestion(Request $request, int $id): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $question = $reader->questions()->whereKey($id)->firstOrFail();
        if (filled($question->answer)) {
            return response()->json(['message' => 'لا يمكن حذف سؤال تمت الإجابة عنه بالفعل.'], 422);
        }

        $question->delete();

        return response()->json(['ok' => true]);
    }

    public function upsertNote(Request $request, string $clientId): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $data = $request->validate([
            'title' => ['nullable', 'string', 'max:255'],
            'body' => ['nullable', 'string', 'max:50000'],
            'citations' => ['nullable', 'array', 'max:100'],
            'updatedAt' => ['nullable', 'integer'],
        ]);

        $note = StudyNote::updateOrCreate(
            ['reader_id' => $reader->id, 'client_id' => substr($clientId, 0, 64)],
            [
                'title' => trim((string) ($data['title'] ?? '')) ?: 'ملاحظة علمية',
                'body' => $data['body'] ?? '',
                'citations' => $data['citations'] ?? [],
                'updated_at_ms' => (int) ($data['updatedAt'] ?? round(microtime(true) * 1000)),
            ]
        );

        return response()->json(['note' => $note->toFrontend()]);
    }

    public function bulkSync(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $items = $request->input('notes', []);
        if (is_array($items)) {
            foreach (array_slice($items, 0, 200) as $item) {
                $cid = substr((string) ($item['id'] ?? ''), 0, 64);
                if ($cid === '') continue;
                StudyNote::updateOrCreate(
                    ['reader_id' => $reader->id, 'client_id' => $cid],
                    [
                        'title' => trim((string) ($item['title'] ?? '')) ?: 'ملاحظة علمية',
                        'body' => (string) ($item['body'] ?? ''),
                        'citations' => is_array($item['citations'] ?? null) ? $item['citations'] : [],
                        'updated_at_ms' => (int) ($item['updatedAt'] ?? round(microtime(true) * 1000)),
                    ]
                );
            }
        }

        return response()->json([
            'notes' => $reader->notes()->get()->map->toFrontend()->values(),
        ]);
    }

    public function deleteNote(Request $request, string $clientId): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        StudyNote::where('reader_id', $reader->id)
            ->where('client_id', substr($clientId, 0, 64))
            ->delete();

        return response()->json(['ok' => true]);
    }

    public function tarteelSessions(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        return response()->json([
            'sessions' => $reader->tarteelSessions()->limit(50)->get()->map->toFrontend()->values(),
        ]);
    }

    private function sanitizeTarteelMistakes(mixed $raw): array
    {
        if (!is_array($raw)) return [];
        $out = [];
        foreach (array_slice($raw, 0, 80) as $m) {
            if (!is_array($m)) continue;
            $out[] = [
                'type' => in_array($m['type'] ?? '', ['missed', 'wrong'], true) ? $m['type'] : 'wrong',
                'ayahKey' => substr((string) ($m['ayahKey'] ?? ''), 0, 20),
                'surahName' => substr((string) ($m['surahName'] ?? ''), 0, 80),
                'numberInSurah' => (int) ($m['numberInSurah'] ?? 0),
                'expected' => substr((string) ($m['expected'] ?? ''), 0, 80),
                'heard' => substr((string) ($m['heard'] ?? ''), 0, 80),
            ];
        }
        return $out;
    }

    public function upsertTarteelSession(Request $request, string $clientId): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $cid = substr(trim($clientId), 0, 64);
        if ($cid === '') {
            return response()->json(['message' => 'معرّف الجلسة غير صالح.'], 422);
        }

        $data = $request->validate([
            'page' => ['required', 'integer', 'min:1', 'max:604'],
            'surahName' => ['nullable', 'string', 'max:120'],
            'accuracy' => ['required', 'integer', 'min:0', 'max:100'],
            'correct' => ['nullable', 'integer', 'min:0', 'max:2000'],
            'mistakes' => ['nullable', 'integer', 'min:0', 'max:2000'],
            'peeks' => ['nullable', 'integer', 'min:0', 'max:2000'],
            'engine' => ['nullable', 'string', 'max:24'],
            'mistakesList' => ['nullable', 'array'],
            'at' => ['nullable', 'integer'],
        ]);

        $session = TarteelSession::updateOrCreate(
            ['reader_id' => $reader->id, 'client_id' => $cid],
            [
                'page' => (int) $data['page'],
                'surah_name' => trim((string) ($data['surahName'] ?? '')) ?: null,
                'accuracy' => (int) $data['accuracy'],
                'correct_count' => (int) ($data['correct'] ?? 0),
                'mistakes_count' => (int) ($data['mistakes'] ?? 0),
                'peeks_count' => (int) ($data['peeks'] ?? 0),
                'engine' => in_array($data['engine'] ?? '', ['tarteel', 'webspeech'], true) ? $data['engine'] : 'webspeech',
                'mistakes' => $this->sanitizeTarteelMistakes($data['mistakesList'] ?? []),
                'recorded_at_ms' => (int) ($data['at'] ?? round(microtime(true) * 1000)),
            ]
        );

        return response()->json(['session' => $session->toFrontend()]);
    }

    public function bulkSyncTarteelSessions(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        $items = $request->input('sessions', []);
        if (is_array($items)) {
            foreach (array_slice($items, 0, 50) as $item) {
                if (!is_array($item)) continue;
                $cid = substr(trim((string) ($item['id'] ?? '')), 0, 64);
                $page = (int) ($item['page'] ?? 0);
                if ($cid === '' || $page < 1 || $page > 604) continue;

                TarteelSession::updateOrCreate(
                    ['reader_id' => $reader->id, 'client_id' => $cid],
                    [
                        'page' => $page,
                        'surah_name' => trim((string) ($item['surahName'] ?? '')) ?: null,
                        'accuracy' => max(0, min(100, (int) ($item['accuracy'] ?? 100))),
                        'correct_count' => max(0, (int) ($item['correct'] ?? 0)),
                        'mistakes_count' => max(0, (int) ($item['mistakes'] ?? 0)),
                        'peeks_count' => max(0, (int) ($item['peeks'] ?? 0)),
                        'engine' => in_array($item['engine'] ?? '', ['tarteel', 'webspeech'], true) ? $item['engine'] : 'webspeech',
                        'mistakes' => $this->sanitizeTarteelMistakes($item['mistakesList'] ?? []),
                        'recorded_at_ms' => (int) ($item['at'] ?? round(microtime(true) * 1000)),
                    ]
                );
            }
        }

        return response()->json([
            'sessions' => $reader->tarteelSessions()->limit(50)->get()->map->toFrontend()->values(),
        ]);
    }

    public function deleteTarteelSession(Request $request, string $clientId): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        TarteelSession::where('reader_id', $reader->id)
            ->where('client_id', substr($clientId, 0, 64))
            ->delete();

        return response()->json(['ok' => true]);
    }

    public function deleteAccount(Request $request): JsonResponse
    {
        $reader = $this->resolveReader($request);
        if (!$reader) {
            return response()->json(['message' => 'يرجى تسجيل الدخول أولًا.'], 401);
        }

        DB::table('reader_tokens')->where('reader_id', $reader->id)->delete();
        StudyNote::where('reader_id', $reader->id)->delete();
        TarteelSession::where('reader_id', $reader->id)->delete();
        $reader->delete();

        return response()->json(['ok' => true]);
    }
}
