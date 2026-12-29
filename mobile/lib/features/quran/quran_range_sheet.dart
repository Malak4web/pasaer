import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/theme/app_colors.dart';
import '../../core/audio/audio_provider.dart';
import '../../core/audio/basaer_audio_handler.dart';
import '../../core/utils/arabic_utils.dart';
import 'quran_data.dart';
import 'quran_repository.dart';

/// نافذة تحديد نطاق آيات (من آية إلى آية) بصوت قارئ معين — استماع ودمج وتحميل MP3 واحد
class QuranRangeDownloadSheet extends ConsumerStatefulWidget {
  final int initialSurah;
  final String initialReciterId;
  final String riwayahId;
  final MushafMeta meta;
  final Map<int, List<QuranAyah>> surahs;

  const QuranRangeDownloadSheet({
    super.key,
    required this.initialSurah,
    required this.initialReciterId,
    required this.riwayahId,
    required this.meta,
    required this.surahs,
  });

  static Future<void> show(
    BuildContext context, {
    required int initialSurah,
    required String initialReciterId,
    required String riwayahId,
    required MushafMeta meta,
    required Map<int, List<QuranAyah>> surahs,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuranRangeDownloadSheet(
        initialSurah: initialSurah,
        initialReciterId: initialReciterId,
        riwayahId: riwayahId,
        meta: meta,
        surahs: surahs,
      ),
    );
  }

  @override
  ConsumerState<QuranRangeDownloadSheet> createState() =>
      _QuranRangeDownloadSheetState();
}

