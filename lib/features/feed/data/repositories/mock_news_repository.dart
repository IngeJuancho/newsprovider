import '../../domain/models/article.dart';
import '../../domain/models/entity_tag.dart';
import '../../domain/repositories/news_repository.dart';
import '../../../preferences/domain/models/user_preferences.dart';

class MockNewsRepository implements NewsRepository {
  final Map<String, bool> _bookmarks = {};

  final List<Article> _allArticles = [
    Article(
      id: 'art-001',
      title: 'La Reserva Federal señala pausa estratégica en tasas ante presiones inflacionarias moderadas',
      summary: 'El presidente de la Fed enfatiza un enfoque dependiente de datos económicos mientras los mercados de bonos y el S&P 500 reaccionan con ganancias moderadas.',
      content: '''Washington — En su más reciente comparecencia de política monetaria, el Comité Federal de Mercado Abierto (FOMC) ratificó su postura de cautela, señalando que las tasas de interés se mantendrán en un rango restrictivo hasta confirmar que la inflación subyacente converge de forma sostenible hacia el objetivo del 2%.

Los índices bursátiles de Wall Street registraron avances inmediatos, impulsados por la expectativa de que no habrá aumentos adicionales en el corto plazo. Analistas del sector bancario señalan que el rendimiento del bono del Tesoro a 10 años se ajustó a la baja tras las declaraciones.

"Nuestro compromiso sigue siendo garantizar la estabilidad de precios sin sofocar la resiliencia del mercado laboral", puntualizó el presidente de la entidad monetaria.''',
      url: 'https://federalreserve.gov',
      imageUrl: 'https://images.unsplash.com/photo-1590283603385-17ffb3a7f29f?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(minutes: 24)),
      sourceName: 'Financial Times / Bloomberg',
      isHero: true,
      isBreaking: true,
      tags: const [
        EntityTag(id: 'us', name: 'Estados Unidos', type: EntityType.country, icon: '🇺🇸'),
        EntityTag(id: 'fed', name: 'Reserva Federal', type: EntityType.organization, icon: '🏛️'),
        EntityTag(id: 'markets', name: 'Bolsa y Mercados', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-002',
      title: 'Nvidia supera expectativas de ingresos impulsada por la demanda global de centros de datos de IA',
      summary: 'La tecnológica reporta un incremento interanual del 85% en ventas de hardware de computación acelerada, disparando sus acciones en el Nasdaq.',
      content: '''Santa Clara, California — Nvidia Corporation reportó resultados trimestrales récord, superando con holgura el consenso de los analistas de Wall Street. La demanda incesante de procesadores gráficos para entrenamiento e inferencia de modelos de lenguaje grande (LLMs) consolidó al segmento de Data Centers como el principal motor de crecimiento.

El director ejecutivo de la firma destacó la rápida adopción de la arquitectura Blackwell por parte de los principales proveedores de nube (hiperescaladores), descartando cuellos de botella significativos en la cadena de suministro de empaquetado avanzado.

Las acciones de la compañía experimentaron un repunte superior al 3% en las operaciones electrónicas posteriores al cierre.''',
      url: 'https://nvidia.com',
      imageUrl: 'https://images.unsplash.com/photo-1550751827-4bd374c3f58b?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 1, minutes: 10)),
      sourceName: 'Reuters Technology',
      tags: const [
        EntityTag(id: 'us', name: 'Estados Unidos', type: EntityType.country, icon: '🇺🇸'),
        EntityTag(id: 'nvda', name: 'Nvidia', symbol: 'NVDA', type: EntityType.company, marketChangePercent: 3.42),
        EntityTag(id: 'tech', name: 'Tecnología e IA', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-003',
      title: 'México capta récord en Inversión Extranjera Directa por expansión del Nearshoring manufacturero',
      summary: 'Nuevos parques industriales en Nuevo León, Querétaro y Jalisco reciben capital para semiconductores, electromovilidad y logística avanzada.',
      content: '''Ciudad de México — La Secretaría de Economía confirmó que la Inversión Extranjera Directa (IED) alcanzó niveles históricos durante el último trimestre, impulsada principalmente por la relocalización de cadenas de suministro globales hacia el norte y centro del país.

Empresas automotrices y de componentes electrónicos provenientes de Norteamérica y Asia han acelerado la construcción de instalaciones de manufactura avanzada para reducir riesgos logísticos y aprovechar el marco comercial del T-MEC.

Especialistas del Banco de México advierten, no obstante, que la infraestructura energética y el suministro hídrico serán factores determinantes para sostener este ritmo de crecimiento en los próximos cinco años.''',
      url: 'https://gob.mx',
      imageUrl: 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 2, minutes: 45)),
      sourceName: 'El Economista / Forbes Latam',
      tags: const [
        EntityTag(id: 'mx', name: 'México', type: EntityType.country, icon: '🇲🇽'),
        EntityTag(id: 'economy', name: 'Macroeconomía', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-004',
      title: 'Ferrari acelera márgenes operativos récord y anuncia su primer superdeportivo 100% eléctrico',
      summary: 'La firma de Maranello eleva su guía anual de beneficios impulsada por personalizaciones exclusivas y fuerte demanda en Norteamérica y Europa.',
      content: '''Maranello, Italia — Ferrari N.V. (RACE) presentó un sólido balance trimestral con una expansión notable en sus márgenes de EBITDA, respaldada por la entrega de modelos de serie especial y pedidos completos hasta 2026.

La directiva confirmó que la construcción del nuevo edificio ecológico en Maranello está concluida y que el desarrollo de su primer modelo totalmente eléctrico avanza según el cronograma previsto para finales del próximo año.

Las acciones de la automotriz de lujo repuntaron en las bolsas de Nueva York y Milán tras elevar sus previsiones anuales de flujo de caja libre.''',
      url: 'https://ferrari.com',
      imageUrl: 'https://images.unsplash.com/photo-1583121274602-3e2820c69888?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 3, minutes: 15)),
      sourceName: 'Bloomberg Luxury & Autos',
      tags: const [
        EntityTag(id: 'it', name: 'Italia', type: EntityType.country, icon: '🇮🇹'),
        EntityTag(id: 'race', name: 'Ferrari N.V.', symbol: 'RACE', type: EntityType.company, marketChangePercent: 2.15),
        EntityTag(id: 'markets', name: 'Bolsa y Mercados', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-005',
      title: 'Colombia consolida exportaciones de energías limpias e impulsa atracción de inversión tecnológica',
      summary: 'El Ministerio de Comercio y Ecopetrol reportan avances estratégicos en hidrógeno verde y conectividad digital regional.',
      content: '''Bogotá — En el marco de la cumbre económica latinoamericana, Colombia presentó una cartera de proyectos de inversión en infraestructura de energías renovables e interconexión eléctrica regional.

Ecopetrol confirmó la viabilidad de nuevas alianzas para proyectos de captura de carbono e hidrógeno de bajas emisiones, mientras el sector financiero local destaca el apetito de fondos internacionales por bonos verdes soberanos emitidos en los últimos meses.''',
      url: 'https://colombia.gov.co',
      imageUrl: 'https://images.unsplash.com/photo-1508739773434-c26b3d09e071?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 3, minutes: 50)),
      sourceName: 'La República / Portafolio',
      tags: const [
        EntityTag(id: 'co', name: 'Colombia', type: EntityType.country, icon: '🇨🇴'),
        EntityTag(id: 'energy', name: 'Energía y Crudo', type: EntityType.category),
        EntityTag(id: 'economy', name: 'Macroeconomía', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-006',
      title: 'Toyota Motor supera expectativas y consolida su liderazgo mundial con modelos híbridos de alta eficiencia',
      summary: 'El fabricante japonés bate récords globales de ventas y acelera la producción de baterías de estado sólido para la próxima década.',
      content: '''Tokio — Toyota Motor Corporation (TM) reportó un incremento sustancial en su beneficio operativo, apalancado en la sólida demanda de vehículos híbridos en Norteamérica, Europa y el sudeste asiático.

La multinacional nipona anunció una inversión adicional de capital para la investigación y desarrollo de baterías de electrolito sólido, reafirmando su estrategia multiruta hacia la neutralidad de carbono.''',
      url: 'https://toyota.com',
      imageUrl: 'https://images.unsplash.com/photo-1552519507-da3b142c6e3d?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 4, minutes: 30)),
      sourceName: 'Nikkei Asia / Reuters',
      tags: const [
        EntityTag(id: 'jp', name: 'Japón', type: EntityType.country, icon: '🇯🇵'),
        EntityTag(id: 'tm', name: 'Toyota Motor', symbol: 'TM', type: EntityType.company, marketChangePercent: 1.45),
        EntityTag(id: 'markets', name: 'Bolsa y Mercados', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-007',
      title: 'España lidera el crecimiento económico de la Eurozona con fuerte empuje en turismo de alto valor y renovables',
      summary: 'El Banco de España eleva la previsión del PIB al 2.8%, destacando la solidez del mercado laboral y la inversión en digitalización.',
      content: '''Madrid — Las previsiones macroeconómicas para España continúan mostrando un desempeño diferencial frente a las principales economías de la Unión Europea. La contención de la inflación y la recuperación del consumo interno han fortalecido la confianza empresarial.

Las entidades bancarias como Banco Santander y BBVA reportan ratios de solvencia elevados y un incremento en el crédito para proyectos empresariales sostenibles.''',
      url: 'https://elpais.com',
      imageUrl: 'https://images.unsplash.com/photo-1543783207-ec64e4d95325?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 5, minutes: 10)),
      sourceName: 'El País / Expansión',
      tags: const [
        EntityTag(id: 'es', name: 'España', type: EntityType.country, icon: '🇪🇸'),
        EntityTag(id: 'economy', name: 'Macroeconomía', type: EntityType.category),
        EntityTag(id: 'markets', name: 'Bolsa y Mercados', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-008',
      title: 'Alemania aprueba paquete de incentivos para transición industrial y reducción del costo energético',
      summary: 'El parlamento alemán destina 15.000 millones de euros para apoyar a empresas químicas y de maquinaria pesada frente a la volatilidad del gas.',
      content: '''Berlín — El gobierno de coalición alemán acordó una serie de subsidios tarifarios y créditos fiscales diseñados para amortiguar el impacto de los costes de energía en la industria pesada europea.

La medida busca preservar la competitividad de las plantas productivas en Renania y Baviera, mientras se acelera la integración de fuentes de hidrógeno verde y redes eólicas marinas en el mar del Norte.''',
      url: 'https://dw.com',
      imageUrl: 'https://images.unsplash.com/photo-1467269204594-9661b134dd2b?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 6, minutes: 20)),
      sourceName: 'Deutsche Welle / Handelsblatt',
      tags: const [
        EntityTag(id: 'de', name: 'Alemania', type: EntityType.country, icon: '🇩🇪'),
        EntityTag(id: 'energy', name: 'Energía y Crudo', type: EntityType.category),
        EntityTag(id: 'geopolitics', name: 'Geopolítica y Gobierno', type: EntityType.category),
      ],
    ),
    Article(
      id: 'art-009',
      title: 'OPEP+ mantiene recortes voluntarios de crudo; barril de Brent repunta sobre los \$82 dólares',
      summary: 'El cártel petrolero ratifica su disciplina de oferta hasta el próximo semestre para equilibrar la demanda mundial y prevenir excedentes.',
      content: '''Viena — En su reunión ministerial telemática, la OPEP y sus aliados liderados por Arabia Saudita y Rusia resolvieron prorrogar los recortes de producción voluntaria de 2.2 millones de barriles diarios.

La decisión generó un alza inmediata en las cotizaciones internacionales del crudo, beneficiando a las principales petroleras integradas y ejerciendo presión sobre las expectativas de precios de combustibles en economías importadoras.''',
      url: 'https://opec.org',
      imageUrl: 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?auto=format&fit=crop&w=1200&q=80',
      publishedAt: DateTime.now().subtract(const Duration(hours: 7)),
      sourceName: 'S&P Global Commodity Insights',
      tags: const [
        EntityTag(id: 'opec', name: 'OPEP', type: EntityType.organization, icon: '🛢️'),
        EntityTag(id: 'energy', name: 'Energía y Crudo', type: EntityType.category),
        EntityTag(id: 'markets', name: 'Bolsa y Mercados', type: EntityType.category),
      ],
    ),
  ];

  @override
  Future<List<Article>> getFeedArticles({
    required UserPreferences preferences,
    String? categoryFilter,
    bool forceRefresh = false,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));

    var articles = _allArticles.map((a) {
      return a.copyWith(isBookmarked: _bookmarks[a.id] ?? false);
    }).toList();

    // Filter by category tab if selected
    if (categoryFilter != null && categoryFilter.isNotEmpty && categoryFilter != 'all') {
      articles = articles.where((a) => a.tags.any((t) => t.id == categoryFilter)).toList();
    }

    // Sort by prioritizing user preferences (matching countries, companies, orgs, categories)
    articles.sort((a, b) {
      final aMatchesCountry = a.tags.any((t) => preferences.selectedCountryIds.contains(t.id));
      final bMatchesCountry = b.tags.any((t) => preferences.selectedCountryIds.contains(t.id));

      final aMatchesCompany = a.tags.any((t) => preferences.followedCompanyIds.contains(t.id));
      final bMatchesCompany = b.tags.any((t) => preferences.followedCompanyIds.contains(t.id));

      final scoreA = (aMatchesCountry ? 10 : 0) + (aMatchesCompany ? 12 : 0);
      final scoreB = (bMatchesCountry ? 10 : 0) + (bMatchesCompany ? 12 : 0);

      if (scoreA != scoreB) {
        return scoreB.compareTo(scoreA); // Higher priority first
      }
      return b.publishedAt.compareTo(a.publishedAt); // Newest first
    });

    if (articles.isNotEmpty) {
      articles[0] = articles[0].copyWith(isHero: true, isBreaking: true);
    }

    return articles;
  }

  @override
  Future<Article?> getHeroArticle({required UserPreferences preferences}) async {
    final feed = await getFeedArticles(preferences: preferences);
    final hero = feed.where((a) => a.isHero).firstOrNull;
    return hero ?? feed.firstOrNull;
  }

  @override
  Future<Article?> getArticleById(String id) async {
    await Future.delayed(const Duration(milliseconds: 60));
    final article = _allArticles.where((a) => a.id == id).firstOrNull;
    if (article != null) {
      return article.copyWith(isBookmarked: _bookmarks[article.id] ?? false);
    }
    return null;
  }

  @override
  Future<Article> toggleBookmark(String id) async {
    final current = _bookmarks[id] ?? false;
    _bookmarks[id] = !current;
    final article = await getArticleById(id);
    return article!;
  }

  @override
  Future<List<Article>> searchLiveArticles(String query) async {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return _allArticles;

    final filtered = _allArticles.where((a) {
      final inTitle = a.title.toLowerCase().contains(q);
      final inSummary = a.summary.toLowerCase().contains(q);
      final inTags = a.tags.any(
        (t) => t.name.toLowerCase().contains(q) || (t.symbol?.toLowerCase().contains(q) ?? false),
      );
      return inTitle || inSummary || inTags;
    }).toList();

    if (filtered.isNotEmpty) return filtered;

    // Generate dynamic article for searched query
    return [
      Article(
        id: 'search-mock-${q.hashCode.abs()}',
        title: 'Novedades y análisis estratégico sobre ${query[0].toUpperCase()}${query.substring(1)}',
        summary: 'Reporte global sobre los últimos movimientos, decisiones de mercado y perspectivas de $query.',
        content: 'Detalle e inteligencia corporativa y gubernamental recopilada acerca de $query.',
        url: 'https://news.google.com',
        imageUrl: 'https://images.unsplash.com/photo-1590283603385-17ffb3a7f29f?auto=format&fit=crop&w=1200&q=80',
        publishedAt: DateTime.now().subtract(const Duration(minutes: 10)),
        sourceName: 'Global Wire',
        tags: [
          EntityTag(
            id: q.replaceAll(' ', '_'),
            name: query,
            type: EntityType.category,
            icon: '🔍',
          ),
        ],
      ),
    ];
  }
}
