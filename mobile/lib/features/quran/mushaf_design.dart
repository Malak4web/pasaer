import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../app/theme/app_theme.dart';
import '../../core/utils/arabic_utils.dart';

/// أنماط تصميم المصحف المخصصة (ألوان الورق والحبر والزخرفة)
class MushafDesignPreset {
  final String id;
  final String name;
  final Color pageBg;
  final Color ink;
  final Color accent;
  final Color ornament;
  final Color bannerBg;

  const MushafDesignPreset({
    required this.id,
    required this.name,
    required this.pageBg,
    required this.ink,
    required this.accent,
    required this.ornament,
    required this.bannerBg,
  });

  static const List<MushafDesignPreset> presets = [
    MushafDesignPreset(
      id: 'madinah',
      name: 'مصحف المدينة',
      pageBg: Color(0xFFFDF8EC),
      ink: Color(0xFF1A140E),
      accent: Color(0xFF1E5B48),
      ornament: Color(0xFFB08436),
      bannerBg: Color(0xFFF4E8CD),
    ),
    MushafDesignPreset(
      id: 'azhari',
      name: 'المصحف الأزهري',
      pageBg: Color(0xFFF2F8F5),
      ink: Color(0xFF122620),
      accent: Color(0xFF1B5745),
      ornament: Color(0xFF9F7A38),
      bannerBg: Color(0xFFE0EFE8),
    ),
    MushafDesignPreset(
      id: 'classic_white',
      name: 'أبيض نقي',
      pageBg: Color(0xFFFFFFFF),
      ink: Color(0xFF182420),
      accent: Color(0xFF26604F),
      ornament: Color(0xFF9B793E),
      bannerBg: Color(0xFFF3EFE4),
    ),
    MushafDesignPreset(
      id: 'amber',
      name: 'عنبر دافئ',
      pageBg: Color(0xFFF4E8D1),
      ink: Color(0xFF2A1E12),
      accent: Color(0xFF7D5320),
      ornament: Color(0xFF9C6D2E),
      bannerBg: Color(0xFFE8D5B2),
    ),
    MushafDesignPreset(
      id: 'night',
      name: 'ليلي هادئ',
      pageBg: Color(0xFF101916),
      ink: Color(0xFFE9F0EC),
      accent: Color(0xFF7BC0AA),
      ornament: Color(0xFFCBB07A),
      bannerBg: Color(0xFF192822),
    ),
  ];

  static MushafDesignPreset byId(String id) {
    return presets.firstWhere((p) => p.id == id, orElse: () => presets.first);
  }
}

class MushafDesignSettings {
  final String presetId;
  final bool ornateFrame;
  final double fontSize;
  final double lineHeight;

  const MushafDesignSettings({
    this.presetId = 'madinah',
    this.ornateFrame = true,
    this.fontSize = 24,
    this.lineHeight = 2.05,
  });

  MushafDesignPreset get preset => MushafDesignPreset.byId(presetId);

  MushafDesignSettings copyWith({
    String? presetId,
    bool? ornateFrame,
    double? fontSize,
    double? lineHeight,
  }) {
    return MushafDesignSettings(
      presetId: presetId ?? this.presetId,
      ornateFrame: ornateFrame ?? this.ornateFrame,
      fontSize: fontSize ?? this.fontSize,
      lineHeight: lineHeight ?? this.lineHeight,
    );
  }

  static Future<MushafDesignSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return MushafDesignSettings(
      presetId: prefs.getString('mushaf_design_preset') ?? 'madinah',
      ornateFrame: prefs.getBool('mushaf_ornate_frame') ?? true,
      fontSize: prefs.getDouble('quran_font_size') ?? 24,
      lineHeight: prefs.getDouble('mushaf_line_height') ?? 2.05,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('mushaf_design_preset', presetId);
    await prefs.setBool('mushaf_ornate_frame', ornateFrame);
    await prefs.setDouble('quran_font_size', fontSize);
    await prefs.setDouble('mushaf_line_height', lineHeight);
  }
}

