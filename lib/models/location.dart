class LocationItem {
  final String id;
  final String userId;
  final String name;
  final String? adresse;
  final String? mapsUrl;
  final String? kontakt;
  final double? kosten;
  final String? koordinaten;
  final String? notizen;
  final DateTime createdAt;

  LocationItem({
    this.id = '',
    this.userId = '',
    required this.name,
    this.adresse,
    this.mapsUrl,
    this.kontakt,
    this.kosten,
    this.koordinaten,
    this.notizen,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory LocationItem.fromJson(Map<String, dynamic> json) => LocationItem(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        name: json['name'] as String,
        adresse: json['adresse'] as String?,
        mapsUrl: json['maps_url'] as String?,
        kontakt: json['kontakt'] as String?,
        koordinaten: json['koordinaten'] as String?,
        kosten: (json['kosten'] as num?)?.toDouble(),
        notizen: json['notizen'] as String?,
        createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String).toLocal(),
      );

  Map<String, dynamic> toJson() => {
        'koordinaten': koordinaten,
        'name': name,
        'adresse': adresse,
        'maps_url': mapsUrl,
        'kontakt': kontakt,
        'kosten': kosten,
        'notizen': notizen,
      };

  LocationItem copyWith({
    String? id,
    String? userId,
    String? name,
    String? adresse,
    String? mapsUrl,
    String? kontakt,
    double? kosten,
    String? notizen,
    DateTime? createdAt,
    String? koordinaten,
  }) =>
      LocationItem(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        name: name ?? this.name,
        adresse: adresse ?? this.adresse,
        mapsUrl: mapsUrl ?? this.mapsUrl,
        kontakt: kontakt ?? this.kontakt,
        koordinaten: koordinaten ?? this.koordinaten,
        kosten: kosten ?? this.kosten,
        notizen: notizen ?? this.notizen,
        createdAt: createdAt ?? this.createdAt,
      );
}
