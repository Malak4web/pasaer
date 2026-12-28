@extends('admin.layout')
@section('title', 'الأعضاء المسجلون (طلاب العلم)')
@section('crumb', 'الأعضاء المسجلون')

@section('content')
<div class="page-head">
    <div>
        <h1>الأعضاء المسجلون (طلاب العلم)</h1>
        <p>إجمالي المسجلين في دفتر طالب العلم: <strong>{{ $totalReaders }}</strong> عضو.</p>
    </div>
    <form method="GET" action="{{ route('admin.readers.index') }}" style="display:flex;gap:8px;align-items:center">
        <input type="search" name="q" value="{{ $q }}" placeholder="ابحث بالاسم أو رقم الموبايل..." class="input" style="min-width:240px">
        <button type="submit" class="btn btn-primary btn-sm"><i class="ti ti-search" aria-hidden="true"></i> بحث</button>
        @if ($q !== '')
            <a href="{{ route('admin.readers.index') }}" class="btn btn-secondary btn-sm">مسح</a>
        @endif
    </form>
</div>

<div class="card">
    @if ($items->isEmpty())
        <div style="padding:40px 20px;text-align:center;color:var(--text-3)">
            لا يوجد أعضاء مسجلون {{ $q !== '' ? 'مطابقون للبحث' : 'حتى الآن' }}.
        </div>
    @else
        <div class="table-wrap">
            <table>
                <thead>
                    <tr>
                        <th>العضو</th>
                        <th>رقم الموبايل</th>
                        <th>الملاحظات</th>
                        <th class="hide-sm">تاريخ التسجيل</th>
                        <th class="hide-sm">آخر دخول</th>
                        <th></th>
                    </tr>
                </thead>
                <tbody>
                @foreach ($items as $r)
                    <tr>
                        <td>
                            <span class="me">
                                <span class="avatar" aria-hidden="true">{{ mb_substr($r->name, 0, 1) }}</span>
                                <span class="me-info"><strong>{{ $r->name }}</strong></span>
                            </span>
                        </td>
                        <td class="num" dir="ltr" style="text-align:start">{{ $r->phone }}</td>
                        <td><span class="badge badge-published">{{ $r->notes_count }} ملاحظة</span></td>
                        <td class="num hide-sm">{{ $r->created_at?->format('Y-m-d') }}</td>
                        <td class="num hide-sm">{{ $r->last_login_at?->diffForHumans() ?? '—' }}</td>
                        <td class="row-actions">
                            <x-delete-form :action="route('admin.readers.destroy', $r)" label="حساب {{ $r->name }}" />
                        </td>
                    </tr>
                @endforeach
                </tbody>
            </table>
        </div>

        @if ($items->hasPages())
            <div style="padding:14px 16px;border-top:1px solid var(--border)">
                {{ $items->links() }}
            </div>
        @endif
    @endif
</div>
@endsection
