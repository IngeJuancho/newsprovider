import 'entity_tag.dart';

class Article {
  final String id;
  final String title;
  final String summary;
  final String? content;
  final String url;
  final String? imageUrl;
  final DateTime publishedAt;
  final String sourceName;
  final String? sourceIconUrl;
  final List<EntityTag> tags;
  final bool isHero;
  final bool isBreaking;
  final bool isBookmarked;

  // ML Recommendation & Visual Quality metadata
  final double visualQuality;
  final bool hasValidImage;
  final int imageExtractionLevel;
  final double recommendationScore;
  final double semanticSimilarity;
  final String feedBucket; // 'exploitation' | 'exploration'
  final String? discoveredByQuery;

  const Article({
    required this.id,
    required this.title,
    required this.summary,
    this.content,
    required this.url,
    this.imageUrl,
    required this.publishedAt,
    required this.sourceName,
    this.sourceIconUrl,
    this.tags = const [],
    this.isHero = false,
    this.isBreaking = false,
    this.isBookmarked = false,
    this.visualQuality = 1.0,
    this.hasValidImage = true,
    this.imageExtractionLevel = 1,
    this.recommendationScore = 0.0,
    this.semanticSimilarity = 0.0,
    this.feedBucket = 'exploitation',
    this.discoveredByQuery,
  });

  Article copyWith({
    String? id,
    String? title,
    String? summary,
    String? content,
    String? url,
    String? imageUrl,
    DateTime? publishedAt,
    String? sourceName,
    String? sourceIconUrl,
    List<EntityTag>? tags,
    bool? isHero,
    bool? isBreaking,
    bool? isBookmarked,
    double? visualQuality,
    bool? hasValidImage,
    int? imageExtractionLevel,
    double? recommendationScore,
    double? semanticSimilarity,
    String? feedBucket,
    String? discoveredByQuery,
  }) {
    return Article(
      id: id ?? this.id,
      title: title ?? this.title,
      summary: summary ?? this.summary,
      content: content ?? this.content,
      url: url ?? this.url,
      imageUrl: imageUrl ?? this.imageUrl,
      publishedAt: publishedAt ?? this.publishedAt,
      sourceName: sourceName ?? this.sourceName,
      sourceIconUrl: sourceIconUrl ?? this.sourceIconUrl,
      tags: tags ?? this.tags,
      isHero: isHero ?? this.isHero,
      isBreaking: isBreaking ?? this.isBreaking,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      visualQuality: visualQuality ?? this.visualQuality,
      hasValidImage: hasValidImage ?? this.hasValidImage,
      imageExtractionLevel: imageExtractionLevel ?? this.imageExtractionLevel,
      recommendationScore: recommendationScore ?? this.recommendationScore,
      semanticSimilarity: semanticSimilarity ?? this.semanticSimilarity,
      feedBucket: feedBucket ?? this.feedBucket,
      discoveredByQuery: discoveredByQuery ?? this.discoveredByQuery,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'summary': summary,
        'content': content,
        'url': url,
        'imageUrl': imageUrl,
        'publishedAt': publishedAt.toIso8601String(),
        'sourceName': sourceName,
        'sourceIconUrl': sourceIconUrl,
        'tags': tags.map((t) => t.toJson()).toList(),
        'isHero': isHero,
        'isBreaking': isBreaking,
        'isBookmarked': isBookmarked,
        'visualQuality': visualQuality,
        'hasValidImage': hasValidImage,
        'imageExtractionLevel': imageExtractionLevel,
        'recommendationScore': recommendationScore,
        'semanticSimilarity': semanticSimilarity,
        'feedBucket': feedBucket,
        'discoveredByQuery': discoveredByQuery,
      };

  factory Article.fromJson(Map<String, dynamic> json) {
    final imgUrl = json['imageUrl'] as String?;
    final hasValid = json['hasValidImage'] as bool? ??
        (imgUrl != null && imgUrl.trim().isNotEmpty);

    return Article(
      id: json['id'] as String,
      title: json['title'] as String,
      summary: json['summary'] as String,
      content: json['content'] as String?,
      url: json['url'] as String,
      imageUrl: imgUrl,
      publishedAt:
          DateTime.tryParse(json['publishedAt'] as String? ?? '') ?? DateTime.now(),
      sourceName: json['sourceName'] as String,
      sourceIconUrl: json['sourceIconUrl'] as String?,
      tags: (json['tags'] as List<dynamic>?)
              ?.map((t) => EntityTag.fromJson(t as Map<String, dynamic>))
              .toList() ??
          const [],
      isHero: json['isHero'] as bool? ?? false,
      isBreaking: json['isBreaking'] as bool? ?? false,
      isBookmarked: json['isBookmarked'] as bool? ?? false,
      visualQuality: (json['visualQuality'] as num?)?.toDouble() ??
          (hasValid ? 1.0 : 0.0),
      hasValidImage: hasValid,
      imageExtractionLevel:
          (json['imageExtractionLevel'] as num?)?.toInt() ?? (hasValid ? 1 : 4),
      recommendationScore:
          (json['recommendationScore'] as num?)?.toDouble() ?? 0.0,
      semanticSimilarity:
          (json['semanticSimilarity'] as num?)?.toDouble() ?? 0.0,
      feedBucket: json['feedBucket'] as String? ?? 'exploitation',
      discoveredByQuery: json['discoveredByQuery'] as String?,
    );
  }

  EntityTag? get primaryCountry => tags.cast<EntityTag?>().firstWhere(
        (t) => t?.type == EntityType.country,
        orElse: () => null,
      );

  EntityTag? get primaryCompany => tags.cast<EntityTag?>().firstWhere(
        (t) => t?.type == EntityType.company,
        orElse: () => null,
      );

  EntityTag? get primaryCategory => tags.cast<EntityTag?>().firstWhere(
        (t) => t?.type == EntityType.category,
        orElse: () => null,
      );
}
