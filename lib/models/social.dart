class SocialPost {
  static const plattformLabels = {
    'instagram': 'Instagram',
    'tiktok': 'TikTok',
    'youtube': 'YouTube',
    'sonstige': 'Sonstige',
  };

  static const typLabels = {
    'reel': 'Reel',
    'foto': 'Foto',
    'karussell': 'Karussell',
    'video': 'Video',
    'story': 'Story',
    'sonstige': 'Sonstige',
  };

  final String id;
  final String userId;
  final String plattform;
  final String externeId;
  final String? url;
  final String typ;
  final String? caption;
  final List<String> hashtags;
  final DateTime veroeffentlichtAm;
  final int? views;
  final int? reach;
  final int? likes;
  final int? kommentare;
  final int? shares;
  final int? saves;
  final int? interaktionen;
  final double? dauerSekunden;
  final double? wiedergabeSekunden;
  final String? vorschauUrl;
  final String quelle;

  SocialPost({
    this.id = '',
    this.userId = '',
    required this.plattform,
    this.externeId = '',
    this.url,
    this.typ = 'sonstige',
    this.caption,
    this.hashtags = const [],
    required this.veroeffentlichtAm,
    this.views,
    this.reach,
    this.likes,
    this.kommentare,
    this.shares,
    this.saves,
    this.interaktionen,
    this.dauerSekunden,
    this.wiedergabeSekunden,
    this.vorschauUrl,
    this.quelle = 'manuell',
  });

  factory SocialPost.fromJson(Map<String, dynamic> j) {
    int? i(dynamic v) => (v as num?)?.toInt();
    double? d(dynamic v) => (v as num?)?.toDouble();
    return SocialPost(
      id: j['id'] as String? ?? '',
      userId: j['user_id'] as String? ?? '',
      plattform: j['plattform'] as String? ?? 'sonstige',
      externeId: j['externe_id'] as String? ?? '',
      url: j['url'] as String?,
      typ: j['typ'] as String? ?? 'sonstige',
      caption: j['caption'] as String?,
      hashtags: ((j['hashtags'] as List?) ?? const []).map((e) => e.toString()).toList(),
      veroeffentlichtAm:
          (DateTime.tryParse(j['veroeffentlicht_am'] as String? ?? '') ?? DateTime.now())
              .toLocal(),
      views: i(j['views']),
      reach: i(j['reach']),
      likes: i(j['likes']),
      kommentare: i(j['kommentare']),
      shares: i(j['shares']),
      saves: i(j['saves']),
      interaktionen: i(j['interaktionen']),
      dauerSekunden: d(j['dauer_sekunden']),
      wiedergabeSekunden: d(j['wiedergabe_sekunden']),
      vorschauUrl: j['vorschau_url'] as String?,
      quelle: j['quelle'] as String? ?? 'manuell',
    );
  }

  /// Für Upsert; user_id setzt der Service.
  Map<String, dynamic> toJson() => {
        'plattform': plattform,
        if (externeId.isNotEmpty) 'externe_id': externeId,
        'url': url,
        'typ': typ,
        'caption': caption,
        'hashtags': hashtags,
        'veroeffentlicht_am': veroeffentlichtAm.toUtc().toIso8601String(),
        'views': views,
        'reach': reach,
        'likes': likes,
        'kommentare': kommentare,
        'shares': shares,
        'saves': saves,
        'interaktionen': interaktionen,
        'dauer_sekunden': dauerSekunden,
        'wiedergabe_sekunden': wiedergabeSekunden,
        'vorschau_url': vorschauUrl,
        'quelle': quelle,
      };

  /// Interaktionen gesamt (Fallback: Summe der Einzelwerte).
  int get inter =>
      interaktionen ??
      ((likes ?? 0) + (kommentare ?? 0) + (shares ?? 0) + (saves ?? 0));

  /// Engagement-Rate in Prozent: bevorzugt auf Reichweite, sonst auf Views.
  double? get er {
    final basis = (reach ?? 0) > 0 ? reach! : ((views ?? 0) > 0 ? views! : 0);
    if (basis <= 0) return null;
    return inter / basis * 100;
  }

  bool get hatKennzahlen =>
      views != null || reach != null || likes != null || interaktionen != null;
}

class SocialTag {
  final String plattform;
  final DateTime tag;
  final int? follower;
  final int? followerZuwachs;
  final int? reach;
  final int? views;
  final int? profilaufrufe;
  final int? interaktionen;

  SocialTag({
    required this.plattform,
    required this.tag,
    this.follower,
    this.followerZuwachs,
    this.reach,
    this.views,
    this.profilaufrufe,
    this.interaktionen,
  });

  factory SocialTag.fromJson(Map<String, dynamic> j) {
    int? i(dynamic v) => (v as num?)?.toInt();
    return SocialTag(
      plattform: j['plattform'] as String? ?? 'instagram',
      tag: DateTime.tryParse(j['tag'] as String? ?? '') ?? DateTime.now(),
      follower: i(j['follower']),
      followerZuwachs: i(j['follower_zuwachs']),
      reach: i(j['reach']),
      views: i(j['views']),
      profilaufrufe: i(j['profilaufrufe']),
      interaktionen: i(j['interaktionen']),
    );
  }
}

class SocialPublikum {
  final String plattform;
  final String art; // land | stadt | alter | geschlecht
  final String schluessel;
  final double wert;

  SocialPublikum({
    required this.plattform,
    required this.art,
    required this.schluessel,
    required this.wert,
  });

  factory SocialPublikum.fromJson(Map<String, dynamic> j) => SocialPublikum(
        plattform: j['plattform'] as String? ?? 'instagram',
        art: j['art'] as String? ?? '',
        schluessel: j['schluessel'] as String? ?? '',
        wert: (j['wert'] as num?)?.toDouble() ?? 0,
      );
}
