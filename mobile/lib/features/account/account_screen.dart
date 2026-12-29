import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_colors.dart';
import '../../core/database/app_database.dart';
import '../../core/models/content_models.dart';
import '../../core/utils/arabic_utils.dart';
import '../../core/widgets/basaer_widgets.dart';
import 'auth_provider.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _isRegister = false;
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _cityCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = ref.read(authControllerProvider.notifier);
    final ok = _isRegister
        ? await auth.register(
            name: _nameCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            password: _passwordCtrl.text,
            city: _cityCtrl.text.trim(),
          )
        : await auth.login(
            phone: _phoneCtrl.text.trim(),
            password: _passwordCtrl.text,
          );
    if (ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أهلًا بك في حسابك على بصائر')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = ref.watch(authControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('حسابي الشخصي')),
      body: auth.isLoggedIn
          ? ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: c.primarySoft,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: c.primary,
                        child: Text(
                          auth.reader!.name.isNotEmpty ? auth.reader!.name[0] : 'ب',
                          style: TextStyle(
                            color: c.onPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.reader!.name,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: c.text,
                              ),
                            ),
                            Text(
                              auth.reader!.phone,
                              style: TextStyle(color: c.text2, fontSize: 13.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    _StatBox(
                      label: 'الورد اليومي',
                      value:
                          '${ArabicUtils.toArabicDigits(auth.reader!.dailyQuranGoal)} صفحات',
                    ),
                    const SizedBox(width: 10),
                    _StatBox(
                      label: 'أسئلتي',
                      value: ArabicUtils.toArabicDigits(auth.reader!.questionsCount),
                    ),
                    const SizedBox(width: 10),
                    _StatBox(
                      label: 'ردود جديدة',
                      value: ArabicUtils.toArabicDigits(auth.reader!.unreadRepliesCount),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: Icon(Icons.edit_note_rounded, color: c.primary),
                        title: const Text('دفتر طالب العلم السحابي'),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: () => context.push('/notebook'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: Icon(Icons.question_answer_rounded, color: c.primary),
                        title: const Text('أسئلتي وردود الشيخ'),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: () => context.push('/ask'),
                      ),
                      const Divider(),
                      ListTile(
                        leading: Icon(Icons.bookmarks_rounded, color: c.primary),
                        title: const Text('محفوظاتي'),
                        trailing: const Icon(Icons.chevron_left_rounded),
                        onTap: () => context.push('/saved'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: () => ref.read(authControllerProvider.notifier).logout(),
                  icon: Icon(Icons.logout_rounded, color: c.dangerText),
                  label: Text('تسجيل الخروج', style: TextStyle(color: c.dangerText)),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('حذف الحساب نهائيًا'),
                        content: const Text(
                          'سيتم حذف حسابك وملاحظاتك السحابية وجلساتك من بصائر نهائيًا ولا يمكن التراجع. هل أنت متأكد؟',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('إلغاء'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: c.dangerText),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('حذف الحساب'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      try {
                        await ref.read(authControllerProvider.notifier).deleteAccount();
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString())),
                          );
                        }
                      }
                    }
                  },
                  icon: Icon(Icons.delete_forever_outlined, color: c.text3, size: 19),
                  label: Text('حذف الحساب نهائيًا', style: TextStyle(color: c.text3)),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  _isRegister ? 'إنشاء حساب قارئ جديد' : 'تسجيل الدخول إلى بصائر',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'زامن دفتر طالب العلم وتلقَّ إشعارًا فوريًا عند ردّ الشيخ على أسئلتك.',
                  style: TextStyle(color: c.text2, fontSize: 13.5),
                ),
                const SizedBox(height: 20),
                if (_isRegister) ...[
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'الاسم الكامل',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم الهاتف',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                if (_isRegister) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _cityCtrl,
                    decoration: const InputDecoration(
                      labelText: 'المدينة (اختياري)',
                      prefixIcon: Icon(Icons.location_city_outlined),
                    ),
                  ),
                ],
                if (auth.error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.dangerBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(auth.error!, style: TextStyle(color: c.dangerText)),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: auth.loading ? null : _submit,
                  child: auth.loading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isRegister ? 'إنشاء الحساب' : 'دخول'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => setState(() => _isRegister = !_isRegister),
                  child: Text(
                    _isRegister
                        ? 'لديك حساب بالفعل؟ سجّل الدخول'
                        : 'ليس لديك حساب؟ أنشئ حسابًا جديدًا',
                  ),
                ),
              ],
            ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;
  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: c.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: c.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 11.5, color: c.text3)),
          ],
        ),
      ),
    );
  }
}

class SavedScreen extends StatefulWidget {
  const SavedScreen({super.key});

  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  List<ContentItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await AppDatabase.instance.getSavedItems();
    if (mounted) {
      setState(() {
        _items = list;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('محفوظاتي')),
      body: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 4))
          : _items.isEmpty
              ? const BasaerStateView(
                  icon: Icons.bookmarks_outlined,
                  title: 'لا توجد محفوظات بعد',
                  subtitle: 'احفظ أي درس أو مرئي أو منشور للرجوع إليه سريعًا.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final item = _items[i];
                    return ContentCardTile(
                      item: item,
                      onTap: () {
                        if (item.type == 'video') {
                          context.push('/video/${item.id}', extra: item);
                        } else {
                          context.push('/read/${item.type}/${item.id}', extra: item);
                        }
                      },
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          await AppDatabase.instance.toggleSaved(item);
                          _load();
                        },
                      ),
                    );
                  },
                ),
    );
  }
}
