import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:newsprovider/main.dart';
import 'package:newsprovider/features/feed/presentation/widgets/ticker_bar.dart';
import 'package:newsprovider/features/feed/presentation/widgets/feed_category_chips.dart';
import 'package:newsprovider/features/feed/presentation/providers/feed_providers.dart';
import 'package:newsprovider/features/feed/data/repositories/mock_news_repository.dart';
import 'package:newsprovider/features/feed/domain/models/article.dart';
import 'package:newsprovider/features/article_detail/presentation/screens/article_detail_screen.dart';
import 'package:newsprovider/features/preferences/presentation/screens/preferences_screen.dart';
import 'package:newsprovider/core/services/telemetry_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    await initializeDateFormatting('es', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('GlobalPulseApp launches and displays main feed elements', (WidgetTester tester) async {
    // Set a large screen size to avoid viewport clipping in test
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          newsRepositoryProvider.overrideWithValue(MockNewsRepository()),
          liveTickerQuotesProvider.overrideWith(
            (ref) async => const {'NVDA': 3.42, 'AAPL': -0.68},
          ),
        ],
        child: const GlobalPulseApp(),
      ),
    );

    // Initial pump
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));

    // Verify App title
    expect(find.text('Global'), findsOneWidget);
    expect(find.text('Pulse'), findsOneWidget);

    // Verify Ticker bar and category chips are rendered
    expect(find.byType(TickerBar), findsOneWidget);
    expect(find.byType(FeedCategoryChips), findsOneWidget);

    // Verify Preferences icon button is present
    expect(find.byIcon(Icons.tune_rounded), findsOneWidget);

    // Verify Navigation bar tabs
    expect(find.text('Feed'), findsOneWidget);
    expect(find.text('Buscar'), findsOneWidget);
    expect(find.text('Guardados'), findsOneWidget);

    // Switch to Buscar tab
    await tester.tap(find.text('Buscar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Explorador Global'), findsOneWidget);

    // Switch to Guardados tab
    await tester.tap(find.text('Guardados'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Tu lista de lectura está vacía'), findsOneWidget);
  });

  testWidgets('ArticleDetailScreen renders initialArticle passed via GoRouter extra when lookup returns null',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final liveSearchArticle = Article(
      id: 'live-search-only-1',
      title: 'Live Search Only Headline',
      summary: 'Detailed live search article summary.',
      url: 'https://news.google.com/rss/articles/live-only',
      publishedAt: DateTime(2026, 12, 4, 12, 0),
      sourceName: 'LiveWire',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          articleDetailProvider('live-search-only-1').overrideWith((ref) async => null),
          telemetryServiceProvider.overrideWithValue(
            TelemetryService(workerSignalsUrl: ''),
          ),
        ],
        child: MaterialApp(
          home: ArticleDetailScreen(
            articleId: 'live-search-only-1',
            initialArticle: liveSearchArticle,
          ),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Live Search Only Headline'), findsOneWidget);
    expect(find.text('Noticia no encontrada'), findsNothing);
  });

  testWidgets('PreferencesScreen renders 3 clean tabs without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mlProfileSummaryProvider.overrideWith((ref) async => null),
        ],
        child: const MaterialApp(
          home: PreferencesScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Intereses'), findsOneWidget);
    expect(find.text('Apariencia'), findsOneWidget);
    expect(find.text('Motor ML'), findsOneWidget);

    await tester.tap(find.text('Apariencia'));
    await tester.pumpAndSettle();
    expect(find.text('Tema visual'), findsOneWidget);
    expect(find.text('Idioma de lectura'), findsOneWidget);

    await tester.tap(find.text('Motor ML'));
    await tester.pumpAndSettle();
    expect(find.text('Aprendizaje del Algoritmo'), findsOneWidget);
    expect(find.text('Restablecer noticias vistas'), findsOneWidget);
  });
}
