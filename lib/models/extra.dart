/// Kleine Dinge ohne eigene Tabelle: Links, Textbausteine, Ziele, Serien, Belege, Bilder.
class Extra {
  Extra({this.id = '', required this.art, this.bezug, this.daten = const {}, this.createdAt});

  final String id;
  final String art;

  /// Kennung des Eintrags, zu dem es gehört (Projekt, Buchung), sonst null.
  final String? bezug;
  final Map<String, dynamic> daten;
  final DateTime? createdAt;

  String text(String k) => daten[k] as String? ?? '';
  num zahl(String k) => daten[k] as num? ?? 0;

  factory Extra.fromJson(Map<String, dynamic> j) => Extra(
        id: j['id'] as String? ?? '',
        art: j['art'] as String? ?? '',
        bezug: j['bezug'] as String?,
        daten: Map<String, dynamic>.from(j['daten'] as Map? ?? const {}),
        createdAt: DateTime.tryParse(j['created_at'] as String? ?? ''),
      );
}
