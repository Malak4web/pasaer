import '../../core/utils/arabic_utils.dart';
import 'quran_data.dart';
import 'quran_repository.dart';

class QuranSearchResult {
  final int surah;
  final int verse;
  final int page;
  final String text;
  final int score;

  const QuranSearchResult({
    required this.surah,
    required this.verse,
    required this.page,
    required this.text,
    required this.score,
  });
}

class QuranQuickJump {
  final String title;
  final String subtitle;
  final int? surah;
  final int? verse;
  final int page;

  const QuranQuickJump({
    required this.title,
    required this.subtitle,
    this.surah,
    this.verse,
    required this.page,
  });
}

class QuranSearchResponse {
  final List<QuranQuickJump> quickJumps;
  final List<QuranSearchResult> ayahs;
  final int elapsedMs;
  final int totalMatches;

  const QuranSearchResponse({
    required this.quickJumps,
    required this.ayahs,
    required this.elapsedMs,
    required this.totalMatches,
  });
}

class _IndexedAyah {
  final int surah;
  final int verse;
  final int page;
  final String originalText;
  final String normStripped; // بدون ألف خنجرية وتشكيل
  final String normExpanded; // بتحويل الألف الخنجرية إلى ألف (للعالمين/الرحمان/السماوات)
  final List<String> words;

  const _IndexedAyah({
    required this.surah,
    required this.verse,
    required this.page,
    required this.originalText,
    required this.normStripped,
    required this.normExpanded,
    required this.words,
  });
}

/// محرك بحث قرآني فائق السرعة (Super Quran Search Engine)
/// يدعم الرسم العثماني والإملائي، البحث متعدد الكلمات، الترتيب حسب الصلة،
/// والقفز الذكي (سورة:آية، رقم صفحة، رقم جزء، أو اسم سورة).
class QuranSearchEngine {
  static final _diacriticsNoDagger = RegExp(r'[\u0610-\u061A\u064B-\u065F\u06D6-\u06ED\u0640\u06DF-\u06E8\u06EA-\u06ED]');
  static final _allDiacritics = RegExp(r'[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u06DF-\u06E8\u06EA-\u06ED]');
  static final _whitespace = RegExp(r'\s+');

  // صفحات بداية الأجزاء الثلاثين في مصحف المدينة
  static const List<int> _juzStartPages = [
    1, 22, 42, 62, 82, 102, 121, 142, 162, 182,
    201, 222, 242, 262, 282, 302, 322, 342, 362, 382,
    402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
  ];

  // عبارات مشهورة اختصارات ذكية
  static const Map<String, ({int surah, int verse, String label})> _famousShortcuts = {
    'ايه الكرسي': (surah: 2, verse: 255, label: 'آية الكرسي — سورة البقرة ٢٥٥'),
    'الكرسي': (surah: 2, verse: 255, label: 'آية الكرسي — سورة البقرة ٢٥٥'),
    'ايه الدين': (surah: 2, verse: 282, label: 'آية الدين — سورة البقرة ٢٨٢'),
    'خواتيم البقره': (surah: 2, verse: 285, label: 'خواتيم سورة البقرة ٢٨٥-٢٨٦'),
    'ايه النور': (surah: 24, verse: 35, label: 'آية النور — سورة النور ٣٥'),
    'دعاء يونس': (surah: 21, verse: 87, label: 'دعاء ذي النون — سورة الأنبياء ٨٧'),
    'سيد الاستغفار': (surah: 7, verse: 23, label: 'ربنا ظلمنا أنفسنا — الأعراف ٢٣'),
  };

  final List<_IndexedAyah> _index = [];
  final Map<String, int> _ayahPageMap = {};
  final Map<int, int> _surahStartPage = {};
  String? _indexedRiwayah;

  bool get isReady => _index.isNotEmpty;

