import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/theme_provider.dart';
import '../../core/audio/audio_provider.dart';
import '../../core/audio/basaer_audio_handler.dart';
import '../../core/models/content_models.dart';
import '../../core/utils/arabic_utils.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../../core/widgets/quote_card_sheet.dart';
import 'home_repository.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final homeAsync = ref.watch(homePayloadProvider);
    final themeMode = ref.watch(themeControllerProvider);

    return Scaffold(
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(homePayloadProvider);
          ref.invalidate(siteInfoProvider);
          await ref.read(homePayloadProvider.future);
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              floating: true,
              snap: true,
              backgroundColor: c.bg,
              title: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c.primary,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.auto_stories_rounded, color: c.onPrimary, size: 19),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'بصائر',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: c.text,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        'الشيخ محمود الأزهري',
                        style: TextStyle(fontSize: 11, color: c.text3),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'البحث الشامل',
                  onPressed: () => context.push('/search'),
                  icon: Icon(Icons.search_rounded, color: c.text),
                ),
                IconButton(
                  tooltip: 'تبديل الوضع (نهاري / ورقي / ليلي)',
                  onPressed: () => ref.read(themeControllerProvider.notifier).cycle(),
                  icon: Icon(
                    switch (themeMode) {
                      BasaerThemeMode.light => Icons.light_mode_rounded,
                      BasaerThemeMode.sepia => Icons.menu_book_outlined,
                      BasaerThemeMode.dark => Icons.dark_mode_rounded,
                    },
                    color: c.primary,
                  ),
                ),
                IconButton(
                  tooltip: 'حسابي',
                  onPressed: () => context.push('/account'),
                  icon: Icon(Icons.person_outline_rounded, color: c.text),
                ),
                const SizedBox(width: 4),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 150),
              sliver: homeAsync.when(
                loading: () => const SliverToBoxAdapter(child: BasaerShimmerList(count: 6)),
                error: (err, _) => SliverFillRemaining(
                  child: BasaerStateView(
                    icon: Icons.wifi_off_rounded,
                    title: 'تعذّر تحميل الرئيسية',
                    subtitle: err.toString(),
                    actionLabel: 'إعادة المحاولة',
                    onAction: () => ref.invalidate(homePayloadProvider),
                  ),
                ),
                data: (home) => SliverList(
                  delegate: SliverChildListDelegate([
                    // اختصارات سريعة
                    _QuickActionsBar(),
                    const SizedBox(height: 18),

                    // المقطع المميز
                    if (home.featured != null) ...[
                      _FeaturedVideoHero(video: home.featured!),
                      const SizedBox(height: 20),
                    ],

                    // فائدة اليوم
                    if (home.dailyQuote != null) ...[
                      _DailyQuoteCard(post: home.dailyQuote!),
                      const SizedBox(height: 20),
                    ],

                    // أحدث صوتية
                    if (home.latestAudio != null) ...[
                      SectionHeader(
                        title: 'أحدث صوتية',
                        actionLabel: 'كل الصوتيات',
                        onAction: () => context.go('/audios'),
                      ),
                      const SizedBox(height: 10),
                      _LatestAudioBanner(
                        audio: home.latestAudio!,
                        queue: home.latestAudios,
                      ),
                      const SizedBox(height: 22),
                    ],

                    // السلاسل العلمية المختارة
                    if (home.series.isNotEmpty) ...[
                      SectionHeader(
                        title: 'السلاسل العلمية',
                        actionLabel: 'عرض الكل',
                        onAction: () => context.push('/lessons'),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 136,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: home.series.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (_, i) {
                            final s = home.series[i];
                            return _SeriesHorizontalCard(series: s);
                          },
                        ),
                      ),
                      const SizedBox(height: 22),
                    ],

                    // مختارات المكتبة الأزهرية
                    if (home.featuredBooks.isNotEmpty) ...[
                      SectionHeader(
                        title: 'المكتبة الأزهرية والتراثية',
                        actionLabel: 'تصفّح المكتبة',
                        onAction: () => context.push('/books'),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 146,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: home.featuredBooks.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (_, i) {
                            final book = home.featuredBooks[i];
                            return _BookQuickCard(book: book);
                          },
                        ),
                      ),
                      const SizedBox(height: 22),
                    ],

                    // أحدث المرئيات
                    if (home.latestVideos.isNotEmpty) ...[
                      SectionHeader(
                        title: 'أحدث المرئيات',
                        actionLabel: 'المزيد',
                        onAction: () => context.go('/videos'),
                      ),
                      const SizedBox(height: 10),
                      ...home.latestVideos.map(
                        (v) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ContentCardTile(
                            item: v,
                            onTap: () => context.push('/video/${v.id}', extra: v),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // أحدث المنشورات
                    if (home.latestPosts.isNotEmpty) ...[
                      SectionHeader(
                        title: 'خواطر ومنشورات',
                        actionLabel: 'كل المنشورات',
                        onAction: () => context.push('/posts'),
                      ),
                      const SizedBox(height: 10),
                      ...home.latestPosts.map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: ContentCardTile(
                            item: p,
                            onTap: () => context.push('/read/post/${p.id}', extra: p),
                          ),
                        ),
                      ),
                    ],
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = [
      (label: 'المكتبة', icon: Icons.local_library_rounded, route: '/books', bg: c.primarySoft, fg: c.primary),
      (label: 'أدوات المسلم', icon: Icons.mosque_rounded, route: '/tools', bg: c.sand, fg: c.sandText),
      (label: 'اسأل الشيخ', icon: Icons.question_answer_rounded, route: '/ask', bg: c.lessonBg, fg: c.lessonText),
      (label: 'دفتري', icon: Icons.edit_note_rounded, route: '/notebook', bg: c.postBg, fg: c.postText),
    ];

    return Row(
      children: items.map((item) {
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              onTap: () => context.push(item.route),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: item.bg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(item.icon, color: item.fg, size: 20),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _FeaturedVideoHero extends StatelessWidget {
  final ContentItem video;
  const _FeaturedVideoHero({required this.video});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: () => context.push('/video/${video.id}', extra: video),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: AspectRatio(
          aspectRatio: 16 / 9.5,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (video.youtubeThumb != null)
                CachedNetworkImage(
                  imageUrl: video.youtubeThumb!,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: c.surface),
                  errorWidget: (_, __, ___) => Container(color: c.primary),
                )
              else
                Container(color: c.primary),
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x22000000), Color(0xD90E1B16)],
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'المقطع المميز',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            video.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                            ),
                          ),
                          if (video.duration != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                ArabicUtils.formatSeconds(video.duration),
                                style: const TextStyle(
                                  color: Color(0xFFD8E6E0),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.play_arrow_rounded, color: c.primary, size: 30),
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

class _DailyQuoteCard extends StatelessWidget {
  final ContentItem post;
  const _DailyQuoteCard({required this.post});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final quote = post.excerpt?.isNotEmpty == true ? post.excerpt! : post.title;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.sand,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.sandText.withValues(alpha: 0.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, color: c.sandText, size: 18),
              const SizedBox(width: 6),
              Text(
                'فائدة اليوم',
                style: TextStyle(
                  color: c.sandText,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'مشاركة كبطاقة مصورة',
                onPressed: () => QuoteCardSheet.show(
                  context,
                  quote: quote,
                  reference: post.title,
                ),
                icon: Icon(Icons.share_rounded, size: 19, color: c.sandText),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            quote,
            style: AppTheme.readingStyle(
              context,
              fontSize: 18.5,
              height: 1.75,
              color: c.text,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => context.push('/read/post/${post.id}', extra: post),
            child: Text(
              'اقرأ المنشور كاملًا ←',
              style: TextStyle(
                color: c.sandText,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestAudioBanner extends ConsumerWidget {
  final ContentItem audio;
  final List<ContentItem> queue;

  const _LatestAudioBanner({required this.audio, required this.queue});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Material(
      color: c.primary,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          if (audio.src == null || audio.src!.isEmpty) return;
          final tracks = queue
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
          ref.read(audioControllerProvider.notifier).playTrack(
                BasaerTrack(
                  id: audio.key,
                  title: audio.title,
                  subtitle: audio.topic?.name ?? 'صوتيات بصائر',
                  url: audio.src!,
                  backendAudioId: audio.id,
                ),
                queue: tracks,
              );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      audio.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (audio.duration != null) ArabicUtils.formatSeconds(audio.duration),
                        if (audio.topic != null) audio.topic!.name,
                      ].join(' · '),
                      style: const TextStyle(color: Color(0xFFD6ECE3), fontSize: 12.5),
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

class _SeriesHorizontalCard extends StatelessWidget {
  final SeriesModel series;
  const _SeriesHorizontalCard({required this.series});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: () => context.push('/series/${series.id}', extra: series),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${ArabicUtils.toArabicDigits(series.count)} حلقات',
                    style: TextStyle(
                      color: c.primary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              series.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: c.text,
                height: 1.35,
              ),
            ),
            const Spacer(),
            if (series.topic != null)
              Text(
                series.topic!.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: c.text3),
              ),
          ],
        ),
      ),
    );
  }
}

class _BookQuickCard extends StatelessWidget {
  final LibraryBook book;
  const _BookQuickCard({required this.book});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: () => context.push('/books/${book.id}', extra: book),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 170,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.menu_book_rounded, color: c.primary, size: 22),
            const SizedBox(height: 8),
            Text(
              book.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: c.text,
                height: 1.35,
              ),
            ),
            const Spacer(),
            Text(
              book.author,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.text3),
            ),
          ],
        ),
      ),
    );
  }
}
