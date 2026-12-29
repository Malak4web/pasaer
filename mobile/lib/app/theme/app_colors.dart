import 'package:flutter/material.dart';

/// ألوان الهوية البصرية لمنصة «بصائر» (الزمردي الأزهري والذهبي التراثي)
/// تدعم ٣ أوضاع: نهاري، ليلي OLED، وورقي دافئ (Sepia) للقراءة المطوّلة.
@immutable
class BasaerColors extends ThemeExtension<BasaerColors> {
  final Color bg;
  final Color card;
  final Color surface;
  final Color surface2;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color text2;
  final Color text3;
  final Color primary;
  final Color primarySoft;
  final Color onPrimary;
  final Color sand;
  final Color sandText;
  final Color videoBg;
  final Color videoText;
  final Color audioBg;
  final Color audioText;
  final Color lessonBg;
  final Color lessonText;
  final Color postBg;
  final Color postText;
  final Color glass;
  final Color glassStrong;
  final Color dangerBg;
  final Color dangerText;

  const BasaerColors({
    required this.bg,
    required this.card,
    required this.surface,
    required this.surface2,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.text2,
    required this.text3,
    required this.primary,
    required this.primarySoft,
    required this.onPrimary,
    required this.sand,
    required this.sandText,
    required this.videoBg,
    required this.videoText,
    required this.audioBg,
    required this.audioText,
    required this.lessonBg,
    required this.lessonText,
    required this.postBg,
    required this.postText,
    required this.glass,
    required this.glassStrong,
    required this.dangerBg,
    required this.dangerText,
  });

  static const light = BasaerColors(
    bg: Color(0xFFF4F7F6),
    card: Color(0xFFFFFFFF),
    surface: Color(0xFFEBF1EE),
    surface2: Color(0xFFE0EAE5),
    border: Color(0x14182420),
    borderStrong: Color(0x29182420),
    text: Color(0xFF182420),
    text2: Color(0xFF485B55),
    text3: Color(0xFF5C6F68),
    primary: Color(0xFF26604F),
    primarySoft: Color(0xFFE6F3EE),
    onPrimary: Color(0xFFFFFFFF),
    sand: Color(0xFFEFE6D8),
    sandText: Color(0xFF7D5F27),
    videoBg: Color(0xFFDCE8E3),
    videoText: Color(0xFF26604F),
    audioBg: Color(0xFFEFE6D8),
    audioText: Color(0xFF7D5F27),
    lessonBg: Color(0xFFE3E7F1),
    lessonText: Color(0xFF3D4F7A),
    postBg: Color(0xFFF1ECE9),
    postText: Color(0xFF7A4A3D),
    glass: Color(0xD6FFFFFF),
    glassStrong: Color(0xF0FCFDFD),
    dangerBg: Color(0xFFFEE2E2),
    dangerText: Color(0xFFB91C1C),
  );

  static const dark = BasaerColors(
    bg: Color(0xFF0B110F),
    card: Color(0xFF141E1B),
    surface: Color(0xFF1B2824),
    surface2: Color(0xFF22322D),
    border: Color(0x17E7EEEC),
    borderStrong: Color(0x2BE7EEEC),
    text: Color(0xFFE7EEEC),
    text2: Color(0xFFB0C0BA),
    text3: Color(0xFF95A8A1),
    primary: Color(0xFF6FB39D),
    primarySoft: Color(0xFF1B2D27),
    onPrimary: Color(0xFF0E1513),
    sand: Color(0xFF2E2A22),
    sandText: Color(0xFFD9BD85),
    videoBg: Color(0xFF1F332C),
    videoText: Color(0xFF8CCAB5),
    audioBg: Color(0xFF332C1F),
    audioText: Color(0xFFD9BD85),
    lessonBg: Color(0xFF232A3B),
    lessonText: Color(0xFFA9B8E0),
    postBg: Color(0xFF33261F),
    postText: Color(0xFFDFAE9C),
    glass: Color(0xD6141E1B),
    glassStrong: Color(0xF0141E1B),
    dangerBg: Color(0xFF3B1818),
    dangerText: Color(0xFFFCA5A5),
  );