  /// تطبيع إملائي قياسي
  static String normalizeQuery(String raw) {
    return _convertArabicDigitsToLatin(raw)
        .replaceAll(_allDiacritics, '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(RegExp(r'[^\u0621-\u064A0-9:\s]'), ' ')
        .replaceAll(_whitespace, ' ')
        .trim();
  }

  /// تطبيع نص عثماني مع توسيع الألف الخنجرية (العٰلمين -> العالمين، الصلوٰة -> الصلاة)
  static String _normalizeUthmaniExpanded(String raw) {
    return raw
        .replaceAll('وٰ', 'ا') // الصلوٰة -> الصلاة، الزكوٰة -> الزكاة، الحيوٰة -> الحياة
        .replaceAll('\u0670', 'ا') // الرحمٰن -> الرحمان، العٰلمين -> العالمين
        .replaceAll(_diacriticsNoDagger, '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي')
        .replaceAll(_whitespace, ' ')
        .trim();
  }

  static String _convertArabicDigitsToLatin(String s) {
    const ar = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    var out = s;
    for (int i = 0; i < 10; i++) {
      out = out.replaceAll(ar[i], '$i');
    }
    return out;
  }

  void buildIndex({
    required String riwayahId,
    required Map<int, List<QuranAyah>> surahs,
    required MushafMeta meta,
  }) {
    if (_indexedRiwayah == riwayahId && _index.isNotEmpty) return;

    _index.clear();
    _ayahPageMap.clear();
    _surahStartPage
      ..clear()
      ..addAll(meta.surahStartPage);

    meta.pages.forEach((pg, entries) {
      for (final e in entries) {
        _ayahPageMap['${e.surah}:${e.verse}'] = pg;
      }
    });

    for (int s = 1; s <= 114; s++) {
      final list = surahs[s];
      if (list == null) continue;
      for (final ayah in list) {
        final stripped = normalizeQuery(ayah.text);
        final expanded = _normalizeUthmaniExpanded(ayah.text);
        final wordSet = <String>{
          ...stripped.split(' '),
          ...expanded.split(' '),
        }..removeWhere((w) => w.isEmpty);

        _index.add(
          _IndexedAyah(
            surah: ayah.surah,
            verse: ayah.verse,
            page: _ayahPageMap['${ayah.surah}:${ayah.verse}'] ??
                _surahStartPage[ayah.surah] ??
                1,
            originalText: ayah.text,
            normStripped: stripped,
            normExpanded: expanded,
            words: wordSet.toList(),
          ),
        );
      }
    }
    _indexedRiwayah = riwayahId;
  }

  QuranSearchResponse search(
    String rawQuery, {
    int? filterSurah,
    int limit = 120,
  }) {
    final sw = Stopwatch()..start();
    final q = normalizeQuery(rawQuery);
    if (q.isEmpty) {
      return const QuranSearchResponse(
        quickJumps: [],
        ayahs: [],
        elapsedMs: 0,
        totalMatches: 0,
      );
    }

    final quickJumps = <QuranQuickJump>[];

    // 1) اختصار رقم سورة:آية مثل 2:255 أو ١٨:١٠
    final colonMatch = RegExp(r'^(\d{1,3})\s*:\s*(\d{1,3})$').firstMatch(q);
    if (colonMatch != null) {
      final s = int.tryParse(colonMatch.group(1)!) ?? 0;
      final v = int.tryParse(colonMatch.group(2)!) ?? 0;
      if (s >= 1 && s <= 114 && v >= 1) {
        final pg = _ayahPageMap['$s:$v'] ?? _surahStartPage[s] ?? 1;
        quickJumps.add(
          QuranQuickJump(
            title: 'سورة ${QuranData.surahNames[s]} — آية ${ArabicUtils.toArabicDigits(v)}',
            subtitle: 'انتقال مباشر · صفحة ${ArabicUtils.toArabicDigits(pg)}',
            surah: s,
            verse: v,
            page: pg,
          ),
        );
      }
    }

    // 2) اختصار رقم صفحة مثل "صفحه 45" أو "ص 45" أو رقم مباشر 1..604
    final pageMatch = RegExp(r'^(?:صفحه|ص)?\s*(\d{1,3})$').firstMatch(q);
    if (pageMatch != null) {
      final numVal = int.tryParse(pageMatch.group(1)!) ?? 0;
      if (numVal >= 1 && numVal <= 604) {
        quickJumps.add(
          QuranQuickJump(
            title: 'صفحة ${ArabicUtils.toArabicDigits(numVal)} من المصحف',
            subtitle: 'انتقال فوري إلى الصفحة',
            page: numVal,
          ),
        );
      }
      if (numVal >= 1 && numVal <= 114 && !q.startsWith('ص')) {
        final pg = _surahStartPage[numVal] ?? 1;
        quickJumps.add(
          QuranQuickJump(
            title: 'سورة ${QuranData.surahNames[numVal]}',
            subtitle: 'السورة رقم ${ArabicUtils.toArabicDigits(numVal)} · صفحة ${ArabicUtils.toArabicDigits(pg)}',
            surah: numVal,
            page: pg,
          ),
        );
      }
    }

    // 3) اختصار رقم جزء مثل "جزء 30" أو "الجزء 15"
    final juzMatch = RegExp(r'^(?:ال)?جزء\s*(\d{1,2})$').firstMatch(q);
    if (juzMatch != null) {
      final j = int.tryParse(juzMatch.group(1)!) ?? 0;
      if (j >= 1 && j <= 30) {
        final pg = _juzStartPages[j - 1];
        quickJumps.add(
          QuranQuickJump(
            title: 'الجزء ${ArabicUtils.toArabicDigits(j)}',
            subtitle: 'يبدأ من صفحة ${ArabicUtils.toArabicDigits(pg)}',
            page: pg,
          ),
        );
      }
    }

    // 4) اختصار آيات مشهورة مثل "آية الكرسي" أو "دعاء يونس"
    _famousShortcuts.forEach((key, val) {
      if (q.contains(key) || key.contains(q)) {
        if (q.length >= 4) {
          final pg = _ayahPageMap['${val.surah}:${val.verse}'] ??
              _surahStartPage[val.surah] ??
              1;
          quickJumps.add(
            QuranQuickJump(
              title: val.label,
              subtitle: 'صفحة ${ArabicUtils.toArabicDigits(pg)}',
              surah: val.surah,
              verse: val.verse,
              page: pg,
            ),
          );
        }
      }
    });

    // 5) مطابقة أسماء السور للقفز السريع
    if (q.length >= 2 && colonMatch == null && pageMatch == null) {
      final cleanSurahQuery = q.replaceFirst(RegExp(r'^سوره\s+'), '');
      for (int s = 1; s <= 114; s++) {
        final normName = normalizeQuery(QuranData.surahNames[s]);
        if (normName.contains(cleanSurahQuery)) {
          final pg = _surahStartPage[s] ?? 1;
          quickJumps.add(
            QuranQuickJump(
              title: 'سورة ${QuranData.surahNames[s]}',
              subtitle: 'صفحة ${ArabicUtils.toArabicDigits(pg)}',
              surah: s,
              page: pg,
            ),
          );
          if (quickJumps.length >= 4) break;
        }
      }
    }

    // 6) البحث الذكي المرتّب حسب الصلة عبر كل الـ ٦٢٣٦ آية
    final tokens = q.split(' ').where((t) => t.isNotEmpty).toList();
    final scored = <QuranSearchResult>[];

    if (tokens.isNotEmpty && colonMatch == null && pageMatch == null) {
      for (final item in _index) {
        if (filterSurah != null && item.surah != filterSurah) continue;

        int score = 0;

        // تطابق العبارة الكاملة (أعلى أولوية)
        if (item.normStripped.contains(q) || item.normExpanded.contains(q)) {
          score += 120;
        }

        // تطابق كل الكلمات (حتى لو غير متجاورة في نفس الآية)
        int matchedTokens = 0;
        for (final token in tokens) {
          bool exactWord = false;
          bool prefixWord = false;
          bool substringWord = false;

          for (final w in item.words) {
            if (w == token) {
              exactWord = true;
              break;
            } else if (w.startsWith(token)) {
              prefixWord = true;
            } else if (w.contains(token)) {
              substringWord = true;
            }
          }

          if (exactWord) {
            matchedTokens++;
            score += 35;
          } else if (prefixWord) {
            matchedTokens++;
            score += 22;
          } else if (substringWord) {
            matchedTokens++;
            score += 12;
          }
        }

        // يجب تطابق كل كلمات البحث في الآية
        if (matchedTokens == tokens.length && score > 0) {
          scored.add(
            QuranSearchResult(
              surah: item.surah,
              verse: item.verse,
              page: item.page,
              text: item.originalText,
              score: score,
            ),
          );
        }
      }

      scored.sort((a, b) {
        final cmp = b.score.compareTo(a.score);
        if (cmp != 0) return cmp;
        final sCmp = a.surah.compareTo(b.surah);
        if (sCmp != 0) return sCmp;
        return a.verse.compareTo(b.verse);
      });
    }

    sw.stop();
    return QuranSearchResponse(
      quickJumps: quickJumps,
      ayahs: scored.take(limit).toList(),
      elapsedMs: sw.elapsedMilliseconds,
      totalMatches: scored.length,
    );
  }

  /// تمييز الكلمات المطابقة داخل النص القرآني المشكّل الأصلي
  static List<({String text, bool highlight})> highlightSegments(
    String originalText,
    String rawQuery,
  ) {
    final tokens = normalizeQuery(rawQuery)
        .split(' ')
        .where((t) => t.length >= 2)
        .toList();
    if (tokens.isEmpty) return [(text: originalText, highlight: false)];

    final rawWords = originalText.split(' ');
    final out = <({String text, bool highlight})>[];

    for (int i = 0; i < rawWords.length; i++) {
      final w = rawWords[i];
      final norm1 = normalizeQuery(w);
      final norm2 = _normalizeUthmaniExpanded(w);
      final matched = tokens.any(
        (t) => norm1.contains(t) || norm2.contains(t),
      );
      final suffix = i < rawWords.length - 1 ? ' ' : '';
      out.add((text: '$w$suffix', highlight: matched));
    }
    return out;
  }
}
