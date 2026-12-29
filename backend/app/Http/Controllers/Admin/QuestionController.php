<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Question;
use App\Services\FcmService;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class QuestionController extends Controller
{
    public function index(Request $request)
    {
        $q = Question::with(['topic', 'reader'])->latest();

        if ($request->filled('status') && array_key_exists($request->status, Question::STATUSES)) {
            $q->where('status', $request->status);
        }
        if ($request->filled('kind') && array_key_exists($request->kind, Question::KINDS)) {
            $q->where('kind', $request->kind);
        }

        return view('admin.questions.index', [
            'questions' => $q->paginate(20)->withQueryString(),
            'statuses' => Question::STATUSES,
            'kinds' => Question::KINDS,
            'counts' => [
                'all' => Question::count(),
                'new' => Question::where('status', 'new')->count(),
                'reviewed' => Question::where('status', 'reviewed')->count(),
                'answered' => Question::where('status', 'answered')->count(),
            ],
        ]);
    }

    public function update(Request $request, Question $question)
    {
        $data = $request->validate([
            'status' => ['required', 'in:' . implode(',', array_keys(Question::STATUSES))],
            'admin_note' => ['nullable', 'string', 'max:1000'],
            'answer' => ['nullable', 'string', 'max:5000'],
            'is_public' => ['nullable', 'boolean'],
        ]);

        $answer = trim((string) ($data['answer'] ?? ''));
        $data['answer'] = $answer !== '' ? $answer : null;
        $data['is_public'] = $request->boolean('is_public') && $data['answer'] !== null;

        if ($data['answer'] !== null) {
            if (in_array($data['status'], ['new', 'reviewed'], true)) {
                $data['status'] = 'answered';
            }
            if ($question->answer !== $data['answer']) {
                $data['answered_at'] = now();
                $data['answer_read_at'] = null;
            }
        }

        $isNewOrUpdatedAnswer = $data['answer'] !== null && $question->answer !== $data['answer'];

        $question->update($data);

        if ($isNewOrUpdatedAnswer && $question->reader_id) {
            app(FcmService::class)->sendToReader(
                (int) $question->reader_id,
                'وصل ردّ الشيخ على سؤالك',
                Str::limit($data['answer'], 110),
                [
                    'type' => 'question_reply',
                    'question_id' => (string) $question->id,
                ]
            );
        }

        return back()->with('success', $data['answer'] !== null
            ? 'تم حفظ رد الشيخ وإرساله إلى حساب السائل الشخصي.'
            : 'تم تحديث حالة السؤال.');
    }

    public function destroy(Question $question)
    {
        $question->delete();

        return back()->with('success', 'تم حذف الرسالة.');
    }
}
