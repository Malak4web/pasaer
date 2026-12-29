/// أدوات معالجة النصوص العربية والأرقام والمدد الزمنية
class ArabicUtils {
  ArabicUtils._();

  static final _diacritics = RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]');

  /// تطبيع النص العربي للبحث الفوري (تجاهل التشكيل والهمزات والتاء المربوطة)
  static String normalize(String input) {
    return input
        .replaceAll(_diacritics, '')
        .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .trim()
        .toLowerCase();
  }

  static String toArabicDigits(Object value) {
    const map = {
      '0': '٠',
      '1': '١',
      '2': '٢',
      '3': '٣',
      '4': '٤',
      '5': '٥',
      '6': '٦',
      '7': '٧',
      '8': '٨',
      '9': '٩',
    };
    final s = value.toString();
    final buf = StringBuffer();
    for (final ch in s.split('')) {
      buf.write(map[ch] ?? ch);
    }
    return buf.toString();
  }

  static String formatDuration(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 359999);
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    if (h > 0) return '$h:$mm:$ss';
    return '$mm:$ss';
  }

  static String formatSeconds(int? seconds) {
    if (seconds == null || seconds <= 0) return '';
    return formatDuration(Duration(seconds: seconds));
  }

  static String formatDateShort(String? iso) {
    if (iso == null || iso.isEmpty) return '';
    final dt = DateTime.tryParse(iso);
    if (dt == null) return '';
    const months = [
      '',
      'يناير',
      'فبراير',
      'مارس',
      'أبريل',
      'مايو',
      'يونيو',
      'يوليو',
      'أغسطس',
      'سبتمبر',
      'أكتوبر',
      'نوفمبر',
      'ديسمبر',
    ];
    return '${toArabicDigits(dt.day)} ${months[dt.month]} ${toArabicDigits(dt.year)}';
  }

  /// صياغة عدد الآيات نحويًا بالعربية (٣-١٠ آيات، ١١+ آية)
  static String formatAyahCount(int count) {
    final digits = toArabicDigits(count);
    if (count >= 3 && count <= 10) return '$digits آيات';
    return '$digits آية';
  }
}
