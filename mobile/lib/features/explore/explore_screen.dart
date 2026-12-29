import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/theme_provider.dart';

class ExploreScreen extends ConsumerWidget {
  const ExploreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final themeMode = ref.watch(themeControllerProvider);

    final cards = [
      (
        title: 'المكتبة الأزهرية والتراثية',
        subtitle: 'تصفّح وابحث في أمهات الكتب',
        icon: Icons.local_library_rounded,
        route: '/books',
        bg: c.primarySoft,
        fg: c.primary,
      ),
      (
        title: 'أدوات المسلم والإذاعة',
        subtitle: 'المواقيت، القبلة، الأذكار، السبحة، الزكاة',
        icon: Icons.mosque_rounded,
        route: '/tools',
        bg: c.sand,
        fg: c.sandText,
      ),
      (
        title: 'الدروس والسلاسل',
        subtitle: 'منهج علمي مرتب في العقيدة والفقه والتزكية',
        icon: Icons.collections_bookmark_rounded,
        route: '/lessons',
        bg: c.lessonBg,
        fg: c.lessonText,
      ),
      (
        title: 'المنشورات والفوائد',
        subtitle: 'خواطر إيمانية وفوائد علمية متجددة',
        icon: Icons.article_rounded,
        route: '/posts',
        bg: c.postBg,
        fg: c.postText,
      ),
      (
        title: 'اسأل الشيخ والفتاوى',
        subtitle: 'أرسل استفسارك وتصفح الأرشيف المجاب',
        icon: Icons.question_answer_rounded,
        route: '/ask',
        bg: c.primarySoft,
        fg: c.primary,
      ),
      (
        title: 'دفتر طالب العلم',
        subtitle: 'فوائدك وملاحظاتك متزامنة سحابيًا مع حسابك',
        icon: Icons.edit_note_rounded,
        route: '/notebook',
        bg: c.sand,
        fg: c.sandText,
      ),
      (
        title: 'محفوظاتي ومكتبتي',
        subtitle: 'كل ما حفظته للرجوع السريع',
        icon: Icons.bookmarks_rounded,
        route: '/saved',
        bg: c.lessonBg,
        fg: c.lessonText,
      ),
      (
        title: 'حسابي الشخصي',
        subtitle: 'الملف الشخصي، الورد اليومي، والجلسات',
        icon: Icons.person_rounded,
        route: '/account',
        bg: c.postBg,
        fg: c.postText,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('استكشف بصائر'),
        actions: [
          IconButton(
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 200),
        children: [
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cards.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.08,
            ),
            itemBuilder: (_, i) {
              final item = cards[i];
              return Material(
                color: c.card,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => context.push(item.route),
                  child: Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: item.bg,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(item.icon, color: item.fg, size: 22),
                        ),
                        const Spacer(),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: c.text3, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مظهر التطبيق والقراءة',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<BasaerThemeMode>(
                  segments: const [
                    ButtonSegment(
                      value: BasaerThemeMode.light,
                      label: Text('نهاري'),
                      icon: Icon(Icons.light_mode_rounded, size: 17),
                    ),
                    ButtonSegment(
                      value: BasaerThemeMode.sepia,
                      label: Text('ورقي'),
                      icon: Icon(Icons.menu_book_outlined, size: 17),
                    ),
                    ButtonSegment(
                      value: BasaerThemeMode.dark,
                      label: Text('ليلي'),
                      icon: Icon(Icons.dark_mode_rounded, size: 17),
                    ),
                  ],
                  selected: {themeMode},
                  onSelectionChanged: (v) =>
                      ref.read(themeControllerProvider.notifier).setMode(v.first),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
