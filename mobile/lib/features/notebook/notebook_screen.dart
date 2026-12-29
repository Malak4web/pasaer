import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_colors.dart';
import '../../core/database/app_database.dart';
import '../../core/models/content_models.dart';
import '../../core/network/api_client.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../../core/widgets/quote_card_sheet.dart';
import '../account/auth_provider.dart';

/// دفتر طالب العلم (يعمل أوفلاين ويتزامن تلقائيًا مع MySQL عبر Laravel API)
class NotebookScreen extends ConsumerStatefulWidget {
  const NotebookScreen({super.key});

  @override
  ConsumerState<NotebookScreen> createState() => _NotebookScreenState();
}

class _NotebookScreenState extends ConsumerState<NotebookScreen> {
  List<StudyNoteModel> _notes = const [];
  bool _loading = true;
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _loadAndSync();
  }

  Future<void> _loadAndSync() async {
    final local = await AppDatabase.instance.getAllNotes();
    if (mounted) {
      setState(() {
        _notes = local;
        _loading = false;
      });
    }
    if (ref.read(authControllerProvider).isLoggedIn) {
      await _syncWithServer();
    }
  }

  Future<void> _syncWithServer() async {
    setState(() => _syncing = true);
    try {
      final api = ref.read(apiClientProvider);
      final local = await AppDatabase.instance.getAllNotes();
      final res = await api.post(
        '/reader/notes/bulk',
        data: {'notes': local.map((n) => n.toApiJson()).toList()},
      );
      if (res is Map<String, dynamic> && res['notes'] is List) {
        for (final item in (res['notes'] as List).whereType<Map<String, dynamic>>()) {
          await AppDatabase.instance
              .upsertNote(StudyNoteModel.fromJson(item, synced: true));
        }
      }
      final updated = await AppDatabase.instance.getAllNotes();
      if (mounted) setState(() => _notes = updated);
    } catch (_) {
      // في حال عدم توفر الإنترنت تبقى الملاحظات محفوظة محليًا بأمان
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _openEditor([StudyNoteModel? existing]) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final bodyCtrl = TextEditingController(text: existing?.body ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (ctx) => Padding(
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
            Text(
              existing == null ? 'فائدة جديدة' : 'تعديل الفائدة',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'عنوان الفائدة'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: bodyCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'نص الفائدة أو الملاحظة',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (saved == true && bodyCtrl.text.trim().isNotEmpty) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final note = StudyNoteModel(
        clientId: existing?.clientId ?? 'note_$now',
        title: titleCtrl.text.trim().isEmpty ? 'فائدة علمية' : titleCtrl.text.trim(),
        body: bodyCtrl.text.trim(),
        sourceType: existing?.sourceType,
        sourceRef: existing?.sourceRef,
        updatedAtMs: now,
        synced: false,
      );
      await AppDatabase.instance.upsertNote(note);
      if (ref.read(authControllerProvider).isLoggedIn) {
        try {
          await ref
              .read(apiClientProvider)
              .put('/reader/notes/${note.clientId}', data: note.toApiJson());
          await AppDatabase.instance.upsertNote(
            StudyNoteModel(
              clientId: note.clientId,
              title: note.title,
              body: note.body,
              sourceType: note.sourceType,
              sourceRef: note.sourceRef,
              updatedAtMs: note.updatedAtMs,
              synced: true,
            ),
          );
        } catch (_) {}
      }
      final refreshed = await AppDatabase.instance.getAllNotes();
      if (mounted) setState(() => _notes = refreshed);
    }
  }

  Future<void> _deleteNote(StudyNoteModel note) async {
    await AppDatabase.instance.deleteNote(note.clientId);
    if (ref.read(authControllerProvider).isLoggedIn) {
      try {
        await ref.read(apiClientProvider).delete('/reader/notes/${note.clientId}');
      } catch (_) {}
    }
    final refreshed = await AppDatabase.instance.getAllNotes();
    if (mounted) setState(() => _notes = refreshed);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loggedIn = ref.watch(authControllerProvider).isLoggedIn;

    return Scaffold(
      appBar: AppBar(
        title: const Text('دفتر طالب العلم'),
        actions: [
          if (loggedIn)
            IconButton(
              tooltip: 'مزامنة مع السحابة (MySQL)',
              onPressed: _syncing ? null : _syncWithServer,
              icon: _syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.cloud_sync_rounded),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('فائدة جديدة'),
      ),
      body: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 4))
          : _notes.isEmpty
              ? const BasaerStateView(
                  icon: Icons.edit_note_rounded,
                  title: 'دفترك فارغ حاليًا',
                  subtitle:
                      'دوّن فوائدك العلمية أو احفظ أي آية أو فقرة من الدروس والكتب لتظهر هنا.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                  itemCount: _notes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    final n = _notes[i];
                    return Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _openEditor(n),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      n.title,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: c.text,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    n.synced
                                        ? Icons.cloud_done_outlined
                                        : Icons.cloud_off_outlined,
                                    size: 18,
                                    color: n.synced ? c.primary : c.text3,
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.image_outlined, size: 19),
                                    onPressed: () => QuoteCardSheet.show(
                                      context,
                                      quote: n.body,
                                      reference: n.title,
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.delete_outline_rounded, size: 19),
                                    onPressed: () => _deleteNote(n),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                n.body,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: c.text2,
                                  height: 1.65,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
