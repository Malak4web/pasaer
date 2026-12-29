import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/theme/app_theme.dart';

/// نافذة إنشاء ومشاركة بطاقة اقتباس مصورة بهوية بصائر
class QuoteCardSheet extends StatefulWidget {
  final String quote;
  final String reference;

  const QuoteCardSheet({
    super.key,
    required this.quote,
    required this.reference,
  });

  static Future<void> show(
    BuildContext context, {
    required String quote,
    required String reference,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => QuoteCardSheet(quote: quote, reference: reference),
    );
  }

  @override
  State<QuoteCardSheet> createState() => _QuoteCardSheetState();
}

class _QuoteCardSheetState extends State<QuoteCardSheet> {
  final GlobalKey _cardKey = GlobalKey();
  int _styleIndex = 0;
  bool _sharing = false;

  static const _styles = [
    (
      name: 'زمردي',
      bg: [Color(0xFF1A473A), Color(0xFF26604F)],
      text: Colors.white,
      accent: Color(0xFFE5CE9E),
    ),
    (
      name: 'ورقي',
      bg: [Color(0xFFFBF6EA), Color(0xFFF1E5CE)],
      text: Color(0xFF231B12),
      accent: Color(0xFF26604F),
    ),
    (
      name: 'ليلي',
      bg: [Color(0xFF0E1714), Color(0xFF192B25)],
      text: Color(0xFFEAF2EF),
      accent: Color(0xFF83C5B0),
    ),
  ];

  Future<void> _shareAsImage() async {
    setState(() => _sharing = true);
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) return;

      final dir = await getTemporaryDirectory();
      final file = File(
        p.join(dir.path, 'basaer_quote_${DateTime.now().millisecondsSinceEpoch}.png'),
      );
      await file.writeAsBytes(bytes.buffer.asUint8List());
      await Share.shareXFiles([XFile(file.path)], text: '${widget.quote}\n— ${widget.reference} · منصة بصائر');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _styles[_styleIndex];
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).padding.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'مشاركة كبطاقة اقتباس',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          RepaintBoundary(
            key: _cardKey,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: style.bg,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'بصائر',
                        style: TextStyle(
                          color: style.accent,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Icon(Icons.format_quote_rounded, color: style.accent, size: 28),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.quote,
                    textAlign: TextAlign.right,
                    style: AppTheme.readingStyle(
                      context,
                      fontSize: 21,
                      height: 1.8,
                      color: style.text,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Divider(color: style.accent.withValues(alpha: 0.25)),
                  const SizedBox(height: 8),
                  Text(
                    widget.reference,
                    style: TextStyle(
                      color: style.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_styles.length, (i) {
              final selected = i == _styleIndex;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: ChoiceChip(
                  label: Text(_styles[i].name),
                  selected: selected,
                  onSelected: (_) => setState(() => _styleIndex = i),
                ),
              );
            }),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _sharing ? null : _shareAsImage,
              icon: _sharing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.share_rounded),
              label: Text(_sharing ? 'جاري تجهيز البطاقة...' : 'مشاركة الصورة الآن'),
            ),
          ),
        ],
      ),
    );
  }
}
