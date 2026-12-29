import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_colors.dart';
import '../audio/audio_provider.dart';
import '../utils/arabic_utils.dart';

/// المشغّل المصغّر العائم فوق شريط التنقل السفلي
class MiniAudioPlayer extends ConsumerWidget {
  const MiniAudioPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audio = ref.watch(audioControllerProvider);
    final track = audio.currentTrack;
    if (track == null) return const SizedBox.shrink();

    final c = context.colors;
    final progress = (!track.isLive && audio.duration.inMilliseconds > 0)
        ? (audio.position.inMilliseconds / audio.duration.inMilliseconds).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: GestureDetector(
        onTap: () => NowPlayingSheet.show(context),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              height: 62,
              decoration: BoxDecoration(
                color: c.glassStrong,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.borderStrong),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: c.primarySoft,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Icon(
                              track.isLive ? Icons.radio_rounded : Icons.headphones_rounded,
                              color: c.primary,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  track.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: c.text,
                                  ),
                                ),
                                Text(
                                  track.isLive
                                      ? 'بث مباشر · ${track.subtitle}'
                                      : track.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: c.text3),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 36,
                            height: 36,
                            child: audio.isBuffering
                                ? Center(
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: c.primary,
                                      ),
                                    ),
                                  )
                                : InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      ref
                                          .read(audioControllerProvider.notifier)
                                          .togglePlayPause();
                                    },
                                    child: Center(
                                      child: Icon(
                                        audio.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: c.primary,
                                        size: 26,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 4),
                          SizedBox(
                            width: 32,
                            height: 36,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () =>
                                  ref.read(audioControllerProvider.notifier).stop(),
                              child: Center(
                                child: Icon(Icons.close_rounded, color: c.text3, size: 20),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!track.isLive && progress > 0)
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 3,
                      backgroundColor: c.border,
                      valueColor: AlwaysStoppedAnimation(c.primary),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// شاشة المشغّل الصوتي الكاملة (Now Playing Sheet)
class NowPlayingSheet extends ConsumerWidget {
  const NowPlayingSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const NowPlayingSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audio = ref.watch(audioControllerProvider);
    final ctrl = ref.read(audioControllerProvider.notifier);
    final track = audio.currentTrack;
    final c = context.colors;

    if (track == null) return const SizedBox.shrink();

    final maxMs = audio.duration.inMilliseconds > 0
        ? audio.duration.inMilliseconds.toDouble()
        : 1.0;
    final posMs = audio.position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        14,
        24,
        MediaQuery.of(context).padding.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: c.borderStrong,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [c.primary, c.primary.withValues(alpha: 0.72)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: c.primary.withValues(alpha: 0.25),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Icon(
              track.isLive ? Icons.radio_rounded : Icons.headphones_rounded,
              color: c.onPrimary,
              size: 48,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            track.title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: c.text),
          ),
          const SizedBox(height: 6),
          Text(
            track.subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: c.text2),
          ),
          if (audio.error != null) ...[
            const SizedBox(height: 10),
            Text(
              audio.error!,
              style: TextStyle(color: c.dangerText, fontSize: 13),
            ),
          ],
          const SizedBox(height: 22),
          if (track.isLive)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 10, color: c.primary),
                  const SizedBox(width: 6),
                  Text(
                    'بث إذاعي مباشر',
                    style: TextStyle(
                      color: c.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            Slider(
              value: posMs,
              min: 0,
              max: maxMs,
              activeColor: c.primary,
              inactiveColor: c.surface2,
              onChanged: (v) => ctrl.seek(Duration(milliseconds: v.round())),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    ArabicUtils.formatDuration(audio.position),
                    style: TextStyle(fontSize: 12.5, color: c.text3),
                  ),
                  Text(
                    ArabicUtils.formatDuration(audio.duration),
                    style: TextStyle(fontSize: 12.5, color: c.text3),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!track.isLive)
                IconButton(
                  onPressed: ctrl.skipBackward15,
                  icon: const Icon(Icons.replay_10_rounded, size: 30),
                  tooltip: 'رجوع ١٥ ثانية',
                ),
              const SizedBox(width: 14),
              FilledButton(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  ctrl.togglePlayPause();
                },
                style: FilledButton.styleFrom(
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(18),
                ),
                child: audio.isBuffering
                    ? const SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        audio.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        size: 34,
                      ),
              ),
              const SizedBox(width: 14),
              if (!track.isLive)
                IconButton(
                  onPressed: ctrl.skipForward15,
                  icon: const Icon(Icons.forward_10_rounded, size: 30),
                  tooltip: 'تقديم ١٥ ثانية',
                ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              if (!track.isLive)
                PopupMenuButton<double>(
                  initialValue: audio.speed,
                  onSelected: ctrl.setSpeed,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0.75, child: Text('0.75x')),
                    PopupMenuItem(value: 1.0, child: Text('1.0x (عادي)')),
                    PopupMenuItem(value: 1.25, child: Text('1.25x')),
                    PopupMenuItem(value: 1.5, child: Text('1.5x')),
                    PopupMenuItem(value: 2.0, child: Text('2.0x')),
                  ],
                  child: Chip(
                    avatar: Icon(Icons.speed_rounded, size: 17, color: c.primary),
                    label: Text('${audio.speed}x'),
                  ),
                ),
              PopupMenuButton<Duration?>(
                onSelected: ctrl.setSleepTimer,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: null, child: Text('إلغاء مؤقت النوم')),
                  PopupMenuItem(value: Duration(minutes: 15), child: Text('بعد ١٥ دقيقة')),
                  PopupMenuItem(value: Duration(minutes: 30), child: Text('بعد ٣٠ دقيقة')),
                  PopupMenuItem(value: Duration(minutes: 45), child: Text('بعد ٤٥ دقيقة')),
                  PopupMenuItem(value: Duration(minutes: 60), child: Text('بعد ساعة')),
                ],
                child: Chip(
                  avatar: Icon(Icons.bedtime_rounded, size: 17, color: c.primary),
                  label: Text(
                    audio.sleepTimerRemaining != null
                        ? ArabicUtils.formatDuration(audio.sleepTimerRemaining!)
                        : 'مؤقت النوم',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
