import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../widgets/scaffold_with_nav_bar.dart';
import '../../features/feed/domain/models/article.dart';
import '../../features/feed/presentation/screens/feed_screen.dart';
import '../../features/search/presentation/screens/search_screen.dart';
import '../../features/bookmarks/presentation/screens/bookmarks_screen.dart';
import '../../features/preferences/presentation/screens/preferences_screen.dart';
import '../../features/article_detail/presentation/screens/article_detail_screen.dart';
import '../../features/article_detail/presentation/screens/article_webview_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _feedNavigatorKey = GlobalKey<NavigatorState>();
final _searchNavigatorKey = GlobalKey<NavigatorState>();
final _bookmarksNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return ScaffoldWithNavBar(navigationShell: navigationShell);
      },
      branches: [
        StatefulShellBranch(
          navigatorKey: _feedNavigatorKey,
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const FeedScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: _searchNavigatorKey,
          routes: [
            GoRoute(
              path: '/search',
              builder: (context, state) => const SearchScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          navigatorKey: _bookmarksNavigatorKey,
          routes: [
            GoRoute(
              path: '/bookmarks',
              builder: (context, state) => const BookmarksScreen(),
            ),
          ],
        ),
      ],
    ),
    // Full screen routes
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/preferences',
      builder: (context, state) => const PreferencesScreen(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/article/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final initialArticle = state.extra is Article ? state.extra as Article : null;
        return ArticleDetailScreen(
          articleId: id,
          initialArticle: initialArticle,
        );
      },
    ),
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/article/:id/webview',
      builder: (context, state) {
        final url = state.uri.queryParameters['url'] ?? 'https://news.google.com';
        final title = state.uri.queryParameters['title'] ?? 'Noticia Oficial';
        return ArticleWebViewScreen(url: url, title: title);
      },
    ),
  ],
);
