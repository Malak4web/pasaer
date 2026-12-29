import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      pageBg: Color(0xFFFBF6E9),
      ink: Color(0xFF1D1812),
      accent: Color(0xFF26604F),
      ornament: Color(0xFFA67C37),
      bannerBg: Color(0xFFF2E6CC),
    ),
    MushafDesignPreset(
      id: 'azhari',
      name: 'المصحف الأزهري',
      pageBg: Color(0xFFF2F7F4),
      ink: Color(0xFF122620),
      accent: Color(0xFF1F5A48),
      ornament: Color(0xFF26604F),
      bannerBg: Color(0xFFE0EFE8),
    ),
    MushafDesignPreset(
      id: 'classic_white',
      name: 'أبيض نقي',
      pageBg: Color(0xFFFFFFFF),
      ink: Color(0xFF182420),
      accent: Color(0xFF26604F),
      ornament: Color(0xFF8C7346),
      bannerBg: Color(0xFFF1ECE1),
    ),
    MushafDesignPreset(
      id: 'amber',
      name: 'عنبر دافئ',
      pageBg: Color(0xFFF3E7D0),
      ink: Color(0xFF2A1E12),
      accent: Color(0xFF7D5320),
      ornament: Color(0xFF9C6D2E),
      bannerBg: Color(0xFFE7D4B1),
    ),
    MushafDesignPreset(
      id: 'night',
      name: 'ليلي هادئ',
      pageBg: Color(0xFF101916),
      ink: Color(0xFFE9F0EC),
      accent: Color(0xFF7BC0AA),
      ornament: Color(0xFFCBB07A),
      bannerBg: Color(0xFF1A2924),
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

/// إطار وزخرفة المصحف الكلاسيكي (حدود مزدوجة وزخارف زوايا)
class OrnateMushafFrame extends StatelessWidget {
  final MushafDesignPreset preset;
  final bool ornate;
  final Widget child;

  const OrnateMushafFrame({
    super.key,
    required this.preset,
    required this.ornate,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (!ornate) {
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        decoration: BoxDecoration(
          color: preset.pageBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: preset.ornament.withValues(alpha: 0.25)),
        ),
        child: child,
      );
    }

    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: preset.pageBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: preset.ornament.withValues(alpha: 0.72), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
        decoration: BoxDecoration(
          color: preset.pageBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: preset.accent.withValues(alpha: 0.45), width: 1.1),
        ),
        child: Stack(
          children: [
            Positioned(top: 0, right: 0, child: _CornerOrnament(color: preset.ornament)),
            Positioned(top: 0, left: 0, child: _CornerOrnament(color: preset.ornament)),
            Positioned(bottom: 0, right: 0, child: _CornerOrnament(color: preset.ornament)),
            Positioned(bottom: 0, left: 0, child: _CornerOrnament(color: preset.ornament)),
            child,
          ],
        ),
      ),
    );
  }
}

class _CornerOrnament extends StatelessWidget {
  final Color color;
  const _CornerOrnament({required this.color});

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.flare_rounded,
      size: 13,
      color: color.withValues(alpha: 0.5),
    );
  }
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
              'إطار وزخرفة المصحف الكلاسيكية',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('حدود مزدوجة وزخارف زوايا مستوحاة من مصحف المدينة'),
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
