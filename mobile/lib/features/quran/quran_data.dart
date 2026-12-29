class RiwayahOption {
  final String id;
  final String name;
  final String shortName;
  final String fontFamily;
  const RiwayahOption(this.id, this.name, this.shortName, this.fontFamily);
}

class ReciterOption {
  final String id;
  final String name;
  final String mp3Base;
  const ReciterOption(this.id, this.name, this.mp3Base);

  String surahUrl(int surah) =>
      '$mp3Base${surah.toString().padLeft(3, '0')}.mp3';
}

class TafsirOption {
  final String id;
  final String name;
  final String shortName;
  const TafsirOption(this.id, this.name, this.shortName);
}

class QuranData {
  QuranData._();

  static const List<RiwayahOption> riwayat = [
    RiwayahOption('ara-quranuthmanihaf', 'حفص عن عاصم', 'حفص', 'UthmanicHafs'),
    RiwayahOption('ara-quranwarsh', 'ورش عن نافع', 'ورش', 'KfgqpcWarsh'),
    RiwayahOption('ara-quranqaloon', 'قالون عن نافع', 'قالون', 'KfgqpcQaloon'),
    RiwayahOption('ara-quranshouba', 'شعبة عن عاصم', 'شعبة', 'KfgqpcShouba'),
    RiwayahOption('ara-qurandoori', 'الدوري عن أبي عمرو', 'الدوري', 'KfgqpcDoori'),
    RiwayahOption('ara-quransoosi', 'السوسي عن أبي عمرو', 'السوسي', 'KfgqpcSoosi'),
    RiwayahOption('ara-quranbazzi', 'البزي عن ابن كثير', 'البزي', 'KfgqpcBazzi'),
    RiwayahOption('ara-quranqumbul', 'قنبل عن ابن كثير', 'قنبل', 'KfgqpcQumbul'),
  ];

  static String fontForRiwayah(String riwayahId) {
    return riwayat
        .firstWhere((r) => r.id == riwayahId, orElse: () => riwayat.first)
        .fontFamily;
  }

  static const List<ReciterOption> reciters = [
    ReciterOption('ar.husary', 'محمود خليل الحصري (المرتّل)', 'https://server13.mp3quran.net/husr/'),
    ReciterOption('ar.minshawi', 'محمد صديق المنشاوي (المرتّل)', 'https://server10.mp3quran.net/minsh/'),
    ReciterOption('ar.abdulbasitmurattal', 'عبد الباسط عبد الصمد (المرتّل)', 'https://server7.mp3quran.net/basit/'),
    ReciterOption('ar.alafasy', 'مشاري راشد العفاسي', 'https://server8.mp3quran.net/afs/'),
    ReciterOption('ar.abdurrahmaansudais', 'عبد الرحمن السديس', 'https://server11.mp3quran.net/sds/'),
    ReciterOption('ar.shaatree', 'أبو بكر الشاطري', 'https://server11.mp3quran.net/shatri/'),
    ReciterOption('ar.ahmedajamy', 'أحمد بن علي العجمي', 'https://server10.mp3quran.net/ajm/'),
    ReciterOption('ar.hudhaify', 'علي بن عبد الرحمن الحذيفي', 'https://server9.mp3quran.net/hthfi/'),
  ];

  static const List<TafsirOption> tafsirs = [
    TafsirOption('ar.muyassar', 'التفسير الميسّر', 'الميسّر'),
    TafsirOption('ar.jalalayn', 'تفسير الجلالين', 'الجلالين'),
    TafsirOption('ar.waseet', 'التفسير الوسيط', 'الوسيط'),
    TafsirOption('ar.qurtubi', 'تفسير القرطبي', 'القرطبي'),
    TafsirOption('ar.baghawi', 'تفسير البغوي', 'البغوي'),
  ];

  static const List<String> surahNames = [
    '',
    'الفاتحة', 'البقرة', 'آل عمران', 'النساء', 'المائدة', 'الأنعام', 'الأعراف',
    'الأنفال', 'التوبة', 'يونس', 'هود', 'يوسف', 'الرعد', 'إبراهيم', 'الحجر',
    'النحل', 'الإسراء', 'الكهف', 'مريم', 'طه', 'الأنبياء', 'الحج', 'المؤمنون',
    'النور', 'الفرقان', 'الشعراء', 'النمل', 'القصص', 'العنكبوت', 'الروم',
    'لقمان', 'السجدة', 'الأحزاب', 'سبأ', 'فاطر', 'يس', 'الصافات', 'ص',
    'الزمر', 'غافر', 'فصلت', 'الشورى', 'الزخرف', 'الدخان', 'الجاثية',
    'الأحقاف', 'محمد', 'الفتح', 'الحجرات', 'ق', 'الذاريات', 'الطور', 'النجم',
    'القمر', 'الرحمن', 'الواقعة', 'الحديد', 'المجادلة', 'الحشر', 'الممتحنة',
    'الصف', 'الجمعة', 'المنافقون', 'التغابن', 'الطلاق', 'التحريم', 'الملك',
    'القلم', 'الحاقة', 'المعارج', 'نوح', 'الجن', 'المزمل', 'المدثر', 'القيامة',
    'الإنسان', 'المرسلات', 'النبأ', 'النازعات', 'عبس', 'التكوير', 'الانفطار',
    'المطففين', 'الانشقاق', 'البروج', 'الطارق', 'الأعلى', 'الغاشية', 'الفجر',
    'البلد', 'الشمس', 'الليل', 'الضحى', 'الشرح', 'التين', 'العلق', 'القدر',
    'البينة', 'الزلزلة', 'العاديات', 'القارعة', 'التكاثر', 'العصر', 'الهمزة',
    'الفيل', 'قريش', 'الماعون', 'الكوثر', 'الكافرون', 'النصر', 'المسد',
    'الإخلاص', 'الفلق', 'الناس',
  ];
}
