class CalendarItem {
  static const List<String> csvHeader = [
    'id',
    'typ',
    'titel',
    'datum_zeit',
    'erledigt',
  ];

  final String id;
  final String userId;
  final String? projektId;
  final String typ;
  final String titel;
  final DateTime datumZeit;
  final bool erledigt;
  final DateTime createdAt;
  final String? googleEventId;

  CalendarItem({
    this.id = '',
    this.userId = '',
    this.projektId,
    this.typ = 'task',
    required this.titel,
    required this.datumZeit,
    this.erledigt = false,
    DateTime? createdAt,
    this.googleEventId,
  }) : createdAt = createdAt ?? DateTime.now();

  factory CalendarItem.fromJson(Map<String, dynamic> json) => CalendarItem(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        projektId: json['projekt_id'] as String?,
        typ: json['typ'] as String? ?? 'task',
        titel: json['titel'] as String? ?? '',
        datumZeit: (DateTime.tryParse(json['datum_zeit'] as String? ?? '') ??
                DateTime.now())
            .toLocal(),
        erledigt: json['erledigt'] as bool? ?? false,
        createdAt: json['created_at'] == null
            ? null
            : DateTime.parse(json['created_at'] as String),
        googleEventId: json['google_event_id'] as String?,
      );

  /// id, user_id und created_at werden von DB/Service gesetzt.
  Map<String, dynamic> toJson() => {
        'projekt_id': projektId,
        'typ': typ,
        'titel': titel,
        'datum_zeit': datumZeit.toUtc().toIso8601String(),
        'erledigt': erledigt,
      };

  List<dynamic> toCsvRow() => [
        id,
        typ,
        titel,
        datumZeit.toIso8601String(),
        erledigt ? 'true' : 'false',
      ];

  factory CalendarItem.fromCsvRow(List<dynamic> row) {
    String at(int i) => i < row.length ? (row[i]?.toString().trim() ?? '') : '';
    final typValue = at(1);
    final erledigtValue = at(4).toLowerCase();
    return CalendarItem(
      id: at(0),
      typ: typValue.isEmpty ? 'task' : typValue,
      titel: at(2),
      datumZeit: DateTime.tryParse(at(3)) ?? DateTime.now(),
      erledigt: erledigtValue == 'true' || erledigtValue == '1',
    );
  }

  CalendarItem copyWith({
    String? id,
    String? userId,
    String? projektId,
    String? typ,
    String? titel,
    DateTime? datumZeit,
    bool? erledigt,
    DateTime? createdAt,
    String? googleEventId,
  }) =>
      CalendarItem(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        projektId: projektId ?? this.projektId,
        typ: typ ?? this.typ,
        titel: titel ?? this.titel,
        datumZeit: datumZeit ?? this.datumZeit,
        erledigt: erledigt ?? this.erledigt,
        createdAt: createdAt ?? this.createdAt,
        googleEventId: googleEventId ?? this.googleEventId,
      );
}
