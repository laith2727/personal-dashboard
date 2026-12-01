class CalendarItem {
  static const List<String> csvHeader = [
    'id',
    'typ',
    'titel',
    'datum_zeit',
    'erledigt',
    'ende',
    'ort',
    'notizen',
    'ganztaegig',
  ];

  final String id;
  final String userId;
  final String? projektId;
  final String? kundeId;
  final String typ;
  final String titel;
  final DateTime datumZeit;
  final DateTime? ende;
  final bool ganztaegig;
  final String? ort;
  final String? notizen;
  final bool erledigt;
  final DateTime createdAt;
  final String? googleEventId;

  CalendarItem({
    this.id = '',
    this.userId = '',
    this.projektId,
    this.kundeId,
    this.typ = 'task',
    required this.titel,
    required this.datumZeit,
    this.ende,
    this.ganztaegig = false,
    this.ort,
    this.notizen,
    this.erledigt = false,
    DateTime? createdAt,
    this.googleEventId,
  }) : createdAt = createdAt ?? DateTime.now();

  static DateTime _read(String? v, bool ganztaegig) {
    final d = DateTime.tryParse(v ?? '') ?? DateTime.now();
    return ganztaegig ? DateTime(d.toUtc().year, d.toUtc().month, d.toUtc().day) : d.toLocal();
  }

  static String _write(DateTime d, bool ganztaegig) => ganztaegig
      ? DateTime.utc(d.year, d.month, d.day).toIso8601String()
      : d.toUtc().toIso8601String();

  factory CalendarItem.fromJson(Map<String, dynamic> json) {
    final gz = json['ganztaegig'] as bool? ?? false;
    return CalendarItem._fromJson(json, gz);
  }

  factory CalendarItem._fromJson(Map<String, dynamic> json, bool gz) => CalendarItem(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        projektId: json['projekt_id'] as String?,
        kundeId: json['kunde_id'] as String?,
        typ: json['typ'] as String? ?? 'task',
        titel: json['titel'] as String? ?? '',
        datumZeit: _read(json['datum_zeit'] as String?, gz),
        ende: json['ende'] == null ? null : _read(json['ende'] as String?, gz),
        ganztaegig: gz,
        ort: json['ort'] as String?,
        notizen: json['notizen'] as String?,
        erledigt: json['erledigt'] as bool? ?? false,
        createdAt: json['created_at'] == null
            ? null
            : DateTime.parse(json['created_at'] as String),
        googleEventId: json['google_event_id'] as String?,
      );

  /// id, user_id und created_at werden von DB/Service gesetzt.
  Map<String, dynamic> toJson() => {
        'projekt_id': projektId,
        'kunde_id': kundeId,
        'typ': typ,
        'titel': titel,
        'datum_zeit': _write(datumZeit, ganztaegig),
        'ende': ende == null ? null : _write(ende!, ganztaegig),
        'ganztaegig': ganztaegig,
        'ort': (ort ?? '').trim().isEmpty ? null : ort!.trim(),
        'notizen': (notizen ?? '').trim().isEmpty ? null : notizen!.trim(),
        'erledigt': erledigt,
      };

  List<dynamic> toCsvRow() => [
        id,
        typ,
        titel,
        datumZeit.toIso8601String(),
        erledigt ? 'true' : 'false',
        ende?.toIso8601String() ?? '',
        ort ?? '',
        notizen ?? '',
        ganztaegig ? 'true' : 'false',
      ];

  factory CalendarItem.fromCsvRow(List<dynamic> row) {
    String at(int i) => i < row.length ? (row[i]?.toString().trim() ?? '') : '';
    bool yes(String s) => s.toLowerCase() == 'true' || s == '1';
    final endeText = at(5);
    return CalendarItem(
      id: at(0),
      typ: at(1) == 'event' ? 'event' : 'task',
      titel: at(2),
      datumZeit: DateTime.tryParse(at(3)) ?? DateTime.now(),
      erledigt: yes(at(4)),
      ende: endeText.isEmpty ? null : DateTime.tryParse(endeText),
      ort: at(6).isEmpty ? null : at(6),
      notizen: at(7).isEmpty ? null : at(7),
      ganztaegig: yes(at(8)),
    );
  }

  CalendarItem copyWith({
    String? id,
    String? userId,
    String? projektId,
    String? kundeId,
    String? typ,
    String? titel,
    DateTime? datumZeit,
    DateTime? ende,
    bool? ganztaegig,
    String? ort,
    String? notizen,
    bool? erledigt,
    DateTime? createdAt,
    String? googleEventId,
    bool clearProjekt = false,
    bool clearKunde = false,
    bool clearEnde = false,
  }) =>
      CalendarItem(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        projektId: clearProjekt ? null : (projektId ?? this.projektId),
        kundeId: clearKunde ? null : (kundeId ?? this.kundeId),
        typ: typ ?? this.typ,
        titel: titel ?? this.titel,
        datumZeit: datumZeit ?? this.datumZeit,
        ende: clearEnde ? null : (ende ?? this.ende),
        ganztaegig: ganztaegig ?? this.ganztaegig,
        ort: ort ?? this.ort,
        notizen: notizen ?? this.notizen,
        erledigt: erledigt ?? this.erledigt,
        createdAt: createdAt ?? this.createdAt,
        googleEventId: googleEventId ?? this.googleEventId,
      );
}
