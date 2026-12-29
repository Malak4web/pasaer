import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../core/audio/audio_provider.dart';
import '../../core/audio/basaer_audio_handler.dart';
import '../../core/utils/arabic_utils.dart';

class ToolsScreen extends ConsumerStatefulWidget {
  const ToolsScreen({super.key});

  @override
  ConsumerState<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends ConsumerState<ToolsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  // Prayer Times & Qibla (default Cairo, Egypt UTC+2; updates via GPS if granted)
  Coordinates _coords = Coordinates(30.0444, 31.2357);
  Duration _utcOffset = const Duration(hours: 2);
  String _cityLabel = 'القاهرة، مصر';
  bool _locating = false;

  // Azkar
  bool _isEvening = false;
  final Map<String, int> _azkarDone = {};

  // Tasbih
  int _tasbihPhraseIndex = 0;
  int _tasbihCount = 0;
  int _tasbihTotal = 0;

  // Zakat
  final _cashCtrl = TextEditingController();
  final _goldGramsCtrl = TextEditingController();
  final _goldPriceCtrl = TextEditingController(text: '4200');
  double? _zakatDue;

  static const _radioStations = [
    (
      id: 'radio-cairo',
      title: 'إذاعة القرآن الكريم — القاهرة',
      subtitle: 'البث المباشر لإذاعة القرآن الكريم من القاهرة',
      url: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
    ),
    (
      id: 'radio-khushu',
      title: 'تلاوات خاشعة مختارة',
      subtitle: 'تلاوات متواصلة على مدار الساعة',
      url: 'https://backup.qurango.net/radio/salma',
    ),
    (
      id: 'radio-hussary',
      title: 'الشيخ محمود خليل الحصري',
      subtitle: 'المصحف المرتّل — بث مباشر',
      url: 'https://backup.qurango.net/radio/mahmoud_khalil_alhussary',
    ),
    (
      id: 'radio-minshawi',
      title: 'الشيخ محمد صديق المنشاوي',
      subtitle: 'المصحف المرتّل — بث مباشر',
      url: 'https://backup.qurango.net/radio/mohammed_siddiq_alminshawi',
    ),
    (
      id: 'radio-abdulbasit',
      title: 'الشيخ عبد الباسط عبد الصمد',
      subtitle: 'تلاوات مجودة ومرتلة — بث مباشر',
      url: 'https://backup.qurango.net/radio/abdulbasit_abdulsamad',
    ),
    (
      id: 'radio-alafasy',
      title: 'الشيخ مشاري راشد العفاسي',
      subtitle: 'المصحف المرتّل — بث مباشر',
      url: 'https://backup.qurango.net/radio/mishary_alafasi',
    ),
    (
      id: 'radio-tafseer',
      title: 'إذاعة التفسير المختصر',
      subtitle: 'تلاوة وتفسير ميسّر لآيات القرآن',
      url: 'https://backup.qurango.net/radio/tafseer',
    ),
  ];

  static const _tasbihPhrases = [
    'سُبْحَانَ اللَّهِ',
    'الْحَمْدُ لِلَّهِ',
    'اللَّهُ أَكْبَرُ',
    'لَا إِلَٰهَ إِلَّا اللَّهُ',
    'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ',
    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
    'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
  ];

  static const _morningAzkar = [
    (
      id: 'm1',
      text: 'آيَةُ الْكُرْسِيِّ: ﴿اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ لَّهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَن ذَا الَّذِي يَشْفَعُ عِندَهُ إِلَّا بِإِذْنِهِ ۚ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِّنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ﴾.',
      count: 1,
      note: 'من قالها حين يصبح أُجير من الجن حتى يمسي.',
    ),
    (
      id: 'm2',
      text: 'سورة الإخلاص، وسورة الفلق، وسورة الناس.',
      count: 3,
      note: 'من قالها ثلاث مرات حين يصبح وحين يمسي كفته من كل شيء.',
    ),
    (
      id: 'm3',
      text: 'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ.',
      count: 1,
      note: 'سيّد الاستغفار — رواه البخاري.',
    ),
    (
      id: 'm4',
      text: 'بِسْمِ اللَّهِ الَّذِي لَا يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ.',
      count: 3,
      note: 'لم يضرّه شيء بإذن الله.',
    ),
    (
      id: 'm5',
      text: 'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ صَلَّى اللَّهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا.',
      count: 3,
      note: 'كان حقًّا على الله أن يرضيه يوم القيامة.',
    ),
    (
      id: 'm6',
      text: 'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ.',
      count: 100,
      note: 'حُطّت خطاياه وإن كانت مثل زبد البحر.',
    ),
  ];

