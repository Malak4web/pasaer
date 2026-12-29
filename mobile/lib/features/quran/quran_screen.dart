import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/theme_provider.dart';
import '../../core/audio/audio_provider.dart';
import '../../core/audio/basaer_audio_handler.dart';
import '../../core/database/app_database.dart';
import '../../core/models/content_models.dart';
import '../../core/utils/arabic_utils.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../../core/widgets/quote_card_sheet.dart';
import 'mushaf_design.dart';
import 'quran_data.dart';
import 'quran_range_sheet.dart';
import 'quran_repository.dart';
import 'quran_search_engine.dart';
import 'quran_search_sheet.dart';

class QuranScreen extends ConsumerStatefulWidget {
  const QuranScreen({super.key});

  @override
  ConsumerState<QuranScreen> createState() => _QuranScreenState();
}

class _QuranScreenState extends ConsumerState<QuranScreen> {
  String _riwayahId = QuranData.riwayat.first.id;
  String _reciterId = QuranData.reciters.first.id;
  String _tafsirId = QuranData.tafsirs.first.id;

  /// وضع المصحف (صفحة كاملة ٦٠٤ صفحة) هو الافتراضي تمامًا مثل الويب
  bool _isMushafMode = true;
  int _currentPage = 1; // 1..604
  int _currentSurah = 1; // 1..114
  MushafDesignSettings _design = const MushafDesignSettings();
  bool _focusMode = false;
  bool _loading = true;
  String? _error;

  MushafMeta? _meta;
  Map<int, List<QuranAyah>> _surahs = {};
  Set<String> _bookmarkedKeys = {};
  final QuranSearchEngine _searchEngine = QuranSearchEngine();
  String? _highlightedAyahKey;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
    _restorePrefsAndLoad();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _restorePrefsAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    _riwayahId = prefs.getString('quran_riwayah') ?? QuranData.riwayat.first.id;
    _reciterId = prefs.getString('quran_reciter') ?? QuranData.reciters.first.id;
    _currentPage = (prefs.getInt('quran_last_page') ?? 1).clamp(1, 604);
    _currentSurah = (prefs.getInt('quran_last_surah') ?? 1).clamp(1, 114);
    _design = await MushafDesignSettings.load();
    _isMushafMode = prefs.getBool('quran_mushaf_mode') ?? true;

    _pageController.dispose();
    _pageController = PageController(initialPage: _currentPage - 1);

