class FinanzEintrag {
  final String id;
  final String userId;
  final String typ;
  final double betrag;
  final String? kategorie;
  final String? beschreibung;
  final DateTime datum;
  final String? projektId;
  final String? kundeId;
  final DateTime createdAt;

  static const einnahmeKategorien = ['Auftrag', 'Verkauf Prints', 'Lizenz', 'Workshop', 'Sonstiges'];
  static const ausgabeKategorien = [
    'Equipment',
    'Software',
    'Reisekosten',
    'Location',
    'Versicherung',
    'Marketing',
    'Steuern',
    'Sonstiges',
  ];

  FinanzEintrag({
    this.id = '',
    this.userId = '',
    required this.typ,
    required this.betrag,
    this.kategorie,
    this.beschreibung,
    required this.datum,
    this.projektId,
    this.kundeId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get istEinnahme => typ == 'einnahme';

  factory FinanzEintrag.fromJson(Map<String, dynamic> json) => FinanzEintrag(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        typ: json['typ'] as String,
        betrag: (json['betrag'] as num).toDouble(),
        kategorie: json['kategorie'] as String?,
        beschreibung: json['beschreibung'] as String?,
        datum: DateTime.parse(json['datum'] as String),
        projektId: json['projekt_id'] as String?,
        kundeId: json['kunde_id'] as String?,
        createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String).toLocal(),
      );

  Map<String, dynamic> toJson() => {
        'typ': typ,
        'betrag': betrag,
        'kategorie': kategorie,
        'beschreibung': beschreibung,
        'datum': datum.toIso8601String().substring(0, 10),
        'projekt_id': projektId,
        'kunde_id': kundeId,
      };

  FinanzEintrag copyWith({
    String? id,
    String? userId,
    String? typ,
    double? betrag,
    String? kategorie,
    String? beschreibung,
    DateTime? datum,
    String? projektId,
    String? kundeId,
    DateTime? createdAt,
  }) =>
      FinanzEintrag(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        typ: typ ?? this.typ,
        betrag: betrag ?? this.betrag,
        kategorie: kategorie ?? this.kategorie,
        beschreibung: beschreibung ?? this.beschreibung,
        datum: datum ?? this.datum,
        projektId: projektId ?? this.projektId,
        kundeId: kundeId ?? this.kundeId,
        createdAt: createdAt ?? this.createdAt,
      );
}
