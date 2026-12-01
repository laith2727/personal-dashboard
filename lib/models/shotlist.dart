class ShotlistScene {
  final int szeneNummer;
  final String einstellungsGroesse;
  final String kameraBewegung;
  final String beschreibung;
  final String audioSfx;
  final bool istErledigt;

  const ShotlistScene({
    this.szeneNummer = 0,
    this.einstellungsGroesse = '',
    this.kameraBewegung = '',
    this.beschreibung = '',
    this.audioSfx = '',
    this.istErledigt = false,
  });

  factory ShotlistScene.fromJson(Map<String, dynamic> json) => ShotlistScene(
        szeneNummer: (json['szene_nummer'] as num?)?.toInt() ?? 0,
        einstellungsGroesse: json['einstellungs_groesse'] as String? ?? '',
        kameraBewegung: json['kamera_bewegung'] as String? ?? '',
        beschreibung: json['beschreibung'] as String? ?? '',
        audioSfx: json['audio_sfx'] as String? ?? '',
        istErledigt: json['ist_erledigt'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'szene_nummer': szeneNummer,
        'einstellungs_groesse': einstellungsGroesse,
        'kamera_bewegung': kameraBewegung,
        'beschreibung': beschreibung,
        'audio_sfx': audioSfx,
        'ist_erledigt': istErledigt,
      };

  ShotlistScene copyWith({
    int? szeneNummer,
    String? einstellungsGroesse,
    String? kameraBewegung,
    String? beschreibung,
    String? audioSfx,
    bool? istErledigt,
  }) =>
      ShotlistScene(
        szeneNummer: szeneNummer ?? this.szeneNummer,
        einstellungsGroesse: einstellungsGroesse ?? this.einstellungsGroesse,
        kameraBewegung: kameraBewegung ?? this.kameraBewegung,
        beschreibung: beschreibung ?? this.beschreibung,
        audioSfx: audioSfx ?? this.audioSfx,
        istErledigt: istErledigt ?? this.istErledigt,
      );
}
