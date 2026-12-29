import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_colors.dart';
import '../../core/models/content_models.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/arabic_utils.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../account/auth_provider.dart';

class AskScreen extends ConsumerStatefulWidget {
  const AskScreen({super.key});

  @override
  ConsumerState<AskScreen> createState() => _AskScreenState();
}

class _AskScreenState extends ConsumerState<AskScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<QuestionItem> _publicQuestions = const [];
  List<QuestionItem> _myQuestions = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = ref.read(apiClientProvider);
    try {
      final pubRes = await api.get('/questions/public');
      final pubList = pubRes is Map && pubRes['data'] is List
          ? pubRes['data'] as List
          : (pubRes is List ? pubRes : const []);
      _publicQuestions = pubList
          .whereType<Map<String, dynamic>>()
          .map(QuestionItem.fromJson)
          .toList();

      if (ref.read(authControllerProvider).isLoggedIn) {
        final myRes = await api.get('/reader/questions');
        final myList = myRes is Map && myRes['questions'] is List
            ? myRes['questions'] as List
            : (myRes is List ? myRes : const []);
        _myQuestions = myList
            .whereType<Map<String, dynamic>>()
            .map(QuestionItem.fromJson)
            .toList();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openAskDialog() async {
    final nameCtrl = TextEditingController(
      text: ref.read(authControllerProvider).reader?.name ?? '',
    );
    final bodyCtrl = TextEditingController();
    bool sending = false;

    await showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'أرسل سؤالك للشيخ محمود الأزهري',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'الاسم (اختياري)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bodyCtrl,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'نص السؤال العلمي أو الفتوى',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: sending
                    ? null
                    : () async {
                        if (bodyCtrl.text.trim().length < 10) return;
                        setModalState(() => sending = true);
                        try {
                          await ref.read(apiClientProvider).post('/questions', data: {
                            'name': nameCtrl.text.trim(),
                            'kind': 'question',
                            'body': bodyCtrl.text.trim(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'تم إرسال سؤالك بنجاح — سيصلك إشعار فور الرد عليه.',
                                ),
                              ),
                            );
                            _load();
                          }
                        } catch (e) {
                          setModalState(() => sending = false);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())),
                            );
                          }
                        }
                      },
                child: Text(sending ? 'جاري الإرسال...' : 'إرسال السؤال'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = ref.watch(authControllerProvider).isLoggedIn;

    return Scaffold(
      appBar: AppBar(
        title: const Text('اسأل الشيخ والفتاوى'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'الفتاوى العامة'),
            Tab(text: 'أسئلتي وردودي'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAskDialog,
        icon: const Icon(Icons.send_rounded),
        label: const Text('أرسل سؤالًا'),
      ),
      body: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 5))
          : TabBarView(
              controller: _tabs,
              children: [
                _buildList(_publicQuestions, 'لا توجد فتاوى عامة منشورة حاليًا.'),
                loggedIn
                    ? _buildList(_myQuestions, 'لم ترسل أي أسئلة بعد.')
                    : const BasaerStateView(
                        icon: Icons.lock_outline_rounded,
                        title: 'سجّل الدخول لمتابعة أسئلتك',
                        subtitle:
                            'عند تسجيل الدخول سيصلك إشعار Firebase فوري بمجرد ردّ الشيخ على سؤالك.',
                      ),
              ],
            ),
    );
  }

  Widget _buildList(List<QuestionItem> list, String emptyMsg) {
    final c = context.colors;
    if (list.isEmpty) {
      return BasaerStateView(
        icon: Icons.question_answer_outlined,
        title: emptyMsg,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final q = list[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (q.topicName != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.primarySoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            q.topicName!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.primary,
                            ),
                          ),
                        ),
                      const Spacer(),
                      if (q.isUnreadReply)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.primary,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'رد جديد',
                            style: TextStyle(
                              color: c.onPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      else if (q.createdAt != null)
                        Text(
                          ArabicUtils.formatDateShort(q.createdAt),
                          style: TextStyle(fontSize: 11.5, color: c.text3),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    q.body,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.text,
                      height: 1.55,
                    ),
                  ),
                  if (q.answer != null && q.answer!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'إجابة الشيخ:',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: c.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            q.answer!,
                            style: TextStyle(
                              fontSize: 14.5,
                              color: c.text2,
                              height: 1.7,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
