import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/content_models.dart';
import '../../core/widgets/glass_shell.dart';
import '../../features/account/account_screen.dart';
import '../../features/ask_fatwa/ask_screen.dart';
import '../../features/audio/audios_screen.dart';
import '../../features/explore/explore_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/lessons_posts/reader_screens.dart';
import '../../features/library/library_screens.dart';
import '../../features/notebook/notebook_screen.dart';
import '../../features/quran/quran_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/tools/tools_screen.dart';
import '../../features/videos/videos_screen.dart';

final _rootNavKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavKey,
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => BasaerAppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/', builder: (_, __) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/quran', builder: (_, __) => const QuranScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/audios', builder: (_, __) => const AudiosScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/videos', builder: (_, __) => const VideosScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/explore', builder: (_, __) => const ExploreScreen()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/search',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const SearchScreen(),
      ),
      GoRoute(
        path: '/video/:id',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) => VideoDetailScreen(
          videoId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
          initialVideo: state.extra is ContentItem ? state.extra as ContentItem : null,
        ),
      ),
      GoRoute(
        path: '/read/:kind/:id',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) => ArticleReaderScreen(
          kind: state.pathParameters['kind'] ?? 'lesson',
          id: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
          initialItem: state.extra is ContentItem ? state.extra as ContentItem : null,
        ),
      ),
      GoRoute(
        path: '/lessons',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const LessonsScreen(),
      ),
      GoRoute(
        path: '/posts',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const PostsScreen(),
      ),
      GoRoute(
        path: '/series/:id',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) => SeriesDetailScreen(
          seriesId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
          initialSeries: state.extra is SeriesModel ? state.extra as SeriesModel : null,
        ),
      ),
      GoRoute(
        path: '/books',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const BooksScreen(),
      ),
      GoRoute(
        path: '/books/:id',
        parentNavigatorKey: _rootNavKey,
        builder: (_, state) => BookReaderScreen(
          bookId: int.tryParse(state.pathParameters['id'] ?? '') ?? 0,
          initialBook: state.extra is LibraryBook ? state.extra as LibraryBook : null,
        ),
      ),
      GoRoute(
        path: '/tools',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const ToolsScreen(),
      ),
      GoRoute(
        path: '/ask',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const AskScreen(),
      ),
      GoRoute(
        path: '/notebook',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const NotebookScreen(),
      ),
      GoRoute(
        path: '/saved',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const SavedScreen(),
      ),
      GoRoute(
        path: '/account',
        parentNavigatorKey: _rootNavKey,
        builder: (_, __) => const AccountScreen(),
      ),
    ],
  );
});
