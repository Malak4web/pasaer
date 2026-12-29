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
                        <strong>{{ $q->reader?->name ?: ($q->name ?: 'زائر') }}</strong>
                        @if ($q->reader)
                            <span class="badge" style="background:var(--primary-soft);color:var(--primary)" dir="ltr">{{ $q->reader->phone }}</span>
                        @endif
                        <span class="muted" style="font-size:13px">{{ $q->created_at->diffForHumans() }}</span>
                    </div>
                    <x-delete-form :action="route('admin.questions.destroy', $q)" confirm="هل تريد حذف هذا السؤال؟" />
                </div>

                <p style="margin:0;white-space:pre-line;line-height:1.8;font-size:15px">{{ $q->body }}</p>

                <form method="POST" action="{{ route('admin.questions.update', $q) }}" style="display:flex;flex-direction:column;gap:10px;border-top:1px solid var(--border);padding-top:12px">
                    @csrf @method('PUT')
                    <div>
                        <label style="display:block;font-size:13px;font-weight:600;margin-bottom:6px;color:var(--primary)">
                            <i class="ti ti-message-check" aria-hidden="true"></i>
                            رد الشيخ (يظهر مباشرةً في الحساب الشخصي للسائل)
                            @if ($q->answered_at)
                                <span class="muted" style="font-weight:400;margin-inline-start:6px">
                                    · أُجيب {{ $q->answered_at->diffForHumans() }}
                                    {{ $q->answer_read_at ? '· قرأه السائل' : '· لم يقرأه السائل بعد' }}
                                </span>
                            @endif
                        </label>
                        <textarea name="answer" rows="3" placeholder="اكتب رد الشيخ هنا ليصل مباشرةً إلى حساب السائل الشخصي..." style="width:100%;resize:vertical">{{ $q->answer }}</textarea>
                    </div>
                    <div style="display:flex;flex-wrap:wrap;gap:10px;align-items:center">
                        <select name="status" style="width:auto;min-width:150px">
                            @foreach ($statuses as $k => $lbl)
                                <option value="{{ $k }}" @selected($q->status === $k)>{{ $lbl }}</option>
                            @endforeach
                        </select>
                        <input type="text" name="admin_note" value="{{ $q->admin_note }}" placeholder="ملاحظة داخلية للفريق (لا تظهر للسائل)..." style="flex:1;min-width:200px">
                        <label style="display:inline-flex;align-items:center;gap:6px;font-size:13px;cursor:pointer;white-space:nowrap">
                            <input type="checkbox" name="is_public" value="1" @checked($q->is_public)>
                            نشر في الفتاوى العامة (بلا اسم السائل)
                        </label>
                        <button class="btn btn-primary btn-sm"><i class="ti ti-send" aria-hidden="true"></i> حفظ وإرسال الرد</button>
                    </div>
                </form>
            </article>
        @endforeach
    </div>

    <div style="margin-top:16px">
        <x-pager :paginator="$questions" />
    </div>
@endif
@endsection
