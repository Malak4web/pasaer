import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/theme_provider.dart';
import '../../core/database/app_database.dart';
import '../../core/models/content_models.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/arabic_utils.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../../core/widgets/quote_card_sheet.dart';

class BooksScreen extends ConsumerStatefulWidget {
  const BooksScreen({super.key});

  @override
  ConsumerState<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends ConsumerState<BooksScreen> {
  final _searchCtrl = TextEditingController();
  String? _selectedCategory;
  List<LibraryCategory> _categories = const [];
  List<LibraryBook> _books = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref.read(apiClientProvider).get(
        '/library/books',
        query: {
          'category': _selectedCategory,
          'q': _searchCtrl.text.trim(),
        },
      ) as Map<String, dynamic>;

      final cats = (data['categories'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(LibraryCategory.fromJson)
          .toList();
      final books = (data['books'] as List? ?? data['data'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(LibraryBook.fromJson)
          .toList();

      if (mounted) {
        setState(() {
          _categories = cats;
          _books = books;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: const Text('المكتبة الأزهرية والتراثية')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'ابحث باسم الكتاب أو المؤلف...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: _load,
                ),
              ),
            ),
          ),
          if (_categories.isNotEmpty)
            SizedBox(
              height: 42,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: const Text('الكل'),
                      selected: _selectedCategory == null,
                      onSelected: (_) {
                        setState(() => _selectedCategory = null);
                        _load();
                      },
                    ),
                  ),
                  ..._categories.map(
                    (cat) => Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        label: Text(
                          '${cat.name} (${ArabicUtils.toArabicDigits(cat.count)})',
                        ),
                        selected: _selectedCategory == cat.slug,
                        onSelected: (_) {
                          setState(() => _selectedCategory = cat.slug);
                          _load();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: _loading
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: BasaerShimmerList(count: 6),
                  )
                : _error != null
                    ? BasaerStateView(
                        icon: Icons.local_library_rounded,
                        title: 'تعذّر تحميل المكتبة',
                        subtitle: _error,
                        actionLabel: 'إعادة المحاولة',
                        onAction: _load,
                      )
                    : _books.isEmpty
                        ? const BasaerStateView(
                            icon: Icons.menu_book_outlined,
                            title: 'لا توجد كتب مطابقة للبحث',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 40),
                            itemCount: _books.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 10),
                            itemBuilder: (_, i) {
                              final b = _books[i];
                              return Material(
                                color: c.card,
                                borderRadius: BorderRadius.circular(18),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () => context.push('/books/${b.id}', extra: b),
                                  child: Container(
                                    padding: const EdgeInsets.all(15),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(color: c.border),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 46,
                                          height: 58,
                                          decoration: BoxDecoration(
                                            color: c.primarySoft,
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Icon(
                                            Icons.auto_stories_rounded,
                                            color: c.primary,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                b.title,
                                                style: TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: c.text,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                b.author,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  color: c.text2,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(Icons.chevron_left_rounded, color: c.text3),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

class BookReaderScreen extends ConsumerStatefulWidget {
  final int bookId;
  final LibraryBook? initialBook;

  const BookReaderScreen({
    super.key,
    required this.bookId,
    this.initialBook,
  });

  @override
  ConsumerState<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends ConsumerState<BookReaderScreen> {
  int _page = 1;
  int _totalPages = 1;
  String _bookTitle = '';
  String _pageText = '';
  bool _loading = true;
  bool _focusMode = false;
  double _fontSize = 20;
  String? _error;

  @override
  void initState() {
    super.initState();
    _bookTitle = widget.initialBook?.title ?? 'قارئ الكتب';
    _loadBookMetaAndPage(1);
  }

  Future<void> _loadBookMetaAndPage(int pg) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(apiClientProvider);
      if (_totalPages <= 1) {
        final meta = await api.get('/library/books/${widget.bookId}');
        if (meta is Map<String, dynamic>) {
          _bookTitle = (meta['title'] ?? _bookTitle).toString();
          _totalPages = (meta['pages'] as num?)?.toInt() ??
              (meta['total_pages'] as num?)?.toInt() ??
              1;
        }
      }
      final res = await api.get('/library/books/${widget.bookId}/page/$pg');
      String text = '';
      if (res is Map<String, dynamic>) {
        text = (res['text'] ?? res['content'] ?? res['body'] ?? '').toString();
        final tp = (res['total_pages'] as num?)?.toInt();
        if (tp != null && tp > 0) _totalPages = tp;
      }
      if (mounted) {
        setState(() {
          _page = pg;
          _pageText = text.replaceAll(RegExp(r'<[^>]*>'), '').trim();
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: _focusMode
          ? null
          : AppBar(
              title: Text(_bookTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  onPressed: () =>
                      setState(() => _fontSize = (_fontSize - 2).clamp(16, 32)),
                  icon: const Icon(Icons.text_decrease_rounded),
                ),
                IconButton(
                  onPressed: () =>
                      setState(() => _fontSize = (_fontSize + 2).clamp(16, 32)),
                  icon: const Icon(Icons.text_increase_rounded),
                ),
                IconButton(
                  onPressed: () => ref.read(themeControllerProvider.notifier).cycle(),
                  icon: const Icon(Icons.palette_outlined),
                ),
                IconButton(
                  tooltip: 'حفظ فائدة من هذه الصفحة',
                  onPressed: _pageText.isEmpty
                      ? null
                      : () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final now = DateTime.now().millisecondsSinceEpoch;
                          await AppDatabase.instance.upsertNote(
                            StudyNoteModel(
                              clientId: 'book_${widget.bookId}_$now',
                              title: '$_bookTitle · ص ${ArabicUtils.toArabicDigits(_page)}',
                              body: _pageText.length > 500
                                  ? '${_pageText.substring(0, 500)}...'
                                  : _pageText,
                              sourceType: 'book',
                              sourceRef: '${widget.bookId}:$_page',
                              updatedAtMs: now,
                              synced: false,
                            ),
                          );
                          if (mounted) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('حُفظت الفائدة في دفتر طالب العلم'),
                              ),
                            );
                          }
                        },
                  icon: const Icon(Icons.edit_note_rounded),
                ),
              ],
            ),
      body: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 4))
          : _error != null
              ? BasaerStateView(
                  icon: Icons.menu_book_rounded,
                  title: 'تعذّر فتح الصفحة',
                  subtitle: _error,
                  actionLabel: 'إعادة المحاولة',
                  onAction: () => _loadBookMetaAndPage(_page),
                )
              : GestureDetector(
                  onTap: () => setState(() => _focusMode = !_focusMode),
                  onLongPress: () {
                    if (_pageText.isNotEmpty) {
                      QuoteCardSheet.show(
                        context,
                        quote: _pageText.length > 260
                            ? '${_pageText.substring(0, 260)}...'
                            : _pageText,
                        reference: '$_bookTitle · ص ${ArabicUtils.toArabicDigits(_page)}',
                      );
                    }
                  },
                  child: SafeArea(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 90),
                      children: [
                        Text(
                          _pageText.isEmpty ? 'هذه الصفحة فارغة.' : _pageText,
                          style: AppTheme.readingStyle(
                            context,
                            fontSize: _fontSize,
                            height: 1.95,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
      bottomNavigationBar: _focusMode
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: c.card,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed:
                          _page > 1 ? () => _loadBookMetaAndPage(_page - 1) : null,
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: const Text('السابقة'),
                    ),
                    Text(
                      'صفحة ${ArabicUtils.toArabicDigits(_page)} / ${ArabicUtils.toArabicDigits(_totalPages)}',
                      style: TextStyle(fontWeight: FontWeight.w700, color: c.primary),
                    ),
                    TextButton.icon(
                      onPressed: _page < _totalPages
                          ? () => _loadBookMetaAndPage(_page + 1)
                          : null,
                      icon: const Icon(Icons.chevron_left_rounded),
                      label: const Text('التالية'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
