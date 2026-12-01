class Equipment {
  final String id;
  final String userId;
  final String name;
  final String? kategorie;
  final String? hersteller;
  final String? seriennummer;
  final DateTime? kaufdatum;
  final double? kaufpreis;
  final String status;
  final String? notizen;
  final DateTime createdAt;

  static const statusLabels = {
    'verfuegbar': 'Verfügbar',
    'verliehen': 'Verliehen',
    'reparatur': 'In Reparatur',
    'verkauft': 'Verkauft',
  };

  Equipment({
    this.id = '',
    this.userId = '',
    required this.name,
    this.kategorie,
    this.hersteller,
    this.seriennummer,
    this.kaufdatum,
    this.kaufpreis,
    this.status = 'verfuegbar',
    this.notizen,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory Equipment.fromJson(Map<String, dynamic> json) => Equipment(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        name: json['name'] as String,
        kategorie: json['kategorie'] as String?,
        hersteller: json['hersteller'] as String?,
        seriennummer: json['seriennummer'] as String?,
        kaufdatum: json['kaufdatum'] == null ? null : DateTime.parse(json['kaufdatum'] as String),
        kaufpreis: (json['kaufpreis'] as num?)?.toDouble(),
        status: json['status'] as String? ?? 'verfuegbar',
        notizen: json['notizen'] as String?,
        createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String).toLocal(),
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'kategorie': kategorie,
        'hersteller': hersteller,
        'seriennummer': seriennummer,
        'kaufdatum': kaufdatum?.toIso8601String().substring(0, 10),
        'kaufpreis': kaufpreis,
        'status': status,
        'notizen': notizen,
      };

  Equipment copyWith({
    String? id,
    String? userId,
    String? name,
    String? kategorie,
    String? hersteller,
    String? seriennummer,
    DateTime? kaufdatum,
    double? kaufpreis,
    String? status,
    String? notizen,
    DateTime? createdAt,
  }) =>
      Equipment(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        name: name ?? this.name,
        kategorie: kategorie ?? this.kategorie,
        hersteller: hersteller ?? this.hersteller,
        seriennummer: seriennummer ?? this.seriennummer,
        kaufdatum: kaufdatum ?? this.kaufdatum,
        kaufpreis: kaufpreis ?? this.kaufpreis,
        status: status ?? this.status,
        notizen: notizen ?? this.notizen,
        createdAt: createdAt ?? this.createdAt,
      );
}
