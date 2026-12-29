import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/utils/arabic_utils.dart';
import 'quran_data.dart';
import 'quran_repository.dart';
import 'quran_search_engine.dart';

/// نافذة البحث القرآني الفائق (Super Quran Search)
class QuranSearchSheet extends StatefulWidget {
  final QuranSearchEngine engine;
  final int currentSurah;
  final void Function(int page, {int? surah, int? verse}) onNavigateToPage;
  final void Function(QuranAyah ayah) onOpenAyahTafsir;

  const QuranSearchSheet({
    super.key,
    required this.engine,
    required this.currentSurah,
    required this.onNavigateToPage,
    required this.onOpenAyahTafsir,
  });

  static Future<void> show(
    BuildContext context, {
    required QuranSearchEngine engine,
    required int currentSurah,
    required void Function(int page, {int? surah, int? verse}) onNavigateToPage,
    required void Function(QuranAyah ayah) onOpenAyahTafsir,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuranSearchSheet(
        engine: engine,
        currentSurah: currentSurah,
        onNavigateToPage: onNavigateToPage,
        onOpenAyahTafsir: onOpenAyahTafsir,
      ),
    );
  }

  @override
  State<QuranSearchSheet> createState() => _QuranSearchSheetState();
}

class _QuranSearchSheetState extends State<QuranSearchSheet> {
  static const _recentKey = 'quran_recent_searches';
  static const _famousSuggestions = [
    'آية الكرسي',
    'إن مع العسر يسرا',
    'الله نور السماوات',
    'ربنا آتنا في الدنيا',
    'الرحمن',
    'الصبر والصلاة',
    'جزء 30',
    '2:255',
  ];

  final _ctrl = TextEditingController();
  Timer? _debounce;
  bool _onlyCurrentSurah = false;
  List<String> _recent = const [];
  QuranSearchResponse _response = const QuranSearchResponse(
    quickJumps: [],
    ayahs: [],
    elapsedMs: 0,
    totalMatches: 0,
  );

