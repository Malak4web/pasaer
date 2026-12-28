<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Reader;
use Illuminate\Http\Request;

class ReaderController extends Controller
{
    public function index(Request $request)
    {
        $q = trim((string) $request->query('q', ''));

        $items = Reader::withCount('notes')
            ->when($q !== '', function ($query) use ($q) {
                $query->where(function ($sub) use ($q) {
                    $sub->where('name', 'like', "%{$q}%")
                        ->orWhere('phone', 'like', "%{$q}%");
                });
            })
            ->latest()
            ->paginate(30)
            ->withQueryString();

        return view('admin.readers.index', [
            'items' => $items,
            'q' => $q,
            'totalReaders' => Reader::count(),
        ]);
    }

    public function destroy(Reader $reader)
    {
        $name = $reader->name;
        $reader->delete();

        return back()->with('success', "تم حذف حساب «{$name}» بنجاح.");
    }
}
