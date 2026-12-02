import 'dart:convert';

class Position {
  final String beschreibung;
  final double menge;
  final double einzelpreis;

  Position({this.beschreibung = '', this.menge = 1.0, this.einzelpreis = 0.0});

  double get summe => menge * einzelpreis;

  factory Position.fromJson(Map<String, dynamic> json) => Position(
        beschreibung: json['beschreibung'] as String? ?? '',
        menge: (json['menge'] as num?)?.toDouble() ?? 1.0,
        einzelpreis: (json['einzelpreis'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> toJson() => {
        'beschreibung': beschreibung,
        'menge': menge,
        'einzelpreis': einzelpreis,
      };

  Position copyWith({String? beschreibung, double? menge, double? einzelpreis}) => Position(
        beschreibung: beschreibung ?? this.beschreibung,
        menge: menge ?? this.menge,
        einzelpreis: einzelpreis ?? this.einzelpreis,
      );
}

class Dokument {
  final String id;
  final String userId;
  final String typ;
  final String nummer;
  final String? kundeId;
  final String? projektId;
  final String status;
  final DateTime datum;
  final DateTime? faelligAm;
  final List<Position> positionen;
  final double ustSatz;
  final int mahnstufe;
  final String? notizen;
  final DateTime createdAt;

  static const statusLabels = {
    'entwurf': 'Entwurf',
    'gesendet': 'Gesendet',
    'angenommen': 'Angenommen',
    'abgelehnt': 'Abgelehnt',
    'bezahlt': 'Bezahlt',
    'storniert': 'Storniert',
  };

  Dokument({
    this.id = '',
    this.userId = '',
    required this.typ,
    required this.nummer,
    this.kundeId,
    this.projektId,
    this.status = 'entwurf',
    required this.datum,
    this.faelligAm,
    this.positionen = const [],
    this.ustSatz = 0.0,
    this.mahnstufe = 0,
    this.notizen,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  double get netto => positionen.fold<double>(0.0, (sum, p) => sum + p.summe);

  double get ust => netto * ustSatz / 100;

  double get brutto => netto + ust;

  /// Verschickt und noch nicht bezahlt. Entwürfe zählen nirgends als offen.
  bool get offen => typ == 'rechnung' && status == 'gesendet';

  factory Dokument.fromJson(Map<String, dynamic> json) => Dokument(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        typ: json['typ'] as String,
        nummer: json['nummer'] as String,
        kundeId: json['kunde_id'] as String?,
        projektId: json['projekt_id'] as String?,
        status: json['status'] as String? ?? 'entwurf',
        datum: DateTime.parse(json['datum'] as String),
        faelligAm: json['faellig_am'] == null ? null : DateTime.parse(json['faellig_am'] as String),
        positionen: _parsePositionen(json['positionen']),
        mahnstufe: (json['mahnstufe'] as num?)?.toInt() ?? 0,
        ustSatz: (json['ust_satz'] as num?)?.toDouble() ?? 0.0,
        notizen: json['notizen'] as String?,
        createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String).toLocal(),
      );

  static List<Position> _parsePositionen(dynamic raw) {
    final list = raw is String ? jsonDecode(raw) as List<dynamic> : ((raw ?? const []) as List<dynamic>);
    return list.map((e) => Position.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  }

  Map<String, dynamic> toJson() => {
        'typ': typ,
        'nummer': nummer,
        'kunde_id': kundeId,
        'projekt_id': projektId,
        'status': status,
        'datum': datum.toIso8601String().substring(0, 10),
        'faellig_am': faelligAm?.toIso8601String().substring(0, 10),
        'positionen': positionen.map((p) => p.toJson()).toList(),
        'ust_satz': ustSatz,
        'mahnstufe': mahnstufe,
        'notizen': notizen,
      };

  Dokument copyWith({
    String? id,
    String? userId,
    String? typ,
    String? nummer,
    String? kundeId,
    String? projektId,
    String? status,
    DateTime? datum,
    DateTime? faelligAm,
    List<Position>? positionen,
    double? ustSatz,
    int? mahnstufe,
    String? notizen,
    DateTime? createdAt,
  }) =>
      Dokument(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        typ: typ ?? this.typ,
        nummer: nummer ?? this.nummer,
        kundeId: kundeId ?? this.kundeId,
        projektId: projektId ?? this.projektId,
        status: status ?? this.status,
        datum: datum ?? this.datum,
        faelligAm: faelligAm ?? this.faelligAm,
        positionen: positionen ?? this.positionen,
        ustSatz: ustSatz ?? this.ustSatz,
        mahnstufe: mahnstufe ?? this.mahnstufe,
        notizen: notizen ?? this.notizen,
        createdAt: createdAt ?? this.createdAt,
      );
}
