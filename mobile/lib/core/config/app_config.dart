/// الإعدادات العامة لتطبيق بصائر
class AppConfig {
  AppConfig._();

  /// يمكن تمرير رابط السيرفر وقت البناء عبر:
  /// flutter run --dart-define=API_URL=https://basaer.example.com
  static const String apiOrigin = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  static String get apiBaseUrl => '${apiOrigin.replaceAll(RegExp(r'/+$'), '')}/api';

  static String shareUrl(String type, int id) =>
      '${apiOrigin.replaceAll(RegExp(r'/+$'), '')}/share/$type/$id';

  static const String quranCdn =
      'https://cdn.jsdelivr.net/gh/fawazahmed0/quran-api@1';

  static const String tafsirApiBase = 'https://api.alquran.cloud/v1';

  /// قائمة الاستبعاد المعتمدة في منصة بصائر
  static const List<String> excludedReciterKeywords = [
    'الدوسري',
    'المعيقلي',
    'dosari',
    'muaiqly',
    'maher',
  ];
}
