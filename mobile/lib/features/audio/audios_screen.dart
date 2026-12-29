import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_colors.dart';
import '../../core/audio/audio_provider.dart';
import '../../core/audio/basaer_audio_handler.dart';
import '../../core/database/app_database.dart';
import '../../core/models/content_models.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../home/home_repository.dart';

class AudiosScreen extends ConsumerStatefulWidget {
  const AudiosScreen({super.key});

  @override
  ConsumerState<AudiosScreen> createState() => _AudiosScreenState();
}

class _AudiosScreenState extends ConsumerState<AudiosScreen> {
  final Map<int, double> _downloadProgress = {};
  Set<int> _downloadedIds = {};

  @override
  void initState() {
    super.initState();
    _loadDownloads();
  }

  Future<void> _loadDownloads() async {
    final rows = await AppDatabase.instance.getAllDownloadedAudios();
    if (!mounted) return;
    setState(() {
      _downloadedIds = rows.map((r) => r['audio_id'] as int).toSet();
    });
  }

  Future<void> _download(ContentItem item) async {
    if (item.src == null || item.src!.isEmpty) return;
    setState(() => _downloadProgress[item.id] = 0.01);
    try {
      await ref.read(audioControllerProvider.notifier).downloadAudio(
            audioId: item.id,
            title: item.title,
            url: item.src!,
            duration: item.duration,
            onProgress: (p) {
              if (mounted) setState(() => _downloadProgress[item.id] = p);
            },
          );
      if (mounted) {
        setState(() {
          _downloadProgress.remove(item.id);
          _downloadedIds.add(item.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم حفظ «${item.title}» للاستماع بدون إنترنت')),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _downloadProgress.remove(item.id));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر تحميل الصوتية، حاول مجددًا')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final audiosAsync = ref.watch(latestAudiosProvider);
    final playerState = ref.watch(audioControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الصوتيات والخطب')),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(latestAudiosProvider);
          await _loadDownloads();
        },
        child: audiosAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: BasaerShimmerList(count: 6),
          ),
          error: (e, _) => BasaerStateView(
            icon: Icons.headphones_rounded,
            title: 'تعذّر تحميل الصوتيات',
            subtitle: e.toString(),
            actionLabel: 'إعادة المحاولة',
            onAction: () => ref.invalidate(latestAudiosProvider),
          ),
          data: (items) {
            if (items.isEmpty) {
              return const BasaerStateView(
                icon: Icons.headphones_rounded,
                title: 'لا توجد صوتيات متاحة حاليًا',
              );
            }

            final queue = items
                .where((a) => a.src != null && a.src!.isNotEmpty)
                .map(
                  (a) => BasaerTrack(
                    id: a.key,
                    title: a.title,
                    subtitle: a.topic?.name ?? 'صوتيات بصائر',
                    url: a.src!,
                    backendAudioId: a.id,
                  ),
                )
                .toList();

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 150),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final item = items[i];
                final isCurrent = playerState.currentTrack?.id == item.key;
                final progress = _downloadProgress[item.id];
                final isDownloaded = _downloadedIds.contains(item.id);

                return ContentCardTile(
                  item: item,
                  onTap: () {
                    if (item.src == null || item.src!.isEmpty) return;
                    if (isCurrent) {
                      ref.read(audioControllerProvider.notifier).togglePlayPause();
                    } else {
                      ref.read(audioControllerProvider.notifier).playTrack(
                            BasaerTrack(
                              id: item.key,
                              title: item.title,
                              subtitle: item.topic?.name ?? 'صوتيات بصائر',
                              url: item.src!,
                              backendAudioId: item.id,
                            ),
                            queue: queue,
                          );
                    }
                  },
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (progress != null)
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 2.5,
                            color: c.primary,
                          ),
                        )
                      else if (isDownloaded)
                        Icon(Icons.offline_pin_rounded, color: c.primary, size: 22)
                      else
                        IconButton(
                          tooltip: 'تحميل للاستماع بدون نت',
                          onPressed: () => _download(item),
                          icon: Icon(Icons.download_for_offline_outlined, color: c.text3),
                        ),
                      Icon(
                        isCurrent && playerState.isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_filled_rounded,
                        color: c.primary,
                        size: 30,
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
