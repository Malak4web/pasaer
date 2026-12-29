import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';
import '../../app/theme/theme_provider.dart';
import '../../core/config/app_config.dart';
import '../../core/database/app_database.dart';
import '../../core/models/content_models.dart';
import '../../core/utils/arabic_utils.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../../core/widgets/quote_card_sheet.dart';
import '../home/home_repository.dart';

class LessonsScreen extends ConsumerWidget {
  const LessonsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final lessonsAsync = ref.watch(latestLessonsProvider);
    final seriesAsync = ref.watch(seriesListProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('الدروس والسلاسل')),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async {
          ref.invalidate(latestLessonsProvider);
          ref.invalidate(seriesListProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 60),
          children: [
            seriesAsync.when(
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
              data: (series) {
                if (series.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: 'السلاسل العلمية'),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 128,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: series.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) {
                          final s = series[i];
                          return InkWell(
                            onTap: () => context.push('/series/${s.id}', extra: s),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              width: 210,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: c.card,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: c.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${ArabicUtils.toArabicDigits(s.count)} عناصر',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: c.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    s.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: c.text,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (s.topic != null)
                                    Text(
                                      s.topic!.name,
                                      style: TextStyle(fontSize: 12, color: c.text3),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 22),
                  ],
                );
              },
            ),
            const SectionHeader(title: 'الدروس المكتوبة'),
            const SizedBox(height: 10),
            lessonsAsync.when(
              loading: () => const BasaerShimmerList(count: 5),
              error: (e, _) => BasaerStateView(
                icon: Icons.menu_book_rounded,
                title: 'تعذّر تحميل الدروس',
                subtitle: e.toString(),
                actionLabel: 'إعادة المحاولة',
                onAction: () => ref.invalidate(latestLessonsProvider),
              ),
              data: (items) => Column(
                children: items
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ContentCardTile(
                          item: item,
                          onTap: () =>
                              context.push('/read/lesson/${item.id}', extra: item),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PostsScreen extends ConsumerWidget {
  const PostsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final postsAsync = ref.watch(latestPostsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('المنشورات والفوائد')),
      body: RefreshIndicator(
        color: c.primary,
        onRefresh: () async => ref.invalidate(latestPostsProvider),
        child: postsAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: BasaerShimmerList(count: 6),
          ),
          error: (e, _) => BasaerStateView(
            icon: Icons.article_rounded,
            title: 'تعذّر تحميل المنشورات',
            subtitle: e.toString(),
            actionLabel: 'إعادة المحاولة',
            onAction: () => ref.invalidate(latestPostsProvider),
          ),
          data: (items) => ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 60),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) {
              final p = items[i];
              return ContentCardTile(
                item: p,
                onTap: () => context.push('/read/post/${p.id}', extra: p),
              );
            },
          ),
        ),
      ),
    );
  }
}

class SeriesDetailScreen extends ConsumerWidget {
  final int seriesId;
  final SeriesModel? initialSeries;

