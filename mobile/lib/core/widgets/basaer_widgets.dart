import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../../app/theme/app_colors.dart';
import '../models/content_models.dart';
import '../utils/arabic_utils.dart';

class TypeBadge extends StatelessWidget {
  final String type;
  const TypeBadge({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, fg, label) = switch (type) {
      'video' => (c.videoBg, c.videoText, 'مرئي'),
      'audio' => (c.audioBg, c.audioText, 'صوتي'),
      'lesson' => (c.lessonBg, c.lessonText, 'درس'),
      'post' => (c.postBg, c.postText, 'منشور'),
      _ => (c.surface, c.text2, type),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: c.text,
          ),
        ),
        if (actionLabel != null && onAction != null)
          InkWell(
            onTap: onAction,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Row(
                children: [
                  Text(
                    actionLabel!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_left_rounded, size: 18, color: c.primary),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class BasaerStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const BasaerStateView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: c.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: c.primary),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.text),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, color: c.text2),
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}

class BasaerShimmerList extends StatelessWidget {
  final int count;
  const BasaerShimmerList({super.key, this.count = 5});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Shimmer.fromColors(
      baseColor: c.surface,
      highlightColor: c.card,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          height: 86,
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }
}

class ContentCardTile extends StatelessWidget {
  final ContentItem item;
  final VoidCallback onTap;
  final Widget? trailing;

  const ContentCardTile({
    super.key,
    required this.item,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.card,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              if (item.type == 'video' && item.youtubeThumb != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: CachedNetworkImage(
                    imageUrl: item.youtubeThumb!,
                    width: 84,
                    height: 58,
                    fit: BoxFit.cover,
                    placeholder: (_, __) => Container(color: c.surface),
                    errorWidget: (_, __, ___) => Container(
                      color: c.videoBg,
                      child: Icon(Icons.play_arrow_rounded, color: c.videoText),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ] else ...[
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: switch (item.type) {
                      'audio' => c.audioBg,
                      'lesson' => c.lessonBg,
                      'post' => c.postBg,
                      _ => c.primarySoft,
                    },
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    switch (item.type) {
                      'audio' => Icons.headphones_rounded,
                      'lesson' => Icons.menu_book_rounded,
                      'post' => Icons.article_rounded,
                      _ => Icons.play_circle_fill_rounded,
                    },
                    color: switch (item.type) {
                      'audio' => c.audioText,
                      'lesson' => c.lessonText,
                      'post' => c.postText,
                      _ => c.primary,
                    },
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TypeBadge(type: item.type),
                        if (item.topic != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              item.topic!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: c.text3),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.text,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (item.duration != null && item.duration! > 0)
                          Text(
                            ArabicUtils.formatSeconds(item.duration),
                            style: TextStyle(fontSize: 12, color: c.text3),
                          )
                        else if (item.readMinutes != null && item.readMinutes! > 0)
                          Text(
                            '${ArabicUtils.toArabicDigits(item.readMinutes!)} د قراءة',
                            style: TextStyle(fontSize: 12, color: c.text3),
                          ),
                        if (item.date != null) ...[
                          if ((item.duration ?? 0) > 0 || (item.readMinutes ?? 0) > 0)
                            Text('  ·  ', style: TextStyle(fontSize: 12, color: c.text3)),
                          Text(
                            ArabicUtils.formatDateShort(item.date),
                            style: TextStyle(fontSize: 12, color: c.text3),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
        ),
      ),
    );
  }
}
