import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/models/content_models.dart';
import '../../core/network/api_client.dart';

class ContentRepository {
  final ApiClient _api;
  ContentRepository(this._api);

  Future<SiteInfo> fetchSite() async {
    final data = await _api.get('/site');
    return SiteInfo.fromJson(data as Map<String, dynamic>);
  }

  Future<HomePayload> fetchHome() async {
    try {
      final data = await _api.get('/home');
      return HomePayload.fromJson(data as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.statusCode == 0) return _previewHome;
      rethrow;
    }
  }

  Future<List<ContentItem>> fetchFeed({
    String? topic,
    String? type,
    int page = 1,
  }) async {
    final data = await _api.get('/feed', query: {
      'topic': topic,
      'type': type,
      'page': page,
    });
    return _extractItems(data);
  }

  Future<List<ContentItem>> fetchVideos({String? sort, int page = 1}) async {
    try {
      final data = await _api.get('/videos', query: {'sort': sort, 'page': page});
      return _extractItems(data);
    } on ApiException catch (e) {
      if (e.statusCode == 0) return _previewVideos;
      rethrow;
    }
  }

  Future<ContentItem> fetchVideoDetail(int id) async {
    final data = await _api.get('/videos/$id');
    final map = data is Map<String, dynamic> && data['item'] is Map<String, dynamic>
        ? data['item'] as Map<String, dynamic>
        : data as Map<String, dynamic>;
    return ContentItem.fromJson(map);
  }

  Future<List<ContentItem>> fetchAudios({int page = 1}) async {
    try {
      final data = await _api.get('/audios', query: {'page': page});
      return _extractItems(data);
    } on ApiException catch (e) {
      if (e.statusCode == 0) return _previewAudios;
      rethrow;
    }
  }

  Future<List<ContentItem>> fetchLessons({int page = 1}) async {
    try {
      final data = await _api.get('/lessons', query: {'page': page});
      return _extractItems(data);
    } on ApiException catch (e) {
      if (e.statusCode == 0) return _previewLessons;
      rethrow;
    }
  }

  Future<List<ContentItem>> fetchPosts({int page = 1}) async {
    try {
      final data = await _api.get('/posts', query: {'page': page});
      return _extractItems(data);
    } on ApiException catch (e) {
      if (e.statusCode == 0) return _previewPosts;
      rethrow;
    }
  }