  static const _eveningAzkar = [
    (
      id: 'e1',
      text: 'آيَةُ الْكُرْسِيِّ: ﴿اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ لَّهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَن ذَا الَّذِي يَشْفَعُ عِندَهُ إِلَّا بِإِذْنِهِ ۚ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِّنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ﴾.',
      count: 1,
      note: 'من قالها حين يمسي أُجير من الجن حتى يصبح.',
    ),
    (
      id: 'e2',
      text: 'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا.',
      count: 1,
      note: 'رواه مسلم.',
    ),
    (
      id: 'e3',
      text: 'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ.',
      count: 3,
      note: 'لم يضرّه شيء في تلك الليلة.',
    ),
    (
      id: 'e4',
      text: 'حَسْبِيَ اللَّهُ لَا إِلَهَ إِلَّا هُوَ عَلَيْهِ تَوَكَّلْتُ وَهُوَ رَبُّ الْعَرْشِ الْعَظِيمِ.',
      count: 7,
      note: 'من قالها سبعًا كفاه الله ما أهمّه.',
    ),
    (
      id: 'e5',
      text: 'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ.',
      count: 10,
      note: 'أدركته شفاعتي يوم القيامة.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this);
  }

  Future<void> _detectLocation() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.always ||
          perm == LocationPermission.whileInUse) {
        final pos = await Geolocator.getCurrentPosition();
        if (mounted) {
          setState(() {
            _coords = Coordinates(pos.latitude, pos.longitude);
            _utcOffset = DateTime.now().timeZoneOffset;
            _cityLabel = 'موقعك الحالي (GPS)';
          });
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _locating = false);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _cashCtrl.dispose();
    _goldGramsCtrl.dispose();
    _goldPriceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('أدوات المسلم والإذاعة'),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'المواقيت والقبلة'),
            Tab(text: 'إذاعة القرآن'),
            Tab(text: 'الأذكار'),
            Tab(text: 'السبحة'),
            Tab(text: 'الزكاة'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildPrayerAndQibla(),
          _buildRadioTab(),
          _buildAzkarTab(),
          _buildTasbihTab(),
          _buildZakatTab(),
        ],
      ),
    );
  }

  Widget _buildPrayerAndQibla() {
    final c = context.colors;
    final params = CalculationMethod.egyptian.getParameters()
      ..madhab = Madhab.shafi;
    final now = DateTime.now();
    final times = PrayerTimes(
      _coords,
      DateComponents(now.year, now.month, now.day),
      params,
      utcOffset: _utcOffset,
    );
    final qiblaAngle = Qibla(_coords).direction;
    final fmt = DateFormat.jm('ar');
    String fmtTime(DateTime t) {
      final utc = t.toUtc();
      return fmt.format(DateTime(utc.year, utc.month, utc.day, utc.hour, utc.minute));
    }

    final rows = [
      ('الفجر', times.fajr),
      ('الشروق', times.sunrise),
      ('الظهر', times.dhuhr),
      ('العصر', times.asr),
      ('المغرب', times.maghrib),
      ('العشاء', times.isha),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.location_on_rounded, color: c.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _cityLabel,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                TextButton.icon(
                  onPressed: _locating ? null : _detectLocation,
                  icon: const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(_locating ? 'جاري التحديد...' : 'موقعي'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: rows.map((r) {
              return ListTile(
                title: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                trailing: Text(
                  fmtTime(r.$2),
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: c.primary,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Text(
                  'بوصلة القبلة (${ArabicUtils.toArabicDigits(qiblaAngle.round())}°)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                StreamBuilder<CompassEvent>(
                  stream: FlutterCompass.events,
                  builder: (_, snap) {
                    final heading = snap.data?.heading ?? 0;
                    final angle = (qiblaAngle - heading) * (math.pi / 180);
                    return Transform.rotate(
                      angle: angle,
                      child: Container(
                        width: 110,
                        height: 110,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: c.primarySoft,
                          border: Border.all(color: c.primary, width: 2),
                        ),
                        child: Icon(
                          Icons.navigation_rounded,
                          size: 54,
                          color: c.primary,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRadioTab() {
    final c = context.colors;
    final audio = ref.watch(audioControllerProvider);

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _radioStations.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        final s = _radioStations[i];
        final isPlaying = audio.currentTrack?.id == s.id && audio.isPlaying;
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              backgroundColor: isPlaying ? c.primary : c.primarySoft,
              child: Icon(
                Icons.radio_rounded,
                color: isPlaying ? c.onPrimary : c.primary,
              ),
            ),
            title: Text(s.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(s.subtitle, style: TextStyle(fontSize: 12.5, color: c.text3)),
            trailing: Icon(
              isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_filled_rounded,
              color: c.primary,
              size: 34,
            ),
            onTap: () {
              if (isPlaying) {
                ref.read(audioControllerProvider.notifier).togglePlayPause();
              } else {
                ref.read(audioControllerProvider.notifier).playTrack(
                      BasaerTrack(
                        id: s.id,
                        title: s.title,
                        subtitle: s.subtitle,
                        url: s.url,
                        isLive: true,
                      ),
                    );
              }
            },
          ),
        );
      },
    );
  }

  Widget _buildAzkarTab() {
    final c = context.colors;
    final list = _isEvening ? _eveningAzkar : _morningAzkar;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('أذكار الصباح')),
            ButtonSegment(value: true, label: Text('أذكار المساء')),
          ],
          selected: {_isEvening},
          onSelectionChanged: (v) => setState(() => _isEvening = v.first),
        ),
        const SizedBox(height: 14),
        ...list.map((z) {
          final done = _azkarDone[z.id] ?? 0;
          final completed = done >= z.count;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              color: completed ? c.primarySoft : c.card,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  if (completed) return;
                  HapticFeedback.lightImpact();
                  setState(() => _azkarDone[z.id] = done + 1);
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        z.text,
                        style: AppTheme.readingStyle(context, fontSize: 18, height: 1.8),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              z.note,
                              style: TextStyle(fontSize: 12, color: c.text3),
                            ),
                          ),
                          Chip(
                            label: Text(
                              '${ArabicUtils.toArabicDigits(done)} / ${ArabicUtils.toArabicDigits(z.count)}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildTasbihTab() {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          DropdownButtonFormField<int>(
            initialValue: _tasbihPhraseIndex,
            items: List.generate(
              _tasbihPhrases.length,
              (i) => DropdownMenuItem(value: i, child: Text(_tasbihPhrases[i])),
            ),
            onChanged: (v) {
              if (v != null) setState(() => _tasbihPhraseIndex = v);
            },
          ),
          const Spacer(),
          GestureDetector(
            onTap: () {
              final next = _tasbihCount + 1;
              if (next % 33 == 0) {
                HapticFeedback.heavyImpact();
              } else {
                HapticFeedback.lightImpact();
              }
              setState(() {
                _tasbihCount = next;
                _tasbihTotal += 1;
              });
            },
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF26604F), Color(0xFF1A4639)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(
                    color: c.primary.withValues(alpha: 0.28),
                    blurRadius: 28,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    ArabicUtils.toArabicDigits(_tasbihCount),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 54,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'اضغط للتسبيح',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'الإجمالي اليوم: ${ArabicUtils.toArabicDigits(_tasbihTotal)}',
            style: TextStyle(fontSize: 15, color: c.text2, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => setState(() => _tasbihCount = 0),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('تصفير العداد'),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  Widget _buildZakatTab() {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 40),
      children: [
        const Text('المدخرات النقدية', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextField(
          controller: _cashCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'أدخل إجمالي المدخرات',
            suffixText: 'ج.م',
          ),
        ),
        const SizedBox(height: 16),
        const Text('الذهب بالجرام (عيار ٢٤)', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextField(
          controller: _goldGramsCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'أدخل وزن الذهب',
            suffixText: 'جرام',
          ),
        ),
        const SizedBox(height: 16),
        const Text('سعر جرام الذهب عيار ٢٤', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        TextField(
          controller: _goldPriceCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: '4200',
            suffixText: 'ج.م',
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            final cash = double.tryParse(_cashCtrl.text) ?? 0;
            final goldGrams = double.tryParse(_goldGramsCtrl.text) ?? 0;
            final goldPrice = double.tryParse(_goldPriceCtrl.text) ?? 4200;
            final nisab = 85 * goldPrice;
            final total = cash + (goldGrams * goldPrice);
            setState(() {
              _zakatDue = total >= nisab ? total * 0.025 : 0;
            });
          },
          child: const Text('احسب الزكاة (٢.٥٪)'),
        ),
        if (_zakatDue != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: c.primarySoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              _zakatDue == 0
                  ? 'المبلغ لم يبلغ النصاب الشرعي (٨٥ جرام ذهب عيار ٢٤).'
                  : 'قيمة الزكاة الواجبة: ${_zakatDue!.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: c.primary,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
