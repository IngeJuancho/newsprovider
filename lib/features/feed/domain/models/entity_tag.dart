enum EntityType {
  country,
  company,
  organization,
  category,
}

class EntityTag {
  final String id;
  final String name;
  final EntityType type;
  final String? symbol; // e.g., 'AAPL', 'TSLA', 'MXN'
  final String? icon; // Emoji flag or icon identifier
  final double? marketChangePercent; // e.g. +2.4 or -1.15 for companies/markets

  const EntityTag({
    required this.id,
    required this.name,
    required this.type,
    this.symbol,
    this.icon,
    this.marketChangePercent,
  });

  bool get hasMarketChange => marketChangePercent != null;
  bool get isPositiveChange => (marketChangePercent ?? 0) >= 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'symbol': symbol,
        'icon': icon,
        'marketChangePercent': marketChangePercent,
      };

  factory EntityTag.fromJson(Map<String, dynamic> json) {
    return EntityTag(
      id: json['id'] as String,
      name: json['name'] as String,
      type: EntityType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => EntityType.category,
      ),
      symbol: json['symbol'] as String?,
      icon: json['icon'] as String?,
      marketChangePercent: (json['marketChangePercent'] as num?)?.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EntityTag &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          type == other.type;

  @override
  int get hashCode => id.hashCode ^ type.hashCode;
}
