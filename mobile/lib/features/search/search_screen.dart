import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/audio/audio_provider.dart';
import '../../core/audio/basaer_audio_handler.dart';
import '../../core/models/content_models.dart';
import '../../core/widgets/basaer_widgets.dart';
import '../home/home_repository.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<ContentItem> _results = const [];
  bool _loading = false;
  String? _error;

  void _onChanged(String q) {
    _debounce?.cancel();
    final trimmed = q.trim();
    if (trimmed.length < 2) {
      setState(() {
        _results = const [];
        _error = null;
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 380), () => _runSearch(trimmed));
  }

  Future<void> _runSearch(String q) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref.read(contentRepositoryProvider).search(q);
      if (mounted) {
        setState(() {
          _results = list;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: _runSearch,
            decoration: InputDecoration(
              hintText: 'ابحث في المرئيات والصوتيات والدروس والمنشورات...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _ctrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _ctrl.clear();
                        _onChanged('');
                      },
                    )
                  : null,
            ),
          ),
        ),
      ),
      body: _loading
          ? const Padding(padding: EdgeInsets.all(16), child: BasaerShimmerList(count: 5))
          : _error != null
              ? BasaerStateView(
                  icon: Icons.error_outline_rounded,
                  title: 'تعذّر إتمام البحث',
                  subtitle: _error,
                )
              : _ctrl.text.trim().length < 2
                  ? const BasaerStateView(
                      icon: Icons.search_rounded,
                      title: 'البحث العربي الذكي',
                      subtitle:
                          'اكتب كلمتين أو أكثر — يتجاهل التشكيل والهمزات والتاء المربوطة تلقائيًا.',
                    )
                  : _results.isEmpty
                      ? const BasaerStateView(
                          icon: Icons.search_off_rounded,
                          title: 'لا توجد نتائج مطابقة',
                          subtitle: 'جرّب كلمات مفتاحية أخرى أو أقل تحديدًا.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                          itemCount: _results.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 10),
                          itemBuilder: (_, i) {
                            final item = _results[i];
                            return ContentCardTile(
                              item: item,
                              onTap: () {
                                if (item.type == 'video') {
                                  context.push('/video/${item.id}', extra: item);
                                } else if (item.type == 'audio' &&
                                    item.src != null &&
                                    item.src!.isNotEmpty) {
                                  ref.read(audioControllerProvider.notifier).playTrack(
                                        BasaerTrack(
                                          id: item.key,
                                          title: item.title,
                                          subtitle: item.topic?.name ?? 'صوتيات بصائر',
                                          url: item.src!,
                                          backendAudioId: item.id,
                                        ),
                                      );
                                } else {
                                  context.push('/read/${item.type}/${item.id}',
                                      extra: item);
                                }
                              },
                            );
                          },
                        ),
    );
  }
}
