class TopicModel {
  final String slug;
  final String name;
  final String? icon;

  const TopicModel({required this.slug, required this.name, this.icon});

  factory TopicModel.fromJson(Map<String, dynamic> j) => TopicModel(
        slug: (j['slug'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        icon: j['icon']?.toString(),
      );
}

class SeriesRef {
  final int id;
  final String title;

  const SeriesRef({required this.id, required this.title});

  factory SeriesRef.fromJson(Map<String, dynamic> j) => SeriesRef(
        id: (j['id'] as num?)?.toInt() ?? 0,
        title: (j['title'] ?? '').toString(),
      );
}

class SeriesModel {
  final int id;
  final String title;
  final String? description;
  final String kind;
  final TopicModel? topic;
  final int count;

  const SeriesModel({
    required this.id,
    required this.title,
    this.description,
    required this.kind,
    this.topic,
    required this.count,
  });

  factory SeriesModel.fromJson(Map<String, dynamic> j) => SeriesModel(
        id: (j['id'] as num?)?.toInt() ?? 0,
        title: (j['title'] ?? '').toString(),
        description: j['description']?.toString(),
        kind: (j['kind'] ?? 'mixed').toString(),
        topic: j['topic'] is Map<String, dynamic>
            ? TopicModel.fromJson(j['topic'] as Map<String, dynamic>)
            : null,
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}

class ContentItem {
  final int id;
  final String type; // video | audio | lesson | post
  final String key;
  final String title;
  final String? date;
  final TopicModel? topic;
  final SeriesRef? series;
  final int? seriesOrder;
  final String? youtubeId;
  final String? src;
  final int? duration;
  final int? views;
  final String? excerpt;
  final int? readMinutes;
  final String? description;
  final List<String> body;

  const ContentItem({
    required this.id,
    required this.type,
    required this.key,
    required this.title,
    this.date,
    this.topic,
    this.series,
    this.seriesOrder,
    this.youtubeId,
    this.src,
    this.duration,
    this.views,
    this.excerpt,
    this.readMinutes,
    this.description,
    this.body = const [],
  });

  String? get youtubeThumb => youtubeId != null && youtubeId!.isNotEmpty
      ? 'https://i.ytimg.com/vi/$youtubeId/hqdefault.jpg'
      : null;

  String get typeLabel => switch (type) {
        'video' => 'مرئي',
        'audio' => 'صوتي',
        'lesson' => 'درس',
        'post' => 'منشور',
        _ => type,
      };

  factory ContentItem.fromJson(Map<String, dynamic> j) {
    final rawBody = j['body'];
    final bodyList = <String>[];
    if (rawBody is List) {
      for (final p in rawBody) {
        if (p != null && p.toString().trim().isNotEmpty) {
          bodyList.add(p.toString());
        }
      }
    } else if (rawBody is String && rawBody.trim().isNotEmpty) {
      bodyList.addAll(
        rawBody.split(RegExp(r'\n\s*\n')).map((e) => e.trim()).where((e) => e.isNotEmpty),
      );
    }

    return ContentItem(
      id: (j['id'] as num?)?.toInt() ?? 0,
      type: (j['type'] ?? 'post').toString(),
      key: (j['key'] ?? '${j['type']}-${j['id']}').toString(),
      title: (j['title'] ?? '').toString(),
      date: j['date']?.toString(),
      topic: j['topic'] is Map<String, dynamic>
          ? TopicModel.fromJson(j['topic'] as Map<String, dynamic>)
          : null,
      series: j['series'] is Map<String, dynamic>
          ? SeriesRef.fromJson(j['series'] as Map<String, dynamic>)
          : null,
      seriesOrder: (j['seriesOrder'] as num?)?.toInt(),
      youtubeId: j['youtubeId']?.toString(),
      src: j['src']?.toString(),
      duration: (j['duration'] as num?)?.toInt(),
      views: (j['views'] as num?)?.toInt(),
      excerpt: j['excerpt']?.toString(),
      readMinutes: (j['readMinutes'] as num?)?.toInt(),
      description: j['description']?.toString(),
      body: bodyList,
    );
  }

  Map<String, dynamic> toSavedMap() => {
        'id': id,
        'type': type,
        'key': key,
        'title': title,
        'date': date,
        'youtubeId': youtubeId,
        'src': src,
        'duration': duration,
        'excerpt': excerpt,
        'readMinutes': readMinutes,
      };
}

class SiteInfo {
  final String name;
  final String tagline;
  final String speaker;
  final String? youtubeChannelUrl;
  final String verseText;
  final String verseRef;
  final List<TopicModel> topics;

  const SiteInfo({
    required this.name,
    required this.tagline,
    required this.speaker,
    this.youtubeChannelUrl,
    required this.verseText,
    required this.verseRef,
    required this.topics,
  });

  factory SiteInfo.fromJson(Map<String, dynamic> j) {
    final verse = j['verse'] is Map<String, dynamic> ? j['verse'] as Map<String, dynamic> : {};
    final rawTopics = j['topics'] is List ? j['topics'] as List : const [];
    return SiteInfo(
      name: (j['name'] ?? 'بصائر').toString(),
      tagline: (j['tagline'] ?? 'المنصة العلمية والدعوية').toString(),
      speaker: (j['speaker'] ?? 'الشيخ محمود الأزهري').toString(),
      youtubeChannelUrl: j['youtubeChannelUrl']?.toString(),
      verseText: (verse['text'] ?? '').toString(),
      verseRef: (verse['ref'] ?? '').toString(),
      topics: rawTopics
          .whereType<Map<String, dynamic>>()
          .map(TopicModel.fromJson)
          .toList(),
    );
  }
}

class LibraryCategory {
  final String slug;
  final String name;
  final int count;

  const LibraryCategory({required this.slug, required this.name, required this.count});

  factory LibraryCategory.fromJson(Map<String, dynamic> j) => LibraryCategory(
        slug: (j['slug'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        count: (j['count'] as num?)?.toInt() ?? 0,
      );
}

class LibraryBook {
  final int id;
  final String title;
  final String author;
  final String categorySlug;
  final String? categoryName;
  final String? summary;
  final int? pages;

  const LibraryBook({
    required this.id,
    required this.title,
    required this.author,
    required this.categorySlug,
    this.categoryName,
    this.summary,
    this.pages,
  });

  factory LibraryBook.fromJson(Map<String, dynamic> j) => LibraryBook(
        id: (j['id'] as num?)?.toInt() ?? 0,
        title: (j['title'] ?? '').toString(),
        author: (j['author'] ?? '').toString(),
        categorySlug: (j['category_slug'] ?? '').toString(),
        categoryName: j['category_name']?.toString(),
        summary: j['summary']?.toString(),
        pages: (j['pages'] as num?)?.toInt(),
      );
}

class HomePayload {
  final ContentItem? featured;
  final ContentItem? latestAudio;
  final List<ContentItem> latestAudios;
  final List<ContentItem> latestVideos;
  final List<ContentItem> latestPosts;
  final ContentItem? dailyQuote;
  final List<LibraryBook> featuredBooks;
  final List<SeriesModel> series;
  final Map<String, int> counts;

  const HomePayload({
    this.featured,
    this.latestAudio,
    required this.latestAudios,
    required this.latestVideos,
    required this.latestPosts,
    this.dailyQuote,
    required this.featuredBooks,
    required this.series,
    required this.counts,
  });

  factory HomePayload.fromJson(Map<String, dynamic> j) {
    List<ContentItem> parseItems(dynamic raw) {
      if (raw is! List) return const [];
      return raw.whereType<Map<String, dynamic>>().map(ContentItem.fromJson).toList();
    }

    final countsRaw = j['counts'] is Map ? j['counts'] as Map : const {};
    return HomePayload(
      featured: j['featured'] is Map<String, dynamic>
          ? ContentItem.fromJson(j['featured'] as Map<String, dynamic>)
          : null,
      latestAudio: j['latestAudio'] is Map<String, dynamic>
          ? ContentItem.fromJson(j['latestAudio'] as Map<String, dynamic>)
          : null,
      latestAudios: parseItems(j['latestAudios']),
      latestVideos: parseItems(j['latestVideos']),
      latestPosts: parseItems(j['latestPosts']),
      dailyQuote: j['dailyQuote'] is Map<String, dynamic>
          ? ContentItem.fromJson(j['dailyQuote'] as Map<String, dynamic>)
          : null,
      featuredBooks: (j['featuredBooks'] is List ? j['featuredBooks'] as List : const [])
          .whereType<Map<String, dynamic>>()
          .map(LibraryBook.fromJson)
          .toList(),
      series: (j['series'] is List ? j['series'] as List : const [])
          .whereType<Map<String, dynamic>>()
          .map(SeriesModel.fromJson)
          .toList(),
      counts: {
        'videos': (countsRaw['videos'] as num?)?.toInt() ?? 0,
        'audios': (countsRaw['audios'] as num?)?.toInt() ?? 0,
        'posts': (countsRaw['posts'] as num?)?.toInt() ?? 0,
        'books': (countsRaw['books'] as num?)?.toInt() ?? 0,
      },
    );
  }
}

class ReaderProfile {
  final int id;
  final String name;
  final String phone;
  final String city;
  final String bio;
  final int dailyQuranGoal;
  final int questionsCount;
  final int unreadRepliesCount;
  final int sessionsCount;

  const ReaderProfile({
    required this.id,
    required this.name,
    required this.phone,
    this.city = '',
    this.bio = '',
    this.dailyQuranGoal = 5,
    this.questionsCount = 0,
    this.unreadRepliesCount = 0,
    this.sessionsCount = 1,
  });

  factory ReaderProfile.fromJson(Map<String, dynamic> j) => ReaderProfile(
        id: (j['id'] as num?)?.toInt() ?? 0,
        name: (j['name'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        city: (j['city'] ?? '').toString(),
        bio: (j['bio'] ?? '').toString(),
        dailyQuranGoal: (j['daily_quran_goal'] as num?)?.toInt() ?? 5,
        questionsCount: (j['questions_count'] as num?)?.toInt() ?? 0,
        unreadRepliesCount: (j['unread_replies_count'] as num?)?.toInt() ?? 0,
        sessionsCount: (j['sessions_count'] as num?)?.toInt() ?? 1,
      );
}

class QuestionItem {
  final int id;
  final String kind;
  final String kindLabel;
  final String? topicName;
  final String body;
  final String status;
  final String statusLabel;
  final String? answer;
  final String? answeredAt;
  final bool isUnreadReply;
  final String? createdAt;

  const QuestionItem({
    required this.id,
    required this.kind,
    required this.kindLabel,
    this.topicName,
    required this.body,
    required this.status,
    required this.statusLabel,
    this.answer,
    this.answeredAt,
    required this.isUnreadReply,
    this.createdAt,
  });

  factory QuestionItem.fromJson(Map<String, dynamic> j) => QuestionItem(
        id: (j['id'] as num?)?.toInt() ?? 0,
        kind: (j['kind'] ?? 'question').toString(),
        kindLabel: (j['kind_label'] ?? 'سؤال للشيخ').toString(),
        topicName: j['topic'] is Map ? (j['topic']['name']?.toString()) : null,
        body: (j['body'] ?? '').toString(),
        status: (j['status'] ?? 'new').toString(),
        statusLabel: (j['status_label'] ?? '').toString(),
        answer: j['answer']?.toString(),
        answeredAt: j['answered_at']?.toString(),
        isUnreadReply: j['is_unread_reply'] == true,
        createdAt: j['created_at']?.toString(),
      );
}

class StudyNoteModel {
  final String clientId;
  final String title;
  final String body;
  final String? sourceType;
  final String? sourceRef;
  final int updatedAtMs;
  final bool synced;

  const StudyNoteModel({
    required this.clientId,
    required this.title,
    required this.body,
    this.sourceType,
    this.sourceRef,
    required this.updatedAtMs,
    this.synced = false,
  });

  factory StudyNoteModel.fromJson(Map<String, dynamic> j, {bool synced = true}) =>
      StudyNoteModel(
        clientId: (j['id'] ?? j['client_id'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        body: (j['body'] ?? '').toString(),
        sourceType: j['source_type']?.toString(),
        sourceRef: j['source_ref']?.toString(),
        updatedAtMs: (j['updated_at_ms'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
        synced: synced,
      );

  Map<String, dynamic> toApiJson() => {
        'id': clientId,
        'title': title,
        'body': body,
        'source_type': sourceType,
        'source_ref': sourceRef,
        'updated_at_ms': updatedAtMs,
      };

  Map<String, dynamic> toDbMap() => {
        'client_id': clientId,
        'title': title,
        'body': body,
        'source_type': sourceType,
        'source_ref': sourceRef,
        'updated_at_ms': updatedAtMs,
        'synced': synced ? 1 : 0,
      };
}