  Future<ContentItem> fetchArticleDetail(String kind, int id) async {
    try {
      final endpoint = kind == 'lesson' ? '/lessons/$id' : '/posts/$id';
      final data = await _api.get(endpoint);
      final map = data is Map<String, dynamic> && data['item'] is Map<String, dynamic>
          ? data['item'] as Map<String, dynamic>
          : (data is Map<String, dynamic> && data['data'] is Map<String, dynamic>
              ? data['data'] as Map<String, dynamic>
              : data as Map<String, dynamic>);
      return ContentItem.fromJson(map);
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        return kind == 'lesson' ? _previewLessons.first : _previewPosts.first;
      }
      rethrow;
    }
  }

  Future<List<SeriesModel>> fetchSeriesList() async {
    try {
      final data = await _api.get('/series');
      final list = data is List
          ? data
          : (data is Map && data['data'] is List
              ? data['data'] as List
              : (data is Map && data['items'] is List ? data['items'] as List : const []));
      return list.whereType<Map<String, dynamic>>().map(SeriesModel.fromJson).toList();
    } on ApiException catch (e) {
      if (e.statusCode == 0) return _previewSeries;
      rethrow;
    }
  }

  Future<(SeriesModel, List<ContentItem>)> fetchSeriesDetail(int id) async {
    final data = await _api.get('/series/$id') as Map<String, dynamic>;
    final seriesJson = data['series'] is Map<String, dynamic>
        ? data['series'] as Map<String, dynamic>
        : data;
    final items = _extractItems(data['items'] ?? data['data'] ?? const []);
    return (SeriesModel.fromJson(seriesJson), items);
  }

  Future<List<ContentItem>> search(String query) async {
    final data = await _api.get('/search', query: {'q': query});
    if (data is Map<String, dynamic>) {
      if (data['items'] is List) return _extractItems(data['items']);
      if (data['results'] is List) return _extractItems(data['results']);
      // بعض استجابات البحث تجمع النتائج حسب النوع
      final merged = <ContentItem>[];
      for (final k in ['videos', 'audios', 'lessons', 'posts']) {
        if (data[k] is List) merged.addAll(_extractItems(data[k]));
      }
      if (merged.isNotEmpty) return merged;
    }
    return _extractItems(data);
  }

  List<ContentItem> _extractItems(dynamic data) {
    final raw = data is List
        ? data
        : (data is Map && data['data'] is List
            ? data['data'] as List
            : (data is Map && data['items'] is List ? data['items'] as List : const []));
    return raw.whereType<Map<String, dynamic>>().map(ContentItem.fromJson).toList();
  }

  // ---- محتوى معاينة أوفلاين (يظهر فقط عند عدم تشغيل السيرفر المحلي) ----
  static const _topicTazkiyah = TopicModel(slug: 'tazkiyah', name: 'التزكية والرقائق');
  static const _topicAqidah = TopicModel(slug: 'aqidah', name: 'العقيدة');
  static const _topicFiqh = TopicModel(slug: 'fiqh', name: 'الفقه الأزهري');

  static const List<ContentItem> _previewVideos = [
    ContentItem(
      id: 1,
      type: 'video',
      key: 'video-1',
      title: 'مفاتح الخشوع في الصلاة — خطبة الجمعة',
      date: '2026-12-20T12:00:00Z',
      topic: _topicTazkiyah,
      duration: 1840,
      description: 'خطبة علمية تربوية في أسباب حضور القلب والخشوع في الصلاة.',
    ),
    ContentItem(
      id: 2,
      type: 'video',
      key: 'video-2',
      title: 'مدخل إلى أصول العقيدة الأشعرية على منهج الأزهر الشريف',
      date: '2026-12-15T12:00:00Z',
      topic: _topicAqidah,
      duration: 2410,
    ),
  ];

  static const List<ContentItem> _previewAudios = [
    ContentItem(
      id: 1,
      type: 'audio',
      key: 'audio-1',
      title: 'تلاوة خاشعة — سورة الفاتحة (معاينة صوتية)',
      date: '2026-12-22T12:00:00Z',
      topic: _topicTazkiyah,
      src: 'https://server13.mp3quran.net/husr/001.mp3',
      duration: 52,
    ),
    ContentItem(
      id: 2,
      type: 'audio',
      key: 'audio-2',
      title: 'سورة الإخلاص — الشيخ محمود خليل الحصري',
      date: '2026-12-18T12:00:00Z',
      topic: _topicAqidah,
      src: 'https://server13.mp3quran.net/husr/112.mp3',
      duration: 24,
    ),
  ];

  static const List<ContentItem> _previewLessons = [
    ContentItem(
      id: 1,
      type: 'lesson',
      key: 'lesson-1',
      title: 'الدرس الأول: آداب طالب العلم وبناء الملكة الفقهية',
      date: '2026-12-21T12:00:00Z',
      topic: _topicFiqh,
      readMinutes: 6,
      excerpt: 'إن أول ما يُعنى به طالب العلم تصحيح النية وتلقي العلم عن أهله بالتدرج والرفق.',
      body: [
        'إن أول ما يُعنى به طالب العلم تصحيح النية وإخلاص القصد لله تعالى، فإن العلم عبادة قلبية قبل أن يكون محفوظات لسانية.',
        'ومنهج الأزهر الشريف قائم على التدرج من المتون المختصرة إلى الشروح والحواشي، مع مراعاة الخلاف المعتبر وأدب الحوار العلمي.',
      ],
    ),
  ];

  static const List<ContentItem> _previewPosts = [
    ContentItem(
      id: 1,
      type: 'post',
      key: 'post-1',
      title: 'سكينة القلب بذكر الله',
      date: '2026-12-25T12:00:00Z',
      topic: _topicTazkiyah,
      readMinutes: 2,
      excerpt: 'ما انشغل قلبٌ بذكر مولاه إلا هانت عليه شدائد الدنيا، ووجد في صدره سعةً لا تدركها الأسباب.',
      body: [
        'ما انشغل قلبٌ بذكر مولاه إلا هانت عليه شدائد الدنيا، ووجد في صدره سعةً لا تدركها الأسباب.',
        'فاجعل لنفسك وردًا ثابتًا من القرآن والأذكار، تحفظ به قلبك وتستنير به بصيرتك.',
      ],
    ),
  ];

  static const List<SeriesModel> _previewSeries = [
    SeriesModel(
      id: 1,
      title: 'شرح متن أبي شجاع في الفقه الشافعي',
      description: 'سلسلة منهجية ميسرة في العبادات والمعاملات.',
      kind: 'lesson',
      topic: _topicFiqh,
      count: 14,
    ),
    SeriesModel(
      id: 2,
      title: 'مجالس تزكية النفوس من الحكم العطائية',
      description: 'وقفات إيمانية وتربوية في تهذيب القلوب.',
      kind: 'audio',
      topic: _topicTazkiyah,
      count: 10,
    ),
  ];

  static const List<LibraryBook> _previewBooks = [
    LibraryBook(
      id: 1,
      title: 'متن الغاية والتقريب (أبي شجاع)',
      author: 'القاضي أبو شجاع الأصفهاني',
      categorySlug: 'shafii',
    ),
    LibraryBook(
      id: 2,
      title: 'الحكم العطائية',
      author: 'الإمام ابن عطاء الله السكندري',
      categorySlug: 'tazkiyah',
    ),
  ];

  static final HomePayload _previewHome = HomePayload(
    featured: _previewVideos.first,
    latestAudio: _previewAudios.first,
    latestAudios: _previewAudios,
    latestVideos: _previewVideos,
    latestPosts: _previewPosts,
    dailyQuote: _previewPosts.first,
    featuredBooks: _previewBooks,
    series: _previewSeries,
    counts: const {'videos': 2, 'audios': 2, 'posts': 1, 'books': 2},
  );
}

final contentRepositoryProvider = Provider<ContentRepository>((ref) {
  return ContentRepository(ref.watch(apiClientProvider));
});

final siteInfoProvider = FutureProvider<SiteInfo>((ref) {
  return ref.watch(contentRepositoryProvider).fetchSite();
});

final homePayloadProvider = FutureProvider<HomePayload>((ref) {
  return ref.watch(contentRepositoryProvider).fetchHome();
});

final latestVideosProvider = FutureProvider.family<List<ContentItem>, String?>((ref, sort) {
  return ref.watch(contentRepositoryProvider).fetchVideos(sort: sort);
});

final latestAudiosProvider = FutureProvider<List<ContentItem>>((ref) {
  return ref.watch(contentRepositoryProvider).fetchAudios();
});

final latestLessonsProvider = FutureProvider<List<ContentItem>>((ref) {
  return ref.watch(contentRepositoryProvider).fetchLessons();
});

final latestPostsProvider = FutureProvider<List<ContentItem>>((ref) {
  return ref.watch(contentRepositoryProvider).fetchPosts();
});

final seriesListProvider = FutureProvider<List<SeriesModel>>((ref) {
  return ref.watch(contentRepositoryProvider).fetchSeriesList();
});
