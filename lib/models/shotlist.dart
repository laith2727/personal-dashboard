import 'dart:math';

String _neueId() {
  final r = Random.secure();
  return List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
}

/// Eine Einstellung der Shotlist. Liegt als Liste im Projekt (`shotlist_daten`).
class ShotlistScene {
  /// Dauerhafte Kennung, an der das Storyboard-Bild hängt.
  final String id;
  final int szeneNummer;
  final String szene, einstellungsGroesse, perspektive, kameraBewegung, objektiv, kamera, bildrate, ort;
  final String beschreibung, audioSfx, notizen;

  /// Geplante Minuten für Aufbau und Aufnahme.
  final int dauer;

  /// muss | soll | kann
  final String prio;
  final bool istErledigt;

  ShotlistScene({
    String? id,
    this.szeneNummer = 0,
    this.szene = '',
    this.einstellungsGroesse = '',
    this.perspektive = '',
    this.kameraBewegung = '',
    this.objektiv = '',
    this.kamera = '',
    this.bildrate = '',
    this.ort = '',
    this.beschreibung = '',
    this.audioSfx = '',
    this.notizen = '',
    this.dauer = 0,
    this.prio = 'soll',
    this.istErledigt = false,
  }) : id = id == null || id.isEmpty ? _neueId() : id;

  static const prioLabels = {'muss': 'Muss', 'soll': 'Soll', 'kann': 'Kann'};

  factory ShotlistScene.fromJson(Map<String, dynamic> json) {
    String t(String k) => json[k] as String? ?? '';
    return ShotlistScene(
      id: json['id'] as String?,
      szeneNummer: (json['szene_nummer'] as num?)?.toInt() ?? 0,
      szene: t('szene'),
      einstellungsGroesse: t('einstellungs_groesse'),
      perspektive: t('perspektive'),
      kameraBewegung: t('kamera_bewegung'),
      objektiv: t('objektiv'),
      kamera: t('kamera'),
      bildrate: t('bildrate'),
      ort: t('ort'),
      beschreibung: t('beschreibung'),
      audioSfx: t('audio_sfx'),
      notizen: t('notizen'),
      dauer: (json['dauer'] as num?)?.toInt() ?? 0,
      prio: prioLabels.containsKey(json['prio']) ? json['prio'] as String : 'soll',
      istErledigt: json['ist_erledigt'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'szene_nummer': szeneNummer,
        'szene': szene,
        'einstellungs_groesse': einstellungsGroesse,
        'perspektive': perspektive,
        'kamera_bewegung': kameraBewegung,
        'objektiv': objektiv,
        'kamera': kamera,
        'bildrate': bildrate,
        'ort': ort,
        'beschreibung': beschreibung,
        'audio_sfx': audioSfx,
        'notizen': notizen,
        'dauer': dauer,
        'prio': prio,
        'ist_erledigt': istErledigt,
      };

  /// Mit [neueKennung] entsteht eine eigenständige Kopie.
  ShotlistScene copyWith({int? szeneNummer, bool? istErledigt, bool neueKennung = false}) => ShotlistScene.fromJson({
        ...toJson(),
        if (neueKennung) 'id': null,
        if (szeneNummer != null) 'szene_nummer': szeneNummer,
        if (istErledigt != null) 'ist_erledigt': istErledigt,
      });
}
