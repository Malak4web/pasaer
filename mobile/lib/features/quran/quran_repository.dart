import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/database/app_database.dart';

class QuranAyah {
  final int surah;
  final int verse;
  final String text;

  const QuranAyah({
    required this.surah,
    required this.verse,
    required this.text,
  });
}

class MushafPageEntry {
  final int surah;
  final int verse;
  final int juz;
  final int page;

  const MushafPageEntry({
    required this.surah,
    required this.verse,
    required this.juz,
    required this.page,
  });
}

class MushafMeta {
  /// خريطة الصفحات 1..604 -> قائمة الآيات في كل صفحة
  final Map<int, List<MushafPageEntry>> pages;

  /// رقم الصفحة الابتدائية لكل سورة 1..114
  final Map<int, int> surahStartPage;

  /// الرقم العام (1..6236) لأول آية في كل سورة 1..114
  final Map<int, int> surahGlobalStart;

  const MushafMeta({
    required this.pages,
    required this.surahStartPage,
    required this.surahGlobalStart,
  });
}

class QuranRepository {
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
    ),
  );

  final Map<String, Map<int, List<QuranAyah>>> _memoryCache = {};
  final Map<String, Map<String, String>> _ayahMapCache = {};
  MushafMeta? _metaCache;

  /// تحميل خريطة صفحات مصحف المدينة (٦٠٤ صفحة) مرة واحدة وتخزينها محليًا
  Future<MushafMeta> loadMushafMeta() async {
    if (_metaCache != null) return _metaCache!;

    const cacheKey = 'mushaf_info_v1';
    String? raw = await AppDatabase.instance.getCachedRiwayah(cacheKey);
    if (raw == null || raw.isEmpty) {
      final res = await _dio.get<String>(
        '${AppConfig.quranCdn}/info.json',
        options: Options(responseType: ResponseType.plain),
      );
      raw = res.data ?? '';
      if (raw.isNotEmpty) {
        await AppDatabase.instance.saveRiwayahCache(cacheKey, raw);
      }
    }

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final chapters = decoded['chapters'] as List? ?? const [];
    final pages = <int, List<MushafPageEntry>>{};
    final surahStart = <int, int>{};
    final globalStart = <int, int>{};
    int globalIdx = 0;

    for (final ch in chapters) {
      if (ch is! Map<String, dynamic>) continue;
      final chNum = (ch['chapter'] as num?)?.toInt() ?? 0;
      final verses = ch['verses'] as List? ?? const [];
      if (chNum <= 0 || verses.isEmpty) continue;

      final firstPage = ((verses.first as Map)['page'] as num?)?.toInt() ?? 1;
      surahStart[chNum] = firstPage;
      globalStart[chNum] = globalIdx + 1;

      for (final v in verses) {
        if (v is! Map) continue;
        final vNum = (v['verse'] as num?)?.toInt() ?? 0;
        final pNum = (v['page'] as num?)?.toInt() ?? 1;
        final jNum = (v['juz'] as num?)?.toInt() ?? 1;
        if (vNum <= 0) continue;
        globalIdx += 1;
        pages.putIfAbsent(pNum, () => []).add(
              MushafPageEntry(surah: chNum, verse: vNum, juz: jNum, page: pNum),
            );
      }
    }

    _metaCache = MushafMeta(
      pages: pages,
      surahStartPage: surahStart,
      surahGlobalStart: globalStart,
    );
    return _metaCache!;
  }

  Future<Map<int, List<QuranAyah>>> loadRiwayah(String riwayahId) async {
    if (_memoryCache.containsKey(riwayahId)) {
      return _memoryCache[riwayahId]!;
    }

    // لرواية حفص عن عاصم: استخدام البيانات الرسمية لمجمع الملك فهد (hafsData_v18.json)
    // المطابقة حرفيًا لخط UthmanicHafs1Ver18.ttf بدون أي دوائر منقّطة أو تداخل تشكيل
    if (riwayahId == 'ara-quranuthmanihaf') {
      const hafsCacheKey = 'kfgqpc_hafs_v18';
      String? raw = await AppDatabase.instance.getCachedRiwayah(hafsCacheKey);
      if (raw == null || raw.isEmpty) {
        final res = await _dio.get<String>(
          'https://cdn.jsdelivr.net/gh/thetruetruth/quran-data-kfgqpc@main/hafs/data/hafsData_v18.json',
          options: Options(responseType: ResponseType.plain),
        );
        raw = res.data ?? '';
        if (raw.isNotEmpty) {
          await AppDatabase.instance.saveRiwayahCache(hafsCacheKey, raw);
        }
      }

      final list = jsonDecode(raw) as List? ?? const [];
      final bySurah = <int, List<QuranAyah>>{};
      final byKey = <String, String>{};
      final trailingAyahNum = RegExp(r'[\u00A0\s]*[٠-٩0-9]+$');

      for (final entry in list) {
        if (entry is! Map<String, dynamic>) continue;
        final s = int.tryParse((entry['sora'] ?? entry['sura_no'] ?? '').toString()) ?? 0;
        final v = int.tryParse((entry['aya_no'] ?? '').toString()) ?? 0;
        final rawText = (entry['aya_text'] ?? '').toString();
        final t = rawText.replaceAll(trailingAyahNum, '').trim();
        if (s > 0 && v > 0 && t.isNotEmpty) {
          bySurah.putIfAbsent(s, () => []).add(QuranAyah(surah: s, verse: v, text: t));
          byKey['$s:$v'] = t;
        }
      }
      _memoryCache[riwayahId] = bySurah;
      _ayahMapCache[riwayahId] = byKey;
      return bySurah;
    }

    String? raw = await AppDatabase.instance.getCachedRiwayah(riwayahId);

    if (raw == null || raw.isEmpty) {
      final url = '${AppConfig.quranCdn}/editions/$riwayahId.min.json';
      final res = await _dio.get<String>(
        url,
        options: Options(responseType: ResponseType.plain),
      );
      raw = res.data ?? '';
      if (raw.isNotEmpty) {
        await AppDatabase.instance.saveRiwayahCache(riwayahId, raw);
      }
    }

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = decoded['quran'] as List? ?? const [];
    final bySurah = <int, List<QuranAyah>>{};
    final byKey = <String, String>{};
    for (final entry in list) {
      if (entry is! Map<String, dynamic>) continue;
      final s = (entry['chapter'] as num?)?.toInt() ?? 0;
      final v = (entry['verse'] as num?)?.toInt() ?? 0;
      final t = (entry['text'] ?? '').toString().trim();
      if (s > 0 && v > 0) {
        bySurah.putIfAbsent(s, () => []).add(QuranAyah(surah: s, verse: v, text: t));
        byKey['$s:$v'] = t;
      }
    }

    _memoryCache[riwayahId] = bySurah;
    _ayahMapCache[riwayahId] = byKey;
    return bySurah;
  }

  String ayahText(String riwayahId, int surah, int verse) {
    return _ayahMapCache[riwayahId]?['$surah:$verse'] ?? '';
  }

  Future<String> fetchTafsir({
    required int surah,
    required int ayah,
    required String tafsirId,
  }) async {
    final url = '${AppConfig.tafsirApiBase}/ayah/$surah:$ayah/$tafsirId';
    final res = await _dio.get(url);
    final data = res.data;
    if (data is Map && data['data'] is Map && data['data']['text'] is String) {
      return data['data']['text'] as String;
    }
    return 'تعذّر جلب التفسير حاليًا.';
  }
}

final quranRepositoryProvider = Provider<QuranRepository>((ref) => QuranRepository());
