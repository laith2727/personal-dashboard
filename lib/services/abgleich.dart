import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'google_abgleich.dart';
import 'google_direkt.dart';
import 'konto_sitzung.dart';
import 'local_db.dart';
import 'local_persistence_stub.dart' if (dart.library.io) 'local_persistence_io.dart' as persist;
import 'sync_crypto.dart';
import 'sync_transport.dart';
import 'zugang.dart';
import 'zugang_uebertragung.dart';

/// Gleicht den lokalen Stand mit der Datei am anderen Ort ab: holen, zusammenführen, bei Bedarf zurückschreiben.
/// Bei jedem Fehler (falsche Passphrase, beschädigte Datei) wird nichts hochgeladen.
Future<void> abgleichen(LocalDb db, SyncTransport transport, SyncCrypto? crypto) async {
  for (var versuch = 0; versuch < 3; versuch++) {
    final roh = await transport.download();
    var hochladen = true;
    if (roh != null) {
      final verschluesselt = SyncCrypto.istVerschluesselt(roh);
      if (verschluesselt && crypto == null) {
        throw const FormatException('Der Stand ist verschlüsselt. Tragen Sie die Passphrase ein.');
      }
      final r = await db.mergeJson(verschluesselt ? await crypto!.entschluesseln(roh) : roh);
      hochladen = r.fremdVeraltet || (crypto != null && !verschluesselt);
    }
    if (!hochladen) return;
    final stand = await db.snapshotJson();
    if (await transport.upload(crypto == null ? stand : await crypto.verschluesseln(stand))) return;
  }
  throw Exception('Der Abgleich wurde mehrfach unterbrochen. Er wird später wiederholt.');
}

/// Löscht die Daten dieses Geräts. Mit [ueberall] vorher auch in der Abgleich-Datei, damit andere Geräte nachziehen.
/// Schlägt das Hochladen fehl, bleibt auf diesem Gerät nichts halb gelöscht zurück: der Fehler wird weitergereicht.
Future<void> allesLoeschen(LocalDb db, {SyncTransport? ueberall, SyncCrypto? crypto}) async {
  if (ueberall != null) {
    await abgleichen(db, ueberall, crypto); // zuerst alles holen, damit auch fremde Einträge gelöscht werden
    await db.deleteAll();
    await abgleichen(db, ueberall, crypto);
  }
  await db.wipe();
}

class AbgleichEinstellung {
  const AbgleichEinstellung({
    this.art = 'aus',
    this.ordner = '',
    this.url = '',
    this.benutzer = '',
    this.passwort = '',
    this.passphrase = '',
  });

  /// aus | google | ordner | webdav
  final String art;
  final String ordner, url, benutzer, passwort, passphrase;

  factory AbgleichEinstellung.fromJson(Map<String, dynamic> j) => AbgleichEinstellung(
        art: j['art'] as String? ?? 'aus',
        ordner: j['ordner'] as String? ?? '',
        url: j['url'] as String? ?? '',
        benutzer: j['benutzer'] as String? ?? '',
        passwort: j['passwort'] as String? ?? '',
        passphrase: j['passphrase'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'art': art,
        'ordner': ordner,
        'url': url,
        'benutzer': benutzer,
        'passwort': passwort,
        'passphrase': passphrase,
      };

  /// Leer, wenn vollständig, sonst der Grund.
  String? get problem {
    if (art == 'ordner' && ordner.isEmpty) return 'Wählen Sie einen Ordner.';
    if (art == 'webdav') {
      if (!url.startsWith('https://')) return 'Die Server-Adresse muss mit https:// beginnen.';
      if (benutzer.isEmpty || passwort.isEmpty) return 'Benutzer und Passwort fehlen.';
    }
    if (art != 'aus' && passphrase.isNotEmpty && passphrase.length < 8) {
      return 'Die Passphrase braucht mindestens 8 Zeichen.';
    }
    return null;
  }

  SyncTransport? transport() => switch (art) {
        'google' => GoogleDriveAbgleich(),
        'ordner' => ordnerTransport(ordner),
        'webdav' => WebDavTransport(url, benutzer, passwort),
        _ => null,
      };
}

class AbgleichStatus {
  const AbgleichStatus({this.laeuft = false, this.zuletzt, this.fehler});
  final bool laeuft;
  final DateTime? zuletzt;
  final String? fehler;
}

/// Läuft in der lokalen Version im Hintergrund: beim Start, nach Änderungen und jede Minute.
class Abgleich {
  Abgleich._();
  static final instance = Abgleich._();

