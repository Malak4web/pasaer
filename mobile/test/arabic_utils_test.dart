import 'package:basaer_app/core/models/content_models.dart';
import 'package:basaer_app/core/utils/arabic_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ArabicUtils', () {
    test('normalizes diacritics, hamza, alif maqsura, and ta marbuta', () {
      expect(ArabicUtils.normalize('الإِسْلَامُ وَالإِيمَانُ'), 'الاسلام والايمان');
      expect(ArabicUtils.normalize('سورة البقرة'), 'سوره البقره');
      expect(ArabicUtils.normalize('موسى وعيسى'), 'موسي وعيسي');
    });

    test('converts Western digits to Arabic-Indic digits', () {
      expect(ArabicUtils.toArabicDigits(604), '٦٠٤');
      expect(ArabicUtils.toArabicDigits('2026'), '٢٠٢٦');
    });

    test('formats durations cleanly', () {
      expect(ArabicUtils.formatDuration(const Duration(minutes: 4, seconds: 9)), '04:09');
      expect(ArabicUtils.formatDuration(const Duration(hours: 1, minutes: 2, seconds: 5)), '1:02:05');
    });
  });

  group('ContentItem JSON contract', () {
    test('parses Laravel ContentResource payload accurately', () {
      final item = ContentItem.fromJson({
        'id': 42,
        'type': 'lesson',
        'key': 'lesson-42',
        'title': 'شرح العقيدة الطحاوية',
        'readMinutes': 7,
        'topic': {'slug': 'aqidah', 'name': 'العقيدة', 'icon': 'ti-book'},
        'body': ['الفقرة الأولى', 'الفقرة الثانية'],
      });

      expect(item.id, 42);
      expect(item.type, 'lesson');
      expect(item.topic?.name, 'العقيدة');
      expect(item.body.length, 2);
      expect(item.readMinutes, 7);
    });
  });
}
