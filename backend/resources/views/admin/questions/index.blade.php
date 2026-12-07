@extends('admin.layout')
@section('title', 'أسئلة واقتراحات الزوار')
@section('crumb', 'أسئلة الزوار')

@section('content')
<div class="page-head">
    <div>
        <h1>أسئلة واقتراحات الزوار</h1>
        <p>رسائل واستفسارات الزوار عبر نموذج «اسأل الشيخ / اقترح موضوعًا».</p>
    </div>
</div>

<div class="card card-pad" style="display:flex;flex-wrap:wrap;gap:8px;align-items:center;margin-bottom:18px">
    <a href="{{ route('admin.questions.index') }}" class="btn btn-sm {{ !request('status') ? 'btn-primary' : 'btn-secondary' }}">
        الكل ({{ $counts['all'] }})
    </a>
    <a href="{{ route('admin.questions.index', ['status' => 'new']) }}" class="btn btn-sm {{ request('status') === 'new' ? 'btn-primary' : 'btn-secondary' }}">
        جديد ({{ $counts['new'] }})
    </a>
    <a href="{{ route('admin.questions.index', ['status' => 'reviewed']) }}" class="btn btn-sm {{ request('status') === 'reviewed' ? 'btn-primary' : 'btn-secondary' }}">
        قيد المراجعة ({{ $counts['reviewed'] }})
    </a>
    <a href="{{ route('admin.questions.index', ['status' => 'answered']) }}" class="btn btn-sm {{ request('status') === 'answered' ? 'btn-primary' : 'btn-secondary' }}">
        تمت الإجابة ({{ $counts['answered'] }})
    </a>
</div>

@if ($questions->isEmpty())
    <div class="card empty">
        <i class="ti ti-message-question" aria-hidden="true"></i>
        لا توجد أسئلة أو اقتراحات في هذا القسم حاليًا.
    </div>
@else
    <div style="display:flex;flex-direction:column;gap:14px">
        @foreach ($questions as $q)
            <article class="card card-pad" style="display:flex;flex-direction:column;gap:12px">
                <div style="display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:8px">
                    <div style="display:flex;align-items:center;gap:8px;flex-wrap:wrap">
                        <span class="badge">{{ $kinds[$q->kind] ?? $q->kind }}</span>
                        @if ($q->topic)
                            <span class="badge" style="background:var(--surface)">{{ $q->topic->name }}</span>
                        @endif
                        <strong>{{ $q->name ?: 'زائر' }}</strong>
                        <span class="muted" style="font-size:13px">{{ $q->created_at->diffForHumans() }}</span>
                    </div>
                    <x-delete-form :action="route('admin.questions.destroy', $q)" confirm="هل تريد حذف هذا السؤال؟" />
                </div>

                <p style="margin:0;white-space:pre-line;line-height:1.8;font-size:15px">{{ $q->body }}</p>

                <form method="POST" action="{{ route('admin.questions.update', $q) }}" style="display:flex;flex-wrap:wrap;gap:10px;align-items:center;border-top:1px solid var(--border);padding-top:12px">
                    @csrf @method('PUT')
                    <select name="status" style="width:auto;min-width:150px">
                        @foreach ($statuses as $k => $lbl)
                            <option value="{{ $k }}" @selected($q->status === $k)>{{ $lbl }}</option>
                        @endforeach
                    </select>
                    <input type="text" name="admin_note" value="{{ $q->admin_note }}" placeholder="ملاحظة داخلية للفريق (اختياري)..." style="flex:1;min-width:200px">
                    <button class="btn btn-secondary btn-sm"><i class="ti ti-check" aria-hidden="true"></i> حفظ</button>
                </form>
            </article>
        @endforeach
    </div>

    <div style="margin-top:16px">
        <x-pager :paginator="$questions" />
    </div>
@endif
@endsection