  static const sepia = BasaerColors(
    bg: Color(0xFFF5EFE2),
    card: Color(0xFFFCF8EE),
    surface: Color(0xFFEBE2CE),
    surface2: Color(0xFFE0D4BC),
    border: Color(0x1A3D2E1E),
    borderStrong: Color(0x303D2E1E),
    text: Color(0xFF2B2118),
    text2: Color(0xFF5A4938),
    text3: Color(0xFF73604D),
    primary: Color(0xFF26604F),
    primarySoft: Color(0xFFDFECE6),
    onPrimary: Color(0xFFFFFFFF),
    sand: Color(0xFFEADBC2),
    sandText: Color(0xFF6D4F1B),
    videoBg: Color(0xFFDCE8E2),
    videoText: Color(0xFF26604F),
    audioBg: Color(0xFFEADBC2),
    audioText: Color(0xFF6D4F1B),
    lessonBg: Color(0xFFE1E4EC),
    lessonText: Color(0xFF3B4C73),
    postBg: Color(0xFFEDE2DA),
    postText: Color(0xFF754538),
    glass: Color(0xDEFCF8EE),
    glassStrong: Color(0xF2FCF8EE),
    dangerBg: Color(0xFFF8D7D4),
    dangerText: Color(0xFFA62626),
  );

  @override
  BasaerColors copyWith({
    Color? bg,
    Color? card,
    Color? surface,
    Color? surface2,
    Color? border,
    Color? borderStrong,
    Color? text,
    Color? text2,
    Color? text3,
    Color? primary,
    Color? primarySoft,
    Color? onPrimary,
    Color? sand,
    Color? sandText,
    Color? videoBg,
    Color? videoText,
    Color? audioBg,
    Color? audioText,
    Color? lessonBg,
    Color? lessonText,
    Color? postBg,
    Color? postText,
    Color? glass,
    Color? glassStrong,
    Color? dangerBg,
    Color? dangerText,
  }) {
    return BasaerColors(
      bg: bg ?? this.bg,
      card: card ?? this.card,
      surface: surface ?? this.surface,
      surface2: surface2 ?? this.surface2,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      text: text ?? this.text,
      text2: text2 ?? this.text2,
      text3: text3 ?? this.text3,
      primary: primary ?? this.primary,
      primarySoft: primarySoft ?? this.primarySoft,
      onPrimary: onPrimary ?? this.onPrimary,
      sand: sand ?? this.sand,
      sandText: sandText ?? this.sandText,
      videoBg: videoBg ?? this.videoBg,
      videoText: videoText ?? this.videoText,
      audioBg: audioBg ?? this.audioBg,
      audioText: audioText ?? this.audioText,
      lessonBg: lessonBg ?? this.lessonBg,
      lessonText: lessonText ?? this.lessonText,
      postBg: postBg ?? this.postBg,
      postText: postText ?? this.postText,
      glass: glass ?? this.glass,
      glassStrong: glassStrong ?? this.glassStrong,
      dangerBg: dangerBg ?? this.dangerBg,
      dangerText: dangerText ?? this.dangerText,
    );
  }

  @override
  BasaerColors lerp(ThemeExtension<BasaerColors>? other, double t) {
    if (other is! BasaerColors) return this;
    return BasaerColors(
      bg: Color.lerp(bg, other.bg, t)!,
      card: Color.lerp(card, other.card, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surface2: Color.lerp(surface2, other.surface2, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      text: Color.lerp(text, other.text, t)!,
      text2: Color.lerp(text2, other.text2, t)!,
      text3: Color.lerp(text3, other.text3, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      sand: Color.lerp(sand, other.sand, t)!,
      sandText: Color.lerp(sandText, other.sandText, t)!,
      videoBg: Color.lerp(videoBg, other.videoBg, t)!,
      videoText: Color.lerp(videoText, other.videoText, t)!,
      audioBg: Color.lerp(audioBg, other.audioBg, t)!,
      audioText: Color.lerp(audioText, other.audioText, t)!,
      lessonBg: Color.lerp(lessonBg, other.lessonBg, t)!,
      lessonText: Color.lerp(lessonText, other.lessonText, t)!,
      postBg: Color.lerp(postBg, other.postBg, t)!,
      postText: Color.lerp(postText, other.postText, t)!,
      glass: Color.lerp(glass, other.glass, t)!,
      glassStrong: Color.lerp(glassStrong, other.glassStrong, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
    );
  }
}

extension BasaerColorsX on BuildContext {
  BasaerColors get colors =>
      Theme.of(this).extension<BasaerColors>() ?? BasaerColors.light;
}