/// إطار وزخرفة مصحف المدينة المنورة الأصيل (برواز ثلاثي الطبقات، شريط زخرفي هندسي،
/// نجوم ثمانية إسلامية في الزوايا الأربع، وحلية رقم الصفحة وتأثير طيّة الورق)
class OrnateMushafFrame extends StatelessWidget {
  final MushafDesignPreset preset;
  final bool ornate;
  final int pageNumber;
  final Widget child;

  const OrnateMushafFrame({
    super.key,
    required this.preset,
    required this.ornate,
    required this.pageNumber,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!ornate) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        decoration: BoxDecoration(
          color: preset.pageBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: preset.ornament.withValues(alpha: 0.25)),
        ),
        child: child,
      );
    }

    final isEvenPage = pageNumber.isEven;

    return Container(
      decoration: BoxDecoration(
        color: preset.pageBg,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            // تأثير طيّة صفحة المصحف الورقي على حافة التجليد
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: isEvenPage ? Alignment.centerRight : Alignment.centerLeft,
                    end: isEvenPage ? Alignment.centerLeft : Alignment.centerRight,
                    stops: const [0.0, 0.06, 0.14, 1.0],
                    colors: [
                      Colors.black.withValues(alpha: 0.09),
                      Colors.black.withValues(alpha: 0.03),
                      Colors.transparent,
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            // البرواز الهندسي المزخرف لمصحف المدينة
            CustomPaint(
              painter: _MadinahMushafBorderPainter(
                ornament: preset.ornament,
                accent: preset.accent,
                bannerBg: preset.bannerBg,
                pageBg: preset.pageBg,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
                child: child,
              ),
            ),
            // حلية رقم الصفحة المدمجة في أسفل البرواز
            Positioned(
              bottom: 3,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                  decoration: BoxDecoration(
                    color: preset.pageBg,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: preset.ornament.withValues(alpha: 0.85),
                      width: 1.3,
                    ),
                  ),
                  child: Text(
                    ArabicUtils.toArabicDigits(pageNumber),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: preset.ornament,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MadinahMushafBorderPainter extends CustomPainter {
  final Color ornament;
  final Color accent;
  final Color bannerBg;
  final Color pageBg;

  const _MadinahMushafBorderPainter({
    required this.ornament,
    required this.accent,
    required this.bannerBg,
    required this.pageBg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const outerInset = 6.0;
    const bandWidth = 7.0;
    const innerInset = outerInset + bandWidth;

    final outerRect = Rect.fromLTWH(
      outerInset,
      outerInset,
      size.width - outerInset * 2,
      size.height - outerInset * 2 - 4,
    );
    final innerRect = Rect.fromLTWH(
      innerInset,
      innerInset,
      size.width - innerInset * 2,
      size.height - innerInset * 2 - 4,
    );

    // ١) تعبئة شريط البرواز بلون ذهبي/تراثي هادئ
    final bandPaint = Paint()
      ..color = bannerBg.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = bandWidth;
    final midRect = Rect.fromLTWH(
      outerInset + bandWidth / 2,
      outerInset + bandWidth / 2,
      size.width - (outerInset + bandWidth / 2) * 2,
      size.height - (outerInset + bandWidth / 2) * 2 - 4,
    );
    canvas.drawRect(midRect, bandPaint);

    // ٢) زخرفة معينات هندسية إسلامية متكررة داخل شريط البرواز
    final diamondPaint = Paint()
      ..color = ornament.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    const step = 12.0;
    // الأعلى والأسفل
    for (double x = innerInset + 8; x < size.width - innerInset - 8; x += step) {
      _drawDiamond(canvas, Offset(x, outerInset + bandWidth / 2), 2.6, diamondPaint);
      _drawDiamond(
        canvas,
        Offset(x, size.height - 4 - outerInset - bandWidth / 2),
        2.6,
        diamondPaint,
      );
    }
    // اليمين واليسار
    for (double y = innerInset + 8; y < size.height - 4 - innerInset - 8; y += step) {
      _drawDiamond(canvas, Offset(outerInset + bandWidth / 2, y), 2.6, diamondPaint);
      _drawDiamond(
        canvas,
        Offset(size.width - outerInset - bandWidth / 2, y),
        2.6,
        diamondPaint,
      );
    }

    // ٣) الإطار الخارجي العريض والداخلي الدقيق
    final outerStroke = Paint()
      ..color = ornament.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9;
    final innerStroke = Paint()
      ..color = accent.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final hairStroke = Paint()
      ..color = ornament.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    canvas.drawRect(outerRect, outerStroke);
    canvas.drawRect(innerRect, innerStroke);
    canvas.drawRect(innerRect.deflate(2.5), hairStroke);

    // ٤) نجوم ثمانية إسلامية (زخارف الزوايا الأربع)
    final corners = [
      const Offset(innerInset, innerInset),
      Offset(size.width - innerInset, innerInset),
      Offset(innerInset, size.height - 4 - innerInset),
      Offset(size.width - innerInset, size.height - 4 - innerInset),
    ];
    for (final center in corners) {
      _drawIslamicCornerRosette(canvas, center, 8.5);
    }
  }

  void _drawDiamond(Canvas canvas, Offset c, double r, Paint paint) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - r, c.dy)
      ..close();
    canvas.drawPath(p, paint);
  }

  void _drawIslamicCornerRosette(Canvas canvas, Offset c, double r) {
    final bgFill = Paint()..color = pageBg;
    final goldFill = Paint()..color = bannerBg;
    final goldStroke = Paint()
      ..color = ornament
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final dotPaint = Paint()..color = accent;

    canvas.drawCircle(c, r, bgFill);
    canvas.drawCircle(c, r - 1, goldFill);

    // نجمة ثمانية (مربعان متداخلان بزاوية 45 درجة)
    for (final angle in [0.0, math.pi / 4]) {
      final path = Path();
      for (int i = 0; i < 4; i++) {
        final a = angle + i * math.pi / 2;
        final pt = Offset(c.dx + (r - 1.2) * math.cos(a), c.dy + (r - 1.2) * math.sin(a));
        if (i == 0) {
          path.moveTo(pt.dx, pt.dy);
        } else {
          path.lineTo(pt.dx, pt.dy);
        }
      }
      path.close();
      canvas.drawPath(path, goldStroke);
    }
    canvas.drawCircle(c, 2.0, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _MadinahMushafBorderPainter old) =>
      old.ornament != ornament || old.accent != accent || old.pageBg != pageBg;
}

/// شريط عنوان السورة المزخرف على طراز مصحف المدينة (أقواس جانبية وزخارف ذهبية)
class MushafSurahCartouche extends StatelessWidget {
  final String surahName;
  final MushafDesignPreset preset;
  final bool ornate;

  const MushafSurahCartouche({
    super.key,
    required this.surahName,
    required this.preset,
    required this.ornate,
  });

  @override
  Widget build(BuildContext context) {
    if (!ornate) {
      return Container(
        margin: const EdgeInsets.only(top: 6, bottom: 10),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        decoration: BoxDecoration(
          color: preset.bannerBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: preset.ornament.withValues(alpha: 0.45)),
        ),
        child: Text(
          'سورة $surahName',
          textAlign: TextAlign.center,
          style: AppTheme.readingStyle(
            context,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: preset.ornament,
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 12),
      height: 54,
      child: CustomPaint(
        painter: _SurahCartouchePainter(
          ornament: preset.ornament,
          accent: preset.accent,
          bannerBg: preset.bannerBg,
          pageBg: preset.pageBg,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 42),
            child: Text(
              'سورة $surahName',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.readingStyle(
                context,
                fontSize: 21,
                height: 1.3,
                fontWeight: FontWeight.w700,
                color: preset.accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SurahCartouchePainter extends CustomPainter {
  final Color ornament;
  final Color accent;
  final Color bannerBg;
  final Color pageBg;

  const _SurahCartouchePainter({
    required this.ornament,
    required this.accent,
    required this.bannerBg,
    required this.pageBg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final midY = h / 2;

    // شريط خلفي مستطيل مزخرف
    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 4, w - 4, h - 8),
      const Radius.circular(6),
    );
    canvas.drawRRect(outerRect, Paint()..color = bannerBg);
    canvas.drawRRect(
      outerRect,
      Paint()
        ..color = ornament.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // الخرطوشة الوسطية المقوّسة (شكل مصحف الملك فهد)
    final cartouche = Path()
      ..moveTo(34, 8)
      ..lineTo(w - 34, 8)
      ..quadraticBezierTo(w - 20, midY, w - 34, h - 8)
      ..lineTo(34, h - 8)
      ..quadraticBezierTo(20, midY, 34, 8)
      ..close();

    canvas.drawPath(cartouche, Paint()..color = pageBg);
    canvas.drawPath(
      cartouche,
      Paint()
        ..color = accent.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    // حلية زهرية على اليمين واليسار
    final sideFill = Paint()..color = accent.withValues(alpha: 0.22);
    final sideStroke = Paint()
      ..color = ornament
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final cx in [14.0, w - 14.0]) {
      final p = Path()
        ..moveTo(cx, midY - 9)
        ..lineTo(cx + 7, midY)
        ..lineTo(cx, midY + 9)
        ..lineTo(cx - 7, midY)
        ..close();
      canvas.drawPath(p, sideFill);
      canvas.drawPath(p, sideStroke);
      canvas.drawCircle(Offset(cx, midY), 2.2, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(covariant _SurahCartouchePainter old) =>
      old.ornament != ornament || old.accent != accent || old.bannerBg != bannerBg;
}

/// نافذة تخصيص تصميم المصحف (الألوان، الزخرفة، حجم الخط، تباعد الأسطر)
class MushafCustomizerSheet extends StatefulWidget {
  final MushafDesignSettings initial;
  final ValueChanged<MushafDesignSettings> onChanged;

  const MushafCustomizerSheet({
    super.key,
    required this.initial,
    required this.onChanged,
  });

  static Future<void> show(
    BuildContext context, {
    required MushafDesignSettings initial,
    required ValueChanged<MushafDesignSettings> onChanged,
  }) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MushafCustomizerSheet(initial: initial, onChanged: onChanged),
    );
  }

  @override
  State<MushafCustomizerSheet> createState() => _MushafCustomizerSheetState();
}

class _MushafCustomizerSheetState extends State<MushafCustomizerSheet> {
  late MushafDesignSettings _s;

  @override
  void initState() {
    super.initState();
    _s = widget.initial;
  }

  void _update(MushafDesignSettings next) {
    setState(() => _s = next);
    widget.onChanged(next);
    next.save();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).padding.bottom + 22,
      ),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'تخصيص تصميم المصحف',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 16),
          const Text(
            'لون الورق والزخرفة',
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: MushafDesignPreset.presets.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final p = MushafDesignPreset.presets[i];
                final active = p.id == _s.presetId;
                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _update(_s.copyWith(presetId: p.id)),
                  child: Container(
                    width: 104,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: p.pageBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: active ? p.accent : p.ornament.withValues(alpha: 0.4),
                        width: active ? 2.4 : 1.2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircleAvatar(radius: 6, backgroundColor: p.accent),
                            const SizedBox(width: 5),
                            CircleAvatar(radius: 6, backgroundColor: p.ornament),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'إطار وزخرفة مصحف المدينة الكلاسيكية',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('برواز هندسي مزخرف ونجوم الزوايا وخرطوشة السورة وطيّة الورق'),
            value: _s.ornateFrame,
            onChanged: (v) => _update(_s.copyWith(ornateFrame: v)),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Text('حجم الخط', style: TextStyle(fontWeight: FontWeight.w700)),
              Expanded(
                child: Slider(
                  value: _s.fontSize,
                  min: 18,
                  max: 36,
                  divisions: 9,
                  onChanged: (v) => _update(_s.copyWith(fontSize: v)),
                ),
              ),
              Text('${_s.fontSize.round()}'),
            ],
          ),
          Row(
            children: [
              const Text('تباعد الأسطر', style: TextStyle(fontWeight: FontWeight.w700)),
              Expanded(
                child: Slider(
                  value: _s.lineHeight,
                  min: 1.7,
                  max: 2.5,
                  divisions: 8,
                  onChanged: (v) => _update(_s.copyWith(lineHeight: v)),
                ),
              ),
              Text(_s.lineHeight.toStringAsFixed(1)),
            ],
          ),
        ],
      ),
    );
  }
}