  // shortcut: Zugangsdaten liegen unverschlüsselt in der Programmdaten-Datei; für höhere Ansprüche den Schlüsselbund nutzen.
  var _speicher = persist.createPersistence('abgleich_einstellung.json');
  bool _gestartet = false;
  final status = ValueNotifier<AbgleichStatus>(const AbgleichStatus());
  AbgleichEinstellung einstellung = const AbgleichEinstellung();
  SyncCrypto? _crypto;
  Timer? _verzoegert;
  bool _laeuft = false;

  /// Wird nach jedem gelungenen Abgleich gerufen.
  static Future<void> Function()? nachAbgleich;

  /// Die Schlüssel gehen nur in den privaten App-Bereich von Google Drive oder verschlüsselt mit.
  bool get schluesselMit => einstellung.art == 'google' || (einstellung.art != 'aus' && _crypto != null);

  /// Anderes Konto auf diesem Gerät: dessen Einstellung laden; der Abgleich läuft damit weiter.
  Future<void> kontoGewechselt(String zusatz) async {
    _verzoegert?.cancel();
    while (_laeuft) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    _speicher = persist.createPersistence('abgleich_einstellung$zusatz.json');
    _setze(const AbgleichEinstellung());
    status.value = const AbgleichStatus();
    await start();
  }

  Future<void> start() async {
    try {
      final roh = await _speicher.load();
      if (roh != null) _setze(AbgleichEinstellung.fromJson(jsonDecode(roh) as Map<String, dynamic>));
    } catch (e) {
      status.value = AbgleichStatus(fehler: 'Die Abgleich-Einstellung ist nicht lesbar: $e');
    }
    if (_gestartet) return;
    _gestartet = true;
    _hoere();
    Timer.periodic(const Duration(minutes: 1), (_) => jetzt(vomTakt: true));
    await jetzt();
  }

  LocalDb? _gehoert;

  /// Änderungen der aktuellen Datenbank lösen den Abgleich aus (auch nach einem Kontowechsel).
  void _hoere() {
    if (identical(_gehoert, LocalDb.instance)) return;
    _gehoert = LocalDb.instance;
    LocalDb.instance.changes.listen((_) {
      if (!identical(_gehoert, LocalDb.instance)) return;
      _verzoegert?.cancel();
      _verzoegert = Timer(const Duration(seconds: 5), jetzt);
    });
  }

  void _setze(AbgleichEinstellung e) {
    einstellung = e;
    _crypto = e.passphrase.isEmpty ? null : SyncCrypto(e.passphrase);
  }

  Future<void> speichern(AbgleichEinstellung e, {bool insKonto = true}) async {
    _setze(e);
    await _speicher.save(jsonEncode(e.toJson()));
    if (insKonto) {
      try {
        await KontoSitzung.sichern();
      } catch (_) {} // ohne Netz bleibt die Einstellung auf dem Gerät
    }
  }

  Future<void> kontoLoeschen({required bool ueberall}) async {
    _verzoegert?.cancel();
    while (_laeuft) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    _laeuft = true; // kein Abgleich während des Löschens
    try {
      await allesLoeschen(LocalDb.instance, ueberall: ueberall ? einstellung.transport() : null, crypto: _crypto);
      await Zugang.loeschen();
      await speichern(const AbgleichEinstellung());
      await speichern(const AbgleichEinstellung()); // auch die Sicherungskopie mit den Zugangsdaten leeren
      status.value = const AbgleichStatus();
    } finally {
      _verzoegert?.cancel();
      _laeuft = false;
    }
  }

  /// [vomTakt]: der Minutentakt; Google Drive wird dabei nur alle zehn Minuten abgefragt.
  Future<void> jetzt({bool vomTakt = false}) async {
    if (_gestartet) _hoere();
    if (_laeuft || einstellung.art == 'aus' || einstellung.problem != null) return;
    final zuletzt = status.value.zuletzt;
    if (vomTakt &&
        einstellung.art == 'google' &&
        zuletzt != null &&
        DateTime.now().difference(zuletzt).inMinutes < 10) {
      return;
    }
    _laeuft = true;
    status.value = AbgleichStatus(laeuft: true, zuletzt: status.value.zuletzt);
    try {
      final db = LocalDb.instance;
      await mitZugaengen(db, () => abgleichen(db, einstellung.transport()!, _crypto),
          erlaubt: schluesselMit);
      try {
        await nachAbgleich?.call();
      } catch (_) {} // die Daten sind abgeglichen; die Anzeige holt es beim nächsten Mal
      status.value = AbgleichStatus(zuletzt: DateTime.now());
    } catch (e) {
      status.value = AbgleichStatus(
        zuletzt: status.value.zuletzt,
        fehler: GoogleDirekt.fehlertext(e),
      );
    } finally {
      _laeuft = false;
    }
  }
}