class _QuranRangeDownloadSheetState
    extends ConsumerState<QuranRangeDownloadSheet> {
  late int _surah;
  late String _reciterId;
  late TextEditingController _fromCtrl;
  late TextEditingController _toCtrl;

  bool _downloading = false;
  double _progress = 0;
  String? _statusMsg;
  String? _errorMsg;

  int get _maxAyah => widget.surahs[_surah]?.length ?? 1;

  int get _fromAyah =>
      (int.tryParse(_fromCtrl.text.trim()) ?? 1).clamp(1, _maxAyah);

  int get _toAyah =>
      (int.tryParse(_toCtrl.text.trim()) ?? _fromAyah).clamp(_fromAyah, _maxAyah);

  int get _count => (_toAyah - _fromAyah + 1).clamp(0, 6236);

  @override
  void initState() {
    super.initState();
    _surah = widget.initialSurah;
    _reciterId = widget.initialReciterId;
    final defaultTo = _maxAyah < 5 ? _maxAyah : 5;
    _fromCtrl = TextEditingController(text: '1');
    _toCtrl = TextEditingController(text: '$defaultTo');
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    super.dispose();
  }

  void _onSurahChanged(int nextSurah) {
    setState(() {
      _surah = nextSurah;
      final max = widget.surahs[nextSurah]?.length ?? 1;
      _fromCtrl.text = '1';
      _toCtrl.text = '${max < 5 ? max : 5}';
      _errorMsg = null;
      _statusMsg = null;
    });
  }

  String _ayahAudioUrl(String reciterId, int globalAyah, {int bitrate = 128}) {
    return 'https://cdn.islamic.network/quran/audio/$bitrate/$reciterId/$globalAyah.mp3';
  }

  /// تشغيل نطاق الآيات المحدد مباشرة بالتسلسل في المشغّل الموحّد
  Future<void> _playRange() async {
    final gStart = widget.meta.surahGlobalStart[_surah] ?? 1;
    final from = _fromAyah;
    final to = _toAyah;
    final reciter = QuranData.reciters.firstWhere(
      (r) => r.id == _reciterId,
      orElse: () => QuranData.reciters.first,
    );
    final surahName = 'سورة ${QuranData.surahNames[_surah]}';

    final queue = <BasaerTrack>[];
    for (int v = from; v <= to; v++) {
      final globalNum = gStart + (v - 1);
      queue.add(
        BasaerTrack(
          id: 'range_${_reciterId}_${_surah}_$v',
          title: '$surahName — آية ${ArabicUtils.toArabicDigits(v)}',
          subtitle: reciter.name,
          url: _ayahAudioUrl(_reciterId, globalNum),
        ),
      );
    }

    if (queue.isEmpty) return;
    await ref.read(audioControllerProvider.notifier).playTrack(
          queue.first,
          queue: queue,
        );
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'بدأ تشغيل $surahName (من آية ${ArabicUtils.toArabicDigits(from)} إلى ${ArabicUtils.toArabicDigits(to)})',
          ),
        ),
      );
    }
  }

  /// دمج وتحميل الآيات المحددة في ملف MP3 واحد (حتى ٦٠ آية)
  Future<void> _downloadMergedMp3() async {
    final from = _fromAyah;
    final to = _toAyah;
    final total = to - from + 1;

    if (total <= 0) return;
    if (total > 60) {
      setState(() {
        _errorMsg = 'الحد الأقصى للدمج المباشر ٦٠ آية في المرة الواحدة.';
      });
      return;
    }

    setState(() {
      _downloading = true;
      _progress = 0;
      _errorMsg = null;
      _statusMsg = 'جاري تجهيز ودمج ${ArabicUtils.formatAyahCount(total)}...';
    });

    final gStart = widget.meta.surahGlobalStart[_surah] ?? 1;
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 20),
        responseType: ResponseType.bytes,
      ),
    );
    final builder = BytesBuilder(copy: false);

    try {
      for (int i = 0; i < total; i++) {
        final v = from + i;
        final gNum = gStart + (v - 1);
        if (mounted) {
          setState(() {
            _progress = i / total;
            _statusMsg =
                'جاري تحميل ودمج الآية ${ArabicUtils.toArabicDigits(i + 1)} من ${ArabicUtils.toArabicDigits(total)}...';
          });
        }

        List<int>? bytes;
        try {
          final res = await dio.get<List<int>>(
            _ayahAudioUrl(_reciterId, gNum, bitrate: 128),
          );
          bytes = res.data;
        } catch (_) {
          // محاولة الجودة البديلة 64kbps
          final res64 = await dio.get<List<int>>(
            _ayahAudioUrl(_reciterId, gNum, bitrate: 64),
          );
          bytes = res64.data;
        }

        if (bytes != null && bytes.isNotEmpty) {
          builder.add(bytes);
        }
      }

      final merged = builder.takeBytes();
      final filename = 'basaer-surah-$_surah-ayah-$from-to-$to.mp3';

      if (kIsWeb) {
        await Share.shareXFiles(
          [XFile.fromData(merged, name: filename, mimeType: 'audio/mpeg')],
          text:
              'سورة ${QuranData.surahNames[_surah]} — من الآية $from إلى $to · بصائر',
        );
      } else {
        final dir = await getApplicationDocumentsDirectory();
        final outDir = Directory(p.join(dir.path, 'basaer_quran_clips'));
        if (!await outDir.exists()) await outDir.create(recursive: true);
        final file = File(p.join(outDir.path, filename));
        await file.writeAsBytes(merged);

        await Share.shareXFiles(
          [XFile(file.path, mimeType: 'audio/mpeg')],
          text:
              'سورة ${QuranData.surahNames[_surah]} — من الآية $from إلى $to · بصائر',
        );
      }

      if (mounted) {
        setState(() {
          _downloading = false;
          _progress = 1;
          _statusMsg =
              'تم دمج وتحميل ${ArabicUtils.formatAyahCount(total)} في ملف MP3 واحد بنجاح!';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _downloading = false;
          _errorMsg = 'تعذّر تحميل بعض الآيات. تأكد من اتصالك بالإنترنت وحاول مجددًا.';
        });
      }
    }
  }

  /// نسخ نص المقطع القرآني المحدد
  Future<void> _copyRangeText() async {
    final from = _fromAyah;
    final to = _toAyah;
    final repo = ref.read(quranRepositoryProvider);
    final buf = StringBuffer(
      'سورة ${QuranData.surahNames[_surah]} — من الآية ${ArabicUtils.toArabicDigits(from)} إلى ${ArabicUtils.toArabicDigits(to)}\n\n',
    );
    for (int v = from; v <= to; v++) {
      final t = repo.ayahText(widget.riwayahId, _surah, v);
      buf.write('$t ﴿${ArabicUtils.toArabicDigits(v)}﴾ ');
    }
    await Clipboard.setData(ClipboardData(text: buf.toString().trim()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ نص الآيات المحددة بنجاح')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom +
            MediaQuery.of(context).padding.bottom +
            20,
      ),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: c.borderStrong,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.download_for_offline_rounded, color: c.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'تحميل أو تشغيل مقطع آيات MP3',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: c.text,
                        ),
                      ),
                      Text(
                        'حدّد السورة والقارئ ونطاق الآيات لدمجها في ملف واحد',
                        style: TextStyle(fontSize: 12, color: c.text3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // اختيار القارئ
            const Text('القارئ', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _reciterId,
              isExpanded: true,
              items: QuranData.reciters
                  .map(
                    (r) => DropdownMenuItem(
                      value: r.id,
                      child: Text(r.name, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: _downloading
                  ? null
                  : (v) {
                      if (v != null) setState(() => _reciterId = v);
                    },
            ),
            const SizedBox(height: 14),

            // اختيار السورة
            const Text('السورة', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(height: 6),
            DropdownButtonFormField<int>(
              initialValue: _surah,
              isExpanded: true,
              items: List.generate(
                114,
                (i) => DropdownMenuItem(
                  value: i + 1,
                  child: Text(
                    '${ArabicUtils.toArabicDigits(i + 1)}. سورة ${QuranData.surahNames[i + 1]} (${ArabicUtils.formatAyahCount(widget.surahs[i + 1]?.length ?? 0)})',
                  ),
                ),
              ),
              onChanged: _downloading
                  ? null
                  : (v) {
                      if (v != null) _onSurahChanged(v);
                    },
            ),
            const SizedBox(height: 14),

            // من آية / إلى آية
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'من آية',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _fromCtrl,
                        enabled: !_downloading,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: '1',
                          suffixText: 'من $_maxAyah',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'إلى آية',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _toCtrl,
                        enabled: !_downloading,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: '$_maxAyah',
                          suffixText: 'حد ٦٠',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (_downloading) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: _progress > 0 ? _progress : null,
                color: c.primary,
                backgroundColor: c.surface,
              ),
            ],
            if (_statusMsg != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMsg!,
                style: TextStyle(
                  color: c.primary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_errorMsg != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.dangerBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(_errorMsg!, style: TextStyle(color: c.dangerText, fontSize: 13)),
              ),
            ],
            const SizedBox(height: 18),

            // أزرار التحميل والتشغيل والنسخ
            FilledButton.icon(
              onPressed: _downloading ? null : _downloadMergedMp3,
              icon: const Icon(Icons.download_rounded),
              label: Text(
                'تحميل MP3 مدمج (${ArabicUtils.formatAyahCount(_count)})',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _downloading ? null : _playRange,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('استماع للمقطع'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _downloading ? null : _copyRangeText,
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('نسخ النص'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