    await _loadBookmarks();
    await _loadAll();
  }

  Future<void> _loadBookmarks() async {
    final rows = await AppDatabase.instance.getQuranBookmarks();
    if (mounted) {
      setState(() {
        _bookmarkedKeys = rows.map((r) => r['ayah_key'] as String).toSet();
      });
    }
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(quranRepositoryProvider);
      final results = await Future.wait([
        repo.loadMushafMeta(),
        repo.loadRiwayah(_riwayahId),
      ]);
      if (mounted) {
        final meta = results[0] as MushafMeta;
        final surahs = results[1] as Map<int, List<QuranAyah>>;
        _searchEngine.buildIndex(
          riwayahId: _riwayahId,
          surahs: surahs,
          meta: meta,
        );
        final firstEntry = meta.pages[_currentPage]?.firstOrNull;
        setState(() {
          _meta = meta;
          _surahs = surahs;
          if (firstEntry != null) _currentSurah = firstEntry.surah;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'تعذّر تحميل بيانات المصحف. تأكد من اتصالك بالإنترنت لأول مرة فقط.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _goToPage(int page) async {
    final clamped = page.clamp(1, 604);
    final entries = _meta?.pages[clamped];
    setState(() {
      _currentPage = clamped;
      if (entries != null && entries.isNotEmpty) {
        _currentSurah = entries.first.surah;
      }
    });
    if (_isMushafMode && _pageController.hasClients) {
      _pageController.jumpToPage(clamped - 1);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quran_last_page', clamped);
    await prefs.setInt('quran_last_surah', _currentSurah);
  }

  Future<void> _selectSurah(int surah) async {
    final startPage = _meta?.surahStartPage[surah] ?? 1;
    setState(() {
      _currentSurah = surah;
      _currentPage = startPage;
    });
    if (_isMushafMode && _pageController.hasClients) {
      _pageController.jumpToPage(startPage - 1);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('quran_last_surah', surah);
    await prefs.setInt('quran_last_page', startPage);
  }

  Future<void> _selectRiwayah(String id) async {
    setState(() => _riwayahId = id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('quran_riwayah', id);
    await _loadAll();
  }

  Future<void> _toggleViewMode() async {
    HapticFeedback.selectionClick();
    final next = !_isMushafMode;
    setState(() => _isMushafMode = next);
    if (next) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(_currentPage - 1);
        }
      });
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('quran_mushaf_mode', next);
  }

  void _playCurrentSurah() {
    final reciter = QuranData.reciters.firstWhere(
      (r) => r.id == _reciterId,
      orElse: () => QuranData.reciters.first,
    );
    final surahName = 'سورة ${QuranData.surahNames[_currentSurah]}';
    ref.read(audioControllerProvider.notifier).playTrack(
          BasaerTrack(
            id: 'quran_${reciter.id}_$_currentSurah',
            title: surahName,
            subtitle: reciter.name,
            url: reciter.surahUrl(_currentSurah),
          ),
        );
  }

  void _openSurahPicker() {
    final searchCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        expand: false,
        builder: (_, scrollCtrl) => StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = ArabicUtils.normalize(searchCtrl.text);
            final matches = List.generate(114, (i) => i + 1).where((surahNum) {
              if (q.isEmpty) return true;
              final name = ArabicUtils.normalize(QuranData.surahNames[surahNum]);
              return name.contains(q) || surahNum.toString() == q;
            }).toList();

            return Column(
              children: [
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextField(
                    controller: searchCtrl,
                    onChanged: (_) => setModalState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم السورة أو رقمها...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.separated(
                    controller: scrollCtrl,
                    itemCount: matches.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final surahNum = matches[i];
                      final count = _surahs[surahNum]?.length ?? 0;
                      final startPg = _meta?.surahStartPage[surahNum];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: context.colors.primarySoft,
                          child: Text(
                            ArabicUtils.toArabicDigits(surahNum),
                            style: TextStyle(
                              color: context.colors.primary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        title: Text(
                          'سورة ${QuranData.surahNames[surahNum]}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: startPg != null
                            ? Text('صفحة ${ArabicUtils.toArabicDigits(startPg)}')
                            : null,
                        trailing: count > 0
                            ? Text(ArabicUtils.formatAyahCount(count))
                            : null,
                        selected: surahNum == _currentSurah,
                        onTap: () {
                          Navigator.pop(ctx);
                          _selectSurah(surahNum);
                        },
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openAyahSheet(QuranAyah ayah) {
    HapticFeedback.lightImpact();
    final surahName = 'سورة ${QuranData.surahNames[ayah.surah]}';
    final ayahKey = '${ayah.surah}:${ayah.verse}';
    String selectedTafsir = _tafsirId;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final isBookmarked = _bookmarkedKeys.contains(ayahKey);
          return DraggableScrollableSheet(
            initialChildSize: 0.62,
            minChildSize: 0.4,
            maxChildSize: 0.9,
            expand: false,
            builder: (_, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Text(
                      '$surahName · آية ${ArabicUtils.toArabicDigits(ayah.verse)}',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: context.colors.primary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'حفظ علامة',
                      onPressed: () async {
                        final added = await AppDatabase.instance.toggleQuranBookmark(
                          surah: ayah.surah,
                          surahName: surahName,
                          ayah: ayah.verse,
                          text: ayah.text,
                        );
                        await _loadBookmarks();
                        setModalState(() {});
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                added ? 'تم حفظ العلامة على الآية' : 'تمت إزالة العلامة',
                              ),
                            ),
                          );
                        }
                      },
                      icon: Icon(
                        isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        color: context.colors.primary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'أضف لدفتر طالب العلم',
                      onPressed: () async {
                        final now = DateTime.now().millisecondsSinceEpoch;
                        await AppDatabase.instance.upsertNote(
                          StudyNoteModel(
                            clientId: 'quran_$now',
                            title: '$surahName — آية ${ArabicUtils.toArabicDigits(ayah.verse)}',
                            body: ayah.text,
                            sourceType: 'quran',
                            sourceRef: ayahKey,
                            updatedAtMs: now,
                            synced: false,
                          ),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('حُفظت الآية في دفتر طالب العلم')),
                          );
                        }
                      },
                      icon: const Icon(Icons.edit_note_rounded),
                    ),
                    IconButton(
                      tooltip: 'بطاقة اقتباس مصورة',
                      onPressed: () {
                        Navigator.pop(ctx);
                        QuoteCardSheet.show(
                          context,
                          quote: '﴿${ayah.text}﴾',
                          reference:
                              '$surahName · الآية ${ArabicUtils.toArabicDigits(ayah.verse)}',
                        );
                      },
                      icon: const Icon(Icons.image_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.colors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    ayah.text,
                    textAlign: TextAlign.center,
                    style: AppTheme.quranStyle(
                      context,
                      fontSize: 22,
                      fontFamily: QuranData.fontForRiwayah(_riwayahId),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: QuranData.tafsirs.map((t) {
                      final active = t.id == selectedTafsir;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          label: Text(t.shortName),
                          selected: active,
                          onSelected: (_) {
                            setModalState(() => selectedTafsir = t.id);
                            _tafsirId = t.id;
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),
                FutureBuilder<String>(
                  future: ref.read(quranRepositoryProvider).fetchTafsir(
                        surah: ayah.surah,
                        ayah: ayah.verse,
                        tafsirId: selectedTafsir,
                      ),
                  builder: (_, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    return Text(
                      snap.data ?? 'تعذّر جلب التفسير حاليًا.',
                      style: AppTheme.readingStyle(context, fontSize: 18, height: 1.85),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// بناء صفحة مصحف كاملة متصلة (تمامًا مثل المصحف الورقي ونسخة الويب)
  Widget _buildMushafPage(int pageNumber) {
    final repo = ref.read(quranRepositoryProvider);
    final entries = _meta?.pages[pageNumber] ?? const [];
    if (entries.isEmpty) {
      return const Center(child: Text('جارٍ تجهيز الصفحة...'));
    }

    final juzNum = entries.first.juz;
    final headerSurah = entries.first.surah;

    // تجميع آيات الصفحة حسب السورة لعرض ترويسة السورة والبسملة عند بداية أي سورة في الصفحة
    final blocks = <({int surah, List<MushafPageEntry> items})>[];
    for (final e in entries) {
      if (blocks.isEmpty || blocks.last.surah != e.surah) {
        blocks.add((surah: e.surah, items: [e]));
      } else {
        blocks.last.items.add(e);
      }
    }

    final preset = _design.preset;
    return GestureDetector(
      onTap: () => setState(() => _focusMode = !_focusMode),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          14,
          _focusMode ? 18 : 10,
          14,
          _focusMode ? 40 : 190,
        ),
        child: OrnateMushafFrame(
          preset: preset,
          ornate: _design.ornateFrame,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // رأس الصفحة (اسم السورة يمينًا ورقم الجزء يسارًا)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'سورة ${QuranData.surahNames[headerSurah]}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: preset.ornament,
                    ),
                  ),
                  Text(
                    'الجزء ${ArabicUtils.toArabicDigits(juzNum)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: preset.ink.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(
                  color: preset.ornament.withValues(alpha: 0.25),
                  height: 1,
                ),
              ),

              // محتوى الصفحة المتصل
              ...blocks.map((block) {
                final startsAtVerse1 = block.items.first.verse == 1;
                final spans = <InlineSpan>[];

                for (final entry in block.items) {
                  final text = repo.ayahText(_riwayahId, entry.surah, entry.verse);
                  final ayahKey = '${entry.surah}:${entry.verse}';
                  final marked = _bookmarkedKeys.contains(ayahKey) ||
                      _highlightedAyahKey == ayahKey;
                  final ayahObj = QuranAyah(
                    surah: entry.surah,
                    verse: entry.verse,
                    text: text,
                  );

                  spans.add(
                    TextSpan(
                      text: '$text ',
                      style: AppTheme.quranStyle(
                        context,
                        fontSize: _design.fontSize,
                        height: _design.lineHeight,
                        color: preset.ink,
                        fontFamily: QuranData.fontForRiwayah(_riwayahId),
                      ).copyWith(
                        backgroundColor: marked
                            ? preset.accent.withValues(alpha: 0.16)
                            : null,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => _openAyahSheet(ayahObj),
                    ),
                  );
                  spans.add(
                    TextSpan(
                      text: '﴿${ArabicUtils.toArabicDigits(entry.verse)}﴾ ',
                      style: TextStyle(
                        color: preset.accent,
                        fontSize: _design.fontSize * 0.72,
                        fontWeight: FontWeight.w700,
                        height: _design.lineHeight,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () => _openAyahSheet(ayahObj),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (startsAtVerse1) ...[
                      Container(
                        margin: const EdgeInsets.only(top: 6, bottom: 10),
                        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
                        decoration: BoxDecoration(
                          color: preset.bannerBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: preset.ornament.withValues(alpha: 0.55),
                            width: _design.ornateFrame ? 1.4 : 1.0,
                          ),
                        ),
                        child: Text(
                          'سورة ${QuranData.surahNames[block.surah]}',
                          textAlign: TextAlign.center,
                          style: AppTheme.readingStyle(
                            context,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: preset.ornament,
                          ),
                        ),
                      ),
                      if (block.surah != 1 && block.surah != 9)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                            textAlign: TextAlign.center,
                            style: AppTheme.quranStyle(
                              context,
                              fontSize: _design.fontSize - 2,
                              height: 1.8,
                              color: preset.accent,
                              fontFamily: QuranData.fontForRiwayah(_riwayahId),
                            ),
                          ),
                        ),
                    ],
                    Text.rich(
                      TextSpan(children: spans),
                      textAlign: TextAlign.justify,
                      textDirection: TextDirection.rtl,
                    ),
                    const SizedBox(height: 8),
                  ],
                );
              }),

              // تذييل الصفحة
              const SizedBox(height: 14),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: preset.bannerBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: preset.ornament.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'صفحة ${ArabicUtils.toArabicDigits(pageNumber)} من ٦٠٤',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: preset.ornament,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// وضع عرض الآيات (آية بآية) اختياري للتبديل السريع
  Widget _buildVersesListMode(RiwayahOption riwayah) {
    final c = context.colors;
    final ayahs = _surahs[_currentSurah] ?? const [];

    return GestureDetector(
      onTap: () => setState(() => _focusMode = !_focusMode),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 210),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            decoration: BoxDecoration(
              color: c.sand,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.sandText.withValues(alpha: 0.22)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'السورة السابقة',
                  onPressed: _currentSurah > 1
                      ? () => _selectSurah(_currentSurah - 1)
                      : null,
                  icon: const Directionality(
                    textDirection: TextDirection.ltr,
                    child: Icon(Icons.chevron_right_rounded),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'سورة ${QuranData.surahNames[_currentSurah]}',
                        style: AppTheme.readingStyle(
                          context,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: c.sandText,
                        ),
                      ),
                      Text(
                        'برواية ${riwayah.name} · ${ArabicUtils.formatAyahCount(ayahs.length)}',
                        style: TextStyle(fontSize: 12, color: c.text2),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'السورة التالية',
                  onPressed: _currentSurah < 114
                      ? () => _selectSurah(_currentSurah + 1)
                      : null,
                  icon: const Directionality(
                    textDirection: TextDirection.ltr,
                    child: Icon(Icons.chevron_left_rounded),
                  ),
                ),
              ],
            ),
          ),
          if (_currentSurah != 1 && _currentSurah != 9) ...[
            const SizedBox(height: 16),
            Text(
              'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
              textAlign: TextAlign.center,
              style: AppTheme.quranStyle(
                context,
                fontSize: _design.fontSize - 2,
                color: c.primary,
                fontFamily: QuranData.fontForRiwayah(_riwayahId),
              ),
            ),
          ],
          const SizedBox(height: 12),
          ...ayahs.map((ayah) {
            final marked = _bookmarkedKeys.contains('${ayah.surah}:${ayah.verse}');
            return InkWell(
              onTap: () => _openAyahSheet(ayah),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                decoration: BoxDecoration(
                  color: marked ? c.primarySoft : c.card,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: marked ? c.primary.withValues(alpha: 0.35) : c.border,
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${ayah.text} ',
                        style: AppTheme.quranStyle(
                          context,
                          fontSize: _design.fontSize,
                          fontFamily: QuranData.fontForRiwayah(_riwayahId),
                        ),
                      ),
                      TextSpan(
                        text: '﴿${ArabicUtils.toArabicDigits(ayah.verse)}﴾',
                        style: TextStyle(
                          color: c.primary,
                          fontSize: _design.fontSize * 0.72,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.justify,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final riwayah = QuranData.riwayat.firstWhere(
      (r) => r.id == _riwayahId,
      orElse: () => QuranData.riwayat.first,
    );

    return Scaffold(
      appBar: _focusMode
          ? null
          : AppBar(
              titleSpacing: 12,
              title: InkWell(
                onTap: _openSurahPicker,
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        'سورة ${QuranData.surahNames[_currentSurah]}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
                  ],
                ),
              ),
              actions: [
                // محرك البحث القرآني الفائق
                IconButton(
                  tooltip: 'البحث الفائق في المصحف',
                  onPressed: _searchEngine.isReady
                      ? () => QuranSearchSheet.show(
                            context,
                            engine: _searchEngine,
                            currentSurah: _currentSurah,
                            onNavigateToPage: (page, {surah, verse}) {
                              setState(() {
                                _highlightedAyahKey = (surah != null && verse != null)
                                    ? '$surah:$verse'
                                    : null;
                              });
                              _goToPage(page);
                            },
                            onOpenAyahTafsir: _openAyahSheet,
                          )
                      : null,
                  icon: Icon(Icons.search_rounded, color: c.text, size: 22),
                ),
                // التبديل بين وضع المصحف الكامل ووضع الآيات
                IconButton(
                  tooltip: _isMushafMode ? 'التبديل لوضع الآيات' : 'التبديل لوضع المصحف الكامل',
                  onPressed: _toggleViewMode,
                  icon: Icon(
                    _isMushafMode ? Icons.view_agenda_outlined : Icons.menu_book_rounded,
                    color: c.primary,
                    size: 21,
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'اختر الرواية (٨ روايات)',
                  initialValue: _riwayahId,
                  onSelected: _selectRiwayah,
                  itemBuilder: (_) => QuranData.riwayat
                      .map((r) => PopupMenuItem(value: r.id, child: Text(r.name)))
                      .toList(),
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 11),
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.primarySoft,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Center(
                      child: Text(
                        riwayah.shortName,
                        style: TextStyle(
                          color: c.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'تحميل مقطع آيات MP3',
                  onPressed: _meta == null
                      ? null
                      : () => QuranRangeDownloadSheet.show(
                            context,
                            initialSurah: _currentSurah,
                            initialReciterId: _reciterId,
                            riwayahId: _riwayahId,
                            meta: _meta!,
                            surahs: _surahs,
                          ),
                  icon: Icon(
                    Icons.download_for_offline_outlined,
                    color: c.primary,
                    size: 22,
                  ),
                ),
                IconButton(
                  tooltip: 'تشغيل تلاوة السورة',
                  onPressed: _playCurrentSurah,
                  icon: Icon(Icons.play_circle_fill_rounded, color: c.primary, size: 24),
                ),
                PopupMenuButton<String>(
                  tooltip: 'إعدادات القراءة',
                  icon: Icon(Icons.tune_rounded, color: c.text, size: 21),
                  onSelected: (val) async {
                    final prefs = await SharedPreferences.getInstance();
                    if (val == 'customize') {
                      if (!context.mounted) return;
                      MushafCustomizerSheet.show(
                        context,
                        initial: _design,
                        onChanged: (next) => setState(() => _design = next),
                      );
                    } else if (val == 'theme') {
                      ref.read(themeControllerProvider.notifier).cycle();
                    } else if (val.startsWith('reciter:')) {
                      final rid = val.substring('reciter:'.length);
                      setState(() => _reciterId = rid);
                      await prefs.setString('quran_reciter', rid);
                      _playCurrentSurah();
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'customize',
                      child: Row(
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('تخصيص تصميم وزخرفة المصحف'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'theme',
                      child: Text('تبديل مظهر التطبيق (نهاري / ورقي / ليلي)'),
                    ),
                    const PopupMenuDivider(),
                    ...QuranData.reciters.map(
                      (r) => PopupMenuItem(
                        value: 'reciter:${r.id}',
                        child: Text(
                          r.id == _reciterId ? '✓ ${r.name}' : r.name,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
      body: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 6))
          : _error != null
              ? BasaerStateView(
                  icon: Icons.menu_book_rounded,
                  title: 'تعذّر تحميل المصحف',
                  subtitle: _error,
                  actionLabel: 'إعادة المحاولة',
                  onAction: _loadAll,
                )
              : _isMushafMode
                  ? SafeArea(
                      top: _focusMode,
                      bottom: false,
                      child: Column(
                        children: [
                          if (!_focusMode)
                            Container(
                              margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.card,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: c.border),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: _currentPage > 1
                                        ? () => _goToPage(_currentPage - 1)
                                        : null,
                                    icon: const Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Icon(Icons.chevron_right_rounded, size: 20),
                                    ),
                                    label: const Text(
                                      'السابقة',
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.primarySoft,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'صفحة ${ArabicUtils.toArabicDigits(_currentPage)} / ٦٠٤',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: c.primary,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    onPressed: _currentPage < 604
                                        ? () => _goToPage(_currentPage + 1)
                                        : null,
                                    icon: const Text(
                                      'التالية',
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                    label: const Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Icon(Icons.chevron_left_rounded, size: 20),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          Expanded(
                            child: PageView.builder(
                              controller: _pageController,
                              itemCount: 604,
                              onPageChanged: (idx) async {
                                final pg = idx + 1;
                                final first = _meta?.pages[pg]?.firstOrNull;
                                setState(() {
                                  _currentPage = pg;
                                  if (first != null) _currentSurah = first.surah;
                                });
                                final prefs = await SharedPreferences.getInstance();
                                await prefs.setInt('quran_last_page', pg);
                                await prefs.setInt('quran_last_surah', _currentSurah);
                              },
                              itemBuilder: (_, idx) => _buildMushafPage(idx + 1),
                            ),
                          ),
                        ],
                      ),
                    )
                  : _buildVersesListMode(riwayah),
    );
  }
}
