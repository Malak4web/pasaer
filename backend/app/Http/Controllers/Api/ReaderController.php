<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Reader;
use App\Models\StudyNote;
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

    private function resolveReader(Request $request): ?Reader
    {
        $bearer = $request->bearerToken();
        if (!$bearer) return null;

        $hash = hash('sha256', $bearer);
        $row = DB::table('reader_tokens')->where('token_hash', $hash)->first();
        if (!$row) return null;

        DB::table('reader_tokens')->where('id', $row->id)->update(['last_used_at' => now()]);
        return Reader::find($row->reader_id);
    }

    private function readerPayload(Reader $reader): array
    {
        return [
            'id' => $reader->id,
            'name' => $reader->name,
            'phone' => $reader->phone,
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
}
