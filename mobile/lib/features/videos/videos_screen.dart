import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../../app/theme/app_colors.dart';
import '../../core/config/app_config.dart';
import '../../core/database/app_database.dart';
import '../../core/models/content_models.dart';
import '../../core/utils/arabic_utils.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../home/home_repository.dart';

class VideosScreen extends ConsumerStatefulWidget {
  const VideosScreen({super.key});

  @override
  ConsumerState<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends ConsumerState<VideosScreen> {
  String? _sort;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final videosAsync = ref.watch(latestVideosProvider(_sort));

    return Scaffold(
      appBar: AppBar(
        title: const Text('المرئيات'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'latest', label: Text('الأحدث', style: TextStyle(fontSize: 12))),
                ButtonSegment(value: 'popular', label: Text('الأشهر', style: TextStyle(fontSize: 12))),
              ],
              selected: {_sort ?? 'latest'},
              onSelectionChanged: (v) => setState(() {
                _sort = v.first == 'popular' ? 'popular' : null;
              }),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async => ref.invalidate(latestVideosProvider(_sort)),
        child: videosAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: BasaerShimmerList(count: 5),
          ),
          error: (e, _) => BasaerStateView(
            icon: Icons.ondemand_video_rounded,
            title: 'تعذّر تحميل المرئيات',
            subtitle: e.toString(),
            actionLabel: 'إعادة المحاولة',
            onAction: () => ref.invalidate(latestVideosProvider(_sort)),
          ),
          data: (items) {
            if (items.isEmpty) {
              return const BasaerStateView(
                icon: Icons.ondemand_video_rounded,
                title: 'لا توجد مرئيات حاليًا',
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 150),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (_, i) => _VideoBigCard(video: items[i]),
            );
          },
        ),
      ),
    );
  }
}

class _VideoBigCard extends StatelessWidget {
  final ContentItem video;
  const _VideoBigCard({required this.video});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () => context.push('/video/${video.id}', extra: video),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (video.youtubeThumb != null)
                        CachedNetworkImage(
                          imageUrl: video.youtubeThumb!,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(color: c.surface),
                          errorWidget: (_, __, ___) => Container(color: c.videoBg),
                        ),
                      Center(
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 34,
                          ),
                        ),
                      ),
                      if (video.duration != null && video.duration! > 0)
                        Positioned(
                          bottom: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              ArabicUtils.formatSeconds(video.duration),
                              style: const TextStyle(color: Colors.white, fontSize: 11.5),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (video.topic != null) ...[
                          const TypeBadge(type: 'video'),
                          const SizedBox(width: 8),
                          Text(video.topic!.name, style: TextStyle(fontSize: 12, color: c.text3)),
                        ],
                        const Spacer(),
                        if (video.date != null)
                          Text(
                            ArabicUtils.formatDateShort(video.date),
                            style: TextStyle(fontSize: 12, color: c.text3),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VideoDetailScreen extends ConsumerStatefulWidget {
  final int videoId;
  final ContentItem? initialVideo;

  const VideoDetailScreen({
    super.key,
    required this.videoId,
    this.initialVideo,
  });

  @override
  ConsumerState<VideoDetailScreen> createState() => _VideoDetailScreenState();
}

class _VideoDetailScreenState extends ConsumerState<VideoDetailScreen> {
  ContentItem? _video;
  YoutubePlayerController? _ytController;
  bool _saved = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _video = widget.initialVideo;
    _init();
  }

  Future<void> _init() async {
    if (_video?.youtubeId != null) {
      _setupPlayer(_video!.youtubeId!);
    }
    try {
      final full = await ref.read(contentRepositoryProvider).fetchVideoDetail(widget.videoId);
      if (!mounted) return;
      setState(() {
        _video = full;
        _loading = false;
      });
      if (_ytController == null && full.youtubeId != null) {
        _setupPlayer(full.youtubeId!);
      }
      final saved = await AppDatabase.instance.isSaved(full.key);
      if (mounted) setState(() => _saved = saved);
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setupPlayer(String youtubeId) {
    _ytController = YoutubePlayerController.fromVideoId(
      videoId: youtubeId,
      autoPlay: false,
      params: const YoutubePlayerParams(
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    );
  }

  @override
  void dispose() {
    _ytController?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = _video;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مشاهدة المرئي'),
        actions: [
          if (v != null) ...[
            IconButton(
              onPressed: () async {
                final nowSaved = await AppDatabase.instance.toggleSaved(v);
                if (mounted) setState(() => _saved = nowSaved);
              },
              icon: Icon(
                _saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                color: _saved ? c.primary : c.text,
              ),
            ),
            IconButton(
              onPressed: () => Share.share('${v.title}\n${AppConfig.shareUrl('video', v.id)}'),
              icon: const Icon(Icons.share_rounded),
            ),
          ],
        ],
      ),
      body: v == null && _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 3))
          : v == null
              ? const BasaerStateView(
                  icon: Icons.error_outline_rounded,
                  title: 'تعذّر تحميل تفاصيل الفيديو',
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 60),
                  children: [
                    if (_ytController != null)
                      YoutubePlayer(controller: _ytController!, aspectRatio: 16 / 9),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const TypeBadge(type: 'video'),
                              if (v.topic != null) ...[
                                const SizedBox(width: 8),
                                Text(v.topic!.name, style: TextStyle(color: c.text2, fontSize: 13)),
                              ],
                              const Spacer(),
                              if (v.date != null)
                                Text(
                                  ArabicUtils.formatDateShort(v.date),
                                  style: TextStyle(color: c.text3, fontSize: 12.5),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            v.title,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: c.text,
                              height: 1.4,
                            ),
                          ),
                          if (v.description != null && v.description!.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: c.card,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: c.border),
                              ),
                              child: Text(
                                v.description!,
                                style: TextStyle(
                                  fontSize: 15,
                                  height: 1.8,
                                  color: c.text2,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}
