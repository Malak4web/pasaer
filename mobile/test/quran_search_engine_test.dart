import 'package:basaer_app/features/quran/quran_repository.dart';
import 'package:basaer_app/features/quran/quran_search_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late QuranSearchEngine engine;

  setUp(() {
    engine = QuranSearchEngine();
    final surahs = {
      1: const [
        QuranAyah(surah: 1, verse: 1, text: 'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ'),
        QuranAyah(surah: 1, verse: 2, text: 'الْحَمْدُ لِلَّهِ رَبِّ الْعَالَمِينَ'),
      ],
      2: const [
        QuranAyah(
          surah: 2,
          verse: 3,
          text: 'الَّذِينَ يُؤْمِنُونَ بِالْغَيْبِ وَيُقِيمُونَ الصَّلَوٰةَ وَمِمَّا رَزَقْنَاهُمْ يُنفِقُونَ',
        ),
        QuranAyah(
          surah: 2,
          verse: 255,
          text: 'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ',
        ),
      ],
    };

    const meta = MushafMeta(
      pages: {
        1: [
          MushafPageEntry(surah: 1, verse: 1, juz: 1, page: 1),
          MushafPageEntry(surah: 1, verse: 2, juz: 1, page: 1),
        ],
        2: [
          MushafPageEntry(surah: 2, verse: 3, juz: 1, page: 2),
        ],
        42: [
          MushafPageEntry(surah: 2, verse: 255, juz: 3, page: 42),
        ],
      },
      surahStartPage: {1: 1, 2: 2},
      surahGlobalStart: {1: 1, 2: 8},
    );

    engine.buildIndex(riwayahId: 'test', surahs: surahs, meta: meta);
  });

  test('matches Uthmani dagger-alif spellings like الرحمن & الرحمان & الصلاة', () {
    expect(engine.search('الرحمن').ayahs.length, 1);
    expect(engine.search('الرحمان').ayahs.length, 1);
    expect(engine.search('الصلاة').ayahs.first.verse, 3);
    expect(engine.search('الصلوة').ayahs.first.verse, 3);
  });

  test('supports non-contiguous multi-word search in same ayah', () {
    final res = engine.search('يؤمنون ينفقون');
    expect(res.ayahs.length, 1);
    expect(res.ayahs.first.surah, 2);
    expect(res.ayahs.first.verse, 3);
  });

  test('supports smart quick jumps (2:255, صفحة 42, جزء 30, آية الكرسي)', () {
    final colon = engine.search('2:255');
    expect(colon.quickJumps.first.page, 42);

    final pageJump = engine.search('صفحة 42');
    expect(pageJump.quickJumps.first.page, 42);

    final juzJump = engine.search('جزء 30');
    expect(juzJump.quickJumps.first.page, 582);

    final kursi = engine.search('آية الكرسي');
    expect(kursi.quickJumps.first.surah, 2);
    expect(kursi.quickJumps.first.verse, 255);
  });
}
