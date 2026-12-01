class ContentPlanItem {
  final String id;
  final String userId;
  final String titel;
  final String plattform;
  final String format;
  final String status;
  final DateTime? geplantFuer;
  final String? caption;
  final String? hashtags;
  final String? projektId;
  final String? kundeId;
  final String? notizen;
  final String? postUrl;
  final String? kalenderId;
  final String? medienPfad;
  final String? medienTyp; // video | bild
  final bool autoVeroeffentlichen;
  final String?
      publishStatus; // wartet | verarbeitung | ok | fehler (nur vom Server gesetzt)
  final String? publishFehler;
  final DateTime createdAt;

  static const Map<String, String> plattformLabels = {
    'instagram': 'Instagram',
    'tiktok': 'TikTok',
    'youtube': 'YouTube',
    'sonstige': 'Sonstige',
  };

  static const Map<String, String> formatLabels = {
    'reel': 'Reel',
    'karussell': 'Karussell',
    'foto': 'Foto',
    'video': 'Video',
    'story': 'Story',
    'sonstige': 'Sonstige',
  };

  static const Map<String, String> statusLabels = {
    'idee': 'Idee',
    'geplant': 'Geplant',
    'produziert': 'Produziert',
    'veroeffentlicht': 'Veröffentlicht',
  };

  ContentPlanItem({
    this.id = '',
    this.userId = '',
    required this.titel,
    this.plattform = 'instagram',
    this.format = 'reel',
    this.status = 'idee',
    this.geplantFuer,
    this.caption,
    this.hashtags,
    this.projektId,
    this.kundeId,
    this.notizen,
    this.postUrl,
    this.kalenderId,
    this.medienPfad,
    this.medienTyp,
    this.autoVeroeffentlichen = false,
    this.publishStatus,
    this.publishFehler,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory ContentPlanItem.fromJson(Map<String, dynamic> json) =>
      ContentPlanItem(
        id: json['id'] as String? ?? '',
        userId: json['user_id'] as String? ?? '',
        titel: json['titel'] as String,
        plattform: json['plattform'] as String? ?? 'instagram',
        format: json['format'] as String? ?? 'reel',
        status: json['status'] as String? ?? 'idee',
        geplantFuer: json['geplant_fuer'] == null
            ? null
            : DateTime.parse(json['geplant_fuer'] as String).toLocal(),
        caption: json['caption'] as String?,
        hashtags: json['hashtags'] as String?,
        projektId: json['projekt_id'] as String?,
        kundeId: json['kunde_id'] as String?,
        notizen: json['notizen'] as String?,
        postUrl: json['post_url'] as String?,
        kalenderId: json['kalender_id'] as String?,
        medienPfad: json['medien_pfad'] as String?,
        medienTyp: json['medien_typ'] as String?,
        autoVeroeffentlichen: json['auto_veroeffentlichen'] as bool? ?? false,
        publishStatus: json['publish_status'] as String?,
        publishFehler: json['publish_fehler'] as String?,
        createdAt: json['created_at'] == null
            ? null
            : DateTime.parse(json['created_at'] as String).toLocal(),
      );

  /// id, user_id und created_at werden von DB/Service gesetzt.
  Map<String, dynamic> toJson() => {
        'titel': titel,
        'plattform': plattform,
        'format': format,
        'status': status,
        'geplant_fuer': geplantFuer?.toUtc().toIso8601String(),
        'caption': caption,
        'hashtags': hashtags,
        'projekt_id': projektId,
        'kunde_id': kundeId,
        'notizen': notizen,
        'post_url': postUrl,
        'kalender_id': kalenderId,
        'medien_pfad': medienPfad,
        'medien_typ': medienTyp,
        'auto_veroeffentlichen': autoVeroeffentlichen,
      };

  ContentPlanItem copyWith({
    String? id,
    String? userId,
    String? titel,
    String? plattform,
    String? format,
    String? status,
    DateTime? geplantFuer,
    String? caption,
    String? hashtags,
    String? projektId,
    String? kundeId,
    String? notizen,
    String? postUrl,
    String? kalenderId,
    String? medienPfad,
    String? medienTyp,
    bool? autoVeroeffentlichen,
    DateTime? createdAt,
  }) =>
      ContentPlanItem(
        id: id ?? this.id,
        userId: userId ?? this.userId,
        titel: titel ?? this.titel,
        plattform: plattform ?? this.plattform,
        format: format ?? this.format,
        status: status ?? this.status,
        geplantFuer: geplantFuer ?? this.geplantFuer,
        caption: caption ?? this.caption,
        hashtags: hashtags ?? this.hashtags,
        projektId: projektId ?? this.projektId,
        kundeId: kundeId ?? this.kundeId,
        notizen: notizen ?? this.notizen,
        postUrl: postUrl ?? this.postUrl,
        kalenderId: kalenderId ?? this.kalenderId,
        medienPfad: medienPfad ?? this.medienPfad,
        medienTyp: medienTyp ?? this.medienTyp,
        autoVeroeffentlichen: autoVeroeffentlichen ?? this.autoVeroeffentlichen,
        publishStatus: publishStatus,
        publishFehler: publishFehler,
        createdAt: createdAt ?? this.createdAt,
      );

  ContentPlanItem withoutKalender() => ContentPlanItem(
        titel: titel,
        plattform: plattform,
        format: format,
        status: status,
        geplantFuer: geplantFuer,
        caption: caption,
        hashtags: hashtags,
        projektId: projektId,
        kundeId: kundeId,
        notizen: notizen,
        postUrl: postUrl,
      );

  /// Leer, wenn alles für das automatische Veröffentlichen passt, sonst der Grund.
  static String? autoProblem({
    required String plattform,
    required String format,
    required String? medienPfad,
    required String? medienTyp,
    required DateTime? geplant,
    required DateTime jetzt,
  }) {
    if (plattform != 'instagram') return 'Nur für Instagram möglich.';
    if (!['reel', 'foto', 'story'].contains(format))
      return 'Nur für Reel, Foto und Story möglich.';
    if (medienPfad == null) return 'Laden Sie zuerst eine Datei hoch.';
    if (format == 'reel' && medienTyp != 'video')
      return 'Ein Reel braucht ein Video (MP4 oder MOV).';
    if (format == 'foto' && medienTyp != 'bild')
      return 'Ein Foto braucht ein JPEG-Bild.';
    if (geplant == null) return terminFehlt;
    if (!geplant.isAfter(jetzt)) return terminVergangen;
    return null;
  }

  static const terminFehlt = 'Legen Sie einen Termin fest.';
  static const terminVergangen = 'Der Termin muss in der Zukunft liegen.';
}