  const SeriesDetailScreen({
    super.key,
    required this.seriesId,
    this.initialSeries,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text(initialSeries?.title ?? 'السلسلة العلمية')),
      body: FutureBuilder<(SeriesModel, List<ContentItem>)>(
        future: ref.read(contentRepositoryProvider).fetchSeriesDetail(seriesId),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: BasaerShimmerList(count: 5),
            );
          }
          if (snap.hasError || !snap.hasData) {
            return BasaerStateView(
              icon: Icons.collections_bookmark_rounded,
              title: 'تعذّر تحميل السلسلة',
              subtitle: snap.error?.toString(),
            );
          }
          final (series, items) = snap.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 60),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: c.primarySoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      series.title,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: c.text,
                      ),
                    ),
                    if (series.description != null && series.description!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        series.description!,
                        style: TextStyle(fontSize: 14, color: c.text2, height: 1.6),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ContentCardTile(
                    item: item,
                    onTap: () {
                      if (item.type == 'video') {
                        context.push('/video/${item.id}', extra: item);
                      } else if (item.type == 'lesson' || item.type == 'post') {
                        context.push('/read/${item.type}/${item.id}', extra: item);
                      }
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// قارئ الدروس والمنشورات مع وضع القراءة المركّز وتكبير الخط ومشاركة الاقتباس
class ArticleReaderScreen extends ConsumerStatefulWidget {
  final String kind; // lesson | post
  final int id;
  final ContentItem? initialItem;

  const ArticleReaderScreen({
    super.key,
    required this.kind,
    required this.id,
    this.initialItem,
  });

  @override
  ConsumerState<ArticleReaderScreen> createState() => _ArticleReaderScreenState();
}

class _ArticleReaderScreenState extends ConsumerState<ArticleReaderScreen> {
  ContentItem? _item;
  bool _loading = true;
  bool _focusMode = false;
  bool _saved = false;
  double _fontSize = 20;

  @override
  void initState() {
    super.initState();
    _item = widget.initialItem;
    _load();
  }

  Future<void> _load() async {
    try {
      final full = await ref
          .read(contentRepositoryProvider)
          .fetchArticleDetail(widget.kind, widget.id);
      final saved = await AppDatabase.instance.isSaved(full.key);
      if (mounted) {
        setState(() {
          _item = full;
          _saved = saved;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveParagraphToNotebook(String paragraph) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await AppDatabase.instance.upsertNote(
      StudyNoteModel(
        clientId: 'note_$now',
        title: _item?.title ?? 'فائدة علمية',
        body: paragraph,
        sourceType: widget.kind,
        sourceRef: '${widget.kind}:${widget.id}',
        updatedAtMs: now,
        synced: false,
      ),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أُضيفت الفقرة إلى دفتر طالب العلم')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final item = _item;

    return Scaffold(
      appBar: _focusMode
          ? null
          : AppBar(
              title: Text(widget.kind == 'lesson' ? 'قراءة الدرس' : 'قراءة المنشور'),
              actions: [
                IconButton(
                  tooltip: 'تصغير الخط',
                  onPressed: () =>
                      setState(() => _fontSize = (_fontSize - 2).clamp(16, 32)),
                  icon: const Icon(Icons.text_decrease_rounded),
                ),
                IconButton(
                  tooltip: 'تكبير الخط',
                  onPressed: () =>
                      setState(() => _fontSize = (_fontSize + 2).clamp(16, 32)),
                  icon: const Icon(Icons.text_increase_rounded),
                ),
                IconButton(
                  tooltip: 'تبديل الوضع (نهاري / ورقي / ليلي)',
                  onPressed: () => ref.read(themeControllerProvider.notifier).cycle(),
                  icon: const Icon(Icons.palette_outlined),
                ),
                if (item != null)
                  IconButton(
                    tooltip: 'حفظ في المحفوظات',
                    onPressed: () async {
                      final nowSaved = await AppDatabase.instance.toggleSaved(item);
                      if (mounted) setState(() => _saved = nowSaved);
                    },
                    icon: Icon(
                      _saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      color: _saved ? c.primary : c.text,
                    ),
                  ),
              ],
            ),
      body: item == null && _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 4))
          : item == null
              ? const BasaerStateView(
                  icon: Icons.error_outline_rounded,
                  title: 'تعذّر تحميل المحتوى',
                )
              : GestureDetector(
                  onTap: () => setState(() => _focusMode = !_focusMode),
                  child: SafeArea(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 80),
                      children: [
                        Row(
                          children: [
                            TypeBadge(type: item.type),
                            if (item.topic != null) ...[
                              const SizedBox(width: 8),
                              Text(item.topic!.name,
                                  style: TextStyle(color: c.text2, fontSize: 13)),
                            ],
                            const Spacer(),
                            if (item.readMinutes != null)
                              Text(
                                '${ArabicUtils.toArabicDigits(item.readMinutes!)} د قراءة',
                                style: TextStyle(color: c.text3, fontSize: 12.5),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          item.title,
                          style: AppTheme.readingStyle(
                            context,
                            fontSize: _fontSize + 6,
                            height: 1.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (item.date != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            ArabicUtils.formatDateShort(item.date),
                            style: TextStyle(color: c.text3, fontSize: 12.5),
                          ),
                        ],
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Divider(),
                        ),
                        ...item.body.map(
                          (paragraph) => Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onLongPress: () {
                                HapticFeedback.mediumImpact();
                                showModalBottomSheet(
                                  context: context,
                                  builder: (ctx) => SafeArea(
                                    child: Wrap(
                                      children: [
                                        ListTile(
                                          leading: const Icon(Icons.edit_note_rounded),
                                          title: const Text('حفظ في دفتر طالب العلم'),
                                          onTap: () {
                                            Navigator.pop(ctx);
                                            _saveParagraphToNotebook(paragraph);
                                          },
                                        ),
                                        ListTile(
                                          leading: const Icon(Icons.image_outlined),
                                          title: const Text('مشاركة كبطاقة اقتباس مصورة'),
                                          onTap: () {
                                            Navigator.pop(ctx);
                                            QuoteCardSheet.show(
                                              context,
                                              quote: paragraph,
                                              reference: item.title,
                                            );
                                          },
                                        ),
                                        ListTile(
                                          leading: const Icon(Icons.copy_rounded),
                                          title: const Text('نسخ النص'),
                                          onTap: () {
                                            Navigator.pop(ctx);
                                            Clipboard.setData(
                                              ClipboardData(text: paragraph),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              child: Text(
                                paragraph,
                                style: AppTheme.readingStyle(
                                  context,
                                  fontSize: _fontSize,
                                  height: 1.95,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => Share.share(
                            '${item.title}\n${AppConfig.shareUrl(item.type, item.id)}',
                          ),
                          icon: const Icon(Icons.share_rounded),
                          label: const Text('مشاركة الرابط'),
                        ),
                      ],
                    ),
                  ),
                ),
    );
  }
}
