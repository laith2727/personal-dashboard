class Zeit {
  final String id;
  final String userId;
  final String? kundeId;
  final String? projektId;
  final String? beschreibung;
  final DateTime start;
  final DateTime? ende;
  final double? stundensatz;
  final String? abgerechnet;
  final DateTime createdAt;

  Zeit({
    this.id = '',
    this.userId = '',
    this.kundeId,
    this.projektId,
    this.beschreibung,
    required this.start,
    this.ende,
    this.stundensatz,
    this.abgerechnet,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Duration get dauer => (ende ?? DateTime.now()).difference(start);

  bool get laeuft => ende == null;

  double get betrag => stundensatz == null ? 0.0 : dauer.inSeconds / 3600 * stundensatz!;

  factory Zeit.fromJson(Map<String, dynamic> json) => Zeit(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        kundeId: json['kunde_id'] as String?,
        projektId: json['projekt_id'] as String?,
        beschreibung: json['beschreibung'] as String?,
        start: DateTime.parse(json['start'] as String).toLocal(),
        ende: json['ende'] == null ? null : DateTime.parse(json['ende'] as String).toLocal(),
        abgerechnet: json['abgerechnet'] as String?,
        stundensatz: (json['stundensatz'] as num?)?.toDouble(),
        createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String).toLocal(),
      );

  Map<String, dynamic> toJson() => {
        'abgerechnet': abgerechnet,
        'kunde_id': kundeId,
        'projekt_id': projektId,
        'beschreibung': beschreibung,
        'start': start.toUtc().toIso8601String(),
        'ende': ende?.toUtc().toIso8601String(),
        'stundensatz': stundensatz,
      };

  Zeit copyWith({
    String? id,
    String? userId,
    String? kundeId,
    String? projektId,
    String? beschreibung,
    DateTime? start,
    DateTime? ende,
    double? stundensatz,
    DateTime? createdAt,
    String? abgerechnet,
  }) =>
      Zeit(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        kundeId: kundeId ?? this.kundeId,
        projektId: projektId ?? this.projektId,
        beschreibung: beschreibung ?? this.beschreibung,
        start: start ?? this.start,
        ende: ende ?? this.ende,
        abgerechnet: abgerechnet ?? this.abgerechnet,
        stundensatz: stundensatz ?? this.stundensatz,
        createdAt: createdAt ?? this.createdAt,
      );
}
