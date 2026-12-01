class Vertrag {
  static const typLabels = {
    'foto_auftrag': 'Fotografie-Auftrag',
    'video_auftrag': 'Videoproduktion',
    'model_release': 'Model-Release',
    'property_release': 'Property-Release',
  };

  static const statusLabels = {
    'entwurf': 'Entwurf',
    'gesendet': 'Gesendet',
    'unterschrieben': 'Unterschrieben',
  };

  final String id;
  final String userId;
  final String typ;
  final String titel;
  final String? kundeId;
  final String? projektId;
  final String status;
  final String? parteiName;
  final String? ort;
  final String inhalt;
  final String? unterschriftGegenpartei;
  final String? unterschriftIch;
  final DateTime? unterschriebenAm;
  final DateTime createdAt;

  Vertrag({
    this.id = '',
    this.userId = '',
    required this.typ,
    required this.titel,
    this.kundeId,
    this.projektId,
    this.status = 'entwurf',
    this.parteiName,
    this.ort,
    this.inhalt = '',
    this.unterschriftGegenpartei,
    this.unterschriftIch,
    this.unterschriebenAm,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory Vertrag.fromJson(Map<String, dynamic> j) => Vertrag(
        id: j['id'] as String? ?? '',
        userId: j['user_id'] as String? ?? '',
        typ: j['typ'] as String? ?? 'foto_auftrag',
        titel: j['titel'] as String? ?? '',
        kundeId: j['kunde_id'] as String?,
        projektId: j['projekt_id'] as String?,
        status: j['status'] as String? ?? 'entwurf',
        parteiName: j['partei_name'] as String?,
        ort: j['ort'] as String?,
        inhalt: j['inhalt'] as String? ?? '',
        unterschriftGegenpartei: j['unterschrift_gegenpartei'] as String?,
        unterschriftIch: j['unterschrift_ich'] as String?,
        unterschriebenAm: j['unterschrieben_am'] == null
            ? null
            : DateTime.parse(j['unterschrieben_am'] as String).toLocal(),
        createdAt: j['created_at'] == null
            ? null
            : DateTime.parse(j['created_at'] as String),
      );

  Map<String, dynamic> toJson() => {
        'typ': typ,
        'titel': titel,
        'kunde_id': kundeId,
        'projekt_id': projektId,
        'status': status,
        'partei_name': parteiName,
        'ort': ort,
        'inhalt': inhalt,
        'unterschrift_gegenpartei': unterschriftGegenpartei,
        'unterschrift_ich': unterschriftIch,
        'unterschrieben_am': unterschriebenAm?.toUtc().toIso8601String(),
      };

  Vertrag copyWith({
    String? typ,
    String? titel,
    String? kundeId,
    String? projektId,
    String? status,
    String? parteiName,
    String? ort,
    String? inhalt,
    String? unterschriftGegenpartei,
    String? unterschriftIch,
    DateTime? unterschriebenAm,
    bool clearSignaturen = false,
  }) =>
      Vertrag(
        id: id,
        userId: userId,
        typ: typ ?? this.typ,
        titel: titel ?? this.titel,
        kundeId: kundeId ?? this.kundeId,
        projektId: projektId ?? this.projektId,
        status: status ?? this.status,
        parteiName: parteiName ?? this.parteiName,
        ort: ort ?? this.ort,
        inhalt: inhalt ?? this.inhalt,
        unterschriftGegenpartei: clearSignaturen
            ? null
            : (unterschriftGegenpartei ?? this.unterschriftGegenpartei),
        unterschriftIch:
            clearSignaturen ? null : (unterschriftIch ?? this.unterschriftIch),
        unterschriebenAm:
            clearSignaturen ? null : (unterschriebenAm ?? this.unterschriebenAm),
        createdAt: createdAt,
      );
}