  @override
  void initState() {
    super.initState();
    _loadRecent();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _recent = prefs.getStringList(_recentKey) ?? const []);
    }
  }

  Future<void> _saveRecent(String q) async {
    final trimmed = q.trim();
    if (trimmed.length < 2) return;
    final next = [trimmed, ..._recent.where((e) => e != trimmed)].take(8).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentKey, next);
    if (mounted) setState(() => _recent = next);
  }

  void _runSearch(String query) {
    final res = widget.engine.search(
      query,
      filterSurah: _onlyCurrentSurah ? widget.currentSurah : null,
    );
    setState(() => _response = res);
  }

  void _onChanged(String val) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 90), () => _runSearch(val));
  }

  void _applySuggestion(String text) {
    _ctrl.text = text;
    _ctrl.selection = TextSelection.fromPosition(TextPosition(offset: text.length));
    _runSearch(text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasQuery = _ctrl.text.trim().isNotEmpty;

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.6,
      maxChildSize: 0.96,
      builder: (_, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: c.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: c.borderStrong,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                controller: _ctrl,
                autofocus: true,
                onChanged: _onChanged,
                onSubmitted: (v) {
                  _saveRecent(v);
                  _runSearch(v);
                },
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'ابحث بأي كلمة، أو سورة:آية (2:255)، أو صفحة، أو جزء...',
                  prefixIcon: Icon(Icons.search_rounded, color: c.primary),
                  suffixIcon: hasQuery
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () {
                            _ctrl.clear();
                            _runSearch('');
                          },
                        )
                      : null,
                ),
              ),
            ),

            // فلاتر نطاق البحث + عداد النتائج والسرعة
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('كل المصحف'),
                    selected: !_onlyCurrentSurah,
                    onSelected: (_) {
                      setState(() => _onlyCurrentSurah = false);
                      if (hasQuery) _runSearch(_ctrl.text);
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text('سورة ${QuranData.surahNames[widget.currentSurah]}'),
                    selected: _onlyCurrentSurah,
                    onSelected: (_) {
                      setState(() => _onlyCurrentSurah = true);
                      if (hasQuery) _runSearch(_ctrl.text);
                    },
                  ),
                  const Spacer(),
                  if (hasQuery)
                    Text(
                      '${ArabicUtils.toArabicDigits(_response.totalMatches)} نتيجة · ${ArabicUtils.toArabicDigits(_response.elapsedMs)}ms',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.primary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            Expanded(
              child: !hasQuery
                  ? ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
                      children: [
                        if (_recent.isNotEmpty) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'عمليات البحث الأخيرة',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: c.text2,
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  final prefs = await SharedPreferences.getInstance();
                                  await prefs.remove(_recentKey);
                                  if (mounted) setState(() => _recent = const []);
                                },
                                child: const Text('مسح'),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _recent
                                .map(
                                  (r) => ActionChip(
                                    avatar: const Icon(Icons.history_rounded, size: 16),
                                    label: Text(r),
                                    onPressed: () => _applySuggestion(r),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 20),
                        ],
                        Text(
                          'اقتراحات وبحث سريع',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: c.text2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _famousSuggestions
                              .map(
                                (s) => ActionChip(
                                  avatar: Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 16,
                                    color: c.primary,
                                  ),
                                  label: Text(s),
                                  onPressed: () => _applySuggestion(s),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 22),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'مميزات محرك البحث القرآني الفائق:',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: c.primary,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '• يتعرّف على الرسم العثماني والإملائي معًا (الرحمن/الرحمان، الصلاة/الصلوة، العالمين).\n'
                                '• يبحث بكلمات متعددة حتى لو لم تكن متجاورة في الآية.\n'
                                '• يدعم القفز السريع بكتابة 2:255 أو صفحة 45 أو جزء 30 أو اسم السورة.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: c.text2,
                                  height: 1.65,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : (_response.quickJumps.isEmpty && _response.ayahs.isEmpty)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.search_off_rounded, size: 46, color: c.text3),
                                const SizedBox(height: 10),
                                Text(
                                  'لا توجد آيات مطابقة لـ «${_ctrl.text.trim()}»',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'جرّب كلمة أقصر أو بدّل النطاق إلى «كل المصحف».',
                                  style: TextStyle(fontSize: 13, color: c.text3),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView(
                          controller: scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                          children: [
                            // بطاقات القفز السريع (سورة / صفحة / جزء / آية مشهورة)
                            if (_response.quickJumps.isNotEmpty) ...[
                              ..._response.quickJumps.map(
                                (jump) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Material(
                                    color: c.primarySoft,
                                    borderRadius: BorderRadius.circular(16),
                                    child: ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: c.primary,
                                        child: Icon(
                                          Icons.bolt_rounded,
                                          color: c.onPrimary,
                                          size: 20,
                                        ),
                                      ),
                                      title: Text(
                                        jump.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: c.text,
                                          fontSize: 14.5,
                                        ),
                                      ),
                                      subtitle: Text(
                                        jump.subtitle,
                                        style: TextStyle(fontSize: 12, color: c.text2),
                                      ),
                                      trailing: Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        size: 16,
                                        color: c.primary,
                                      ),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        _saveRecent(_ctrl.text);
                                        Navigator.pop(context);
                                        widget.onNavigateToPage(
                                          jump.page,
                                          surah: jump.surah,
                                          verse: jump.verse,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                            ],

                            // نتائج الآيات مع تمييز الكلمات المطابقة
                            ..._response.ayahs.map((hit) {
                              final segments = QuranSearchEngine.highlightSegments(
                                hit.text,
                                _ctrl.text,
                              );
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Material(
                                  color: c.card,
                                  borderRadius: BorderRadius.circular(16),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _saveRecent(_ctrl.text);
                                      Navigator.pop(context);
                                      widget.onNavigateToPage(
                                        hit.page,
                                        surah: hit.surah,
                                        verse: hit.verse,
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(color: c.border),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: c.sand,
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                                child: Text(
                                                  'سورة ${QuranData.surahNames[hit.surah]} · آية ${ArabicUtils.toArabicDigits(hit.verse)}',
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.sandText,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                'ص ${ArabicUtils.toArabicDigits(hit.page)}',
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: c.text3,
                                                ),
                                              ),
                                              const Spacer(),
                                              InkWell(
                                                borderRadius: BorderRadius.circular(8),
                                                onTap: () {
                                                  _saveRecent(_ctrl.text);
                                                  Navigator.pop(context);
                                                  widget.onOpenAyahTafsir(
                                                    QuranAyah(
                                                      surah: hit.surah,
                                                      verse: hit.verse,
                                                      text: hit.text,
                                                    ),
                                                  );
                                                },
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  child: Text(
                                                    'التفسير',
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w700,
                                                      color: c.primary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          Text.rich(
                                            TextSpan(
                                              children: segments.map((seg) {
                                                return TextSpan(
                                                  text: seg.text,
                                                  style: AppTheme.quranStyle(
                                                    context,
                                                    fontSize: 20,
                                                    height: 1.9,
                                                    color: seg.highlight
                                                        ? c.primary
                                                        : c.text,
                                                  ).copyWith(
                                                    backgroundColor: seg.highlight
                                                        ? c.primarySoft
                                                        : null,
                                                    fontWeight: seg.highlight
                                                        ? FontWeight.w700
                                                        : null,
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                            textAlign: TextAlign.right,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
