import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/betrieb.dart';
import '../models/customer.dart';
import '../models/dokument.dart';
import '../models/profil.dart';
import '../models/vertrag.dart';
import 'konto_sitzung.dart';
import 'nachweis.dart';
import 'pdf_helper.dart';
import 'supabase_service.dart';
import 'unterschriften.dart';

/// Links für Kunden. Was der Kunde sieht, liegt bis zur Antwort beim Server (Tabelle `kundenlinks`);
/// seine Antwort holt die App ab, trägt sie in die eigenen Daten ein und löscht die Zeile.
class Kundenlink {
  Kundenlink._();

  /// Braucht ein Konto: ohne Server gibt es keine Adresse, die der Kunde öffnen kann.
  static bool get moeglich =>
      (Betrieb.konto && KontoSitzung.nutzer != null) || (!Betrieb.lokal && SupabaseService.currentUser != null);

  static SupabaseQueryBuilder get _tabelle => Supabase.instance.client.from('kundenlinks');

  /// Zählt hoch, sobald Antworten eingetragen wurden; Ansichten laden dann neu.
  static final neu = ValueNotifier<int>(0);

  /// Was zuletzt angekommen ist, zum Anzeigen.
  static void Function(String text)? melde;

  static String kennung([int laenge = 22]) {
    const zeichen = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(laenge, (_) => zeichen[r.nextInt(zeichen.length)]).join();
  }

  static Future<String> _anlegen(String art, String bezug, Map<String, dynamic> inhalt,
      {int laenge = 22, Duration? gueltig = const Duration(days: 30)}) async {
    final id = kennung(laenge);
    // ein neuer Link ersetzt den alten, unbeantworteten
    await zurueckziehen(art, bezug);
    await _tabelle.insert({
      'id': id,
      'art': art,
      'bezug': bezug,
      'inhalt': inhalt,
      if (gueltig != null) 'laeuft_ab': DateTime.now().toUtc().add(gueltig).toIso8601String(),
    });
    return id;
  }

  static Future<void> zurueckziehen(String art, String bezug) async {
    var q = _tabelle.delete().eq('art', art).eq('bezug', bezug);
    // beantwortete bleiben, bis sie abgeholt sind
    if (art != 'galerie') q = q.isFilter('beantwortet_at', null);
    await q;
  }

  static String _seite(String id) => '${Betrieb.webAdresse}/kunde.html#t=$id';

  static String absender(Profil p) => (p.firmenname ?? '').isNotEmpty ? p.firmenname! : p.inhaber ?? '';

  static Future<String> kontakt(Customer c, Profil p) async =>
      _seite(await _anlegen('kontakt', c.id, {'von': absender(p), 'name': c.name}));

  static Future<String> _zumUnterschreiben(
      String bezug, Profil p, String titel, Uint8List pdf, String stand) async {
    final seiten = <String>[];
    await for (final s in Printing.raster(pdf, dpi: 110)) {
      if (seiten.length == 10) throw Exception('Für einen Link ist das Dokument zu lang (höchstens 10 Seiten).');
      seiten.add(base64Encode(await s.toPng()));
    }
    return _seite(await _anlegen('rechnung', bezug, {'von': absender(p), 'titel': titel, 'seiten': seiten, 'stand': stand}));
  }

  static Future<String> rechnung(Dokument d, Profil p, Customer? k) async {
    final betrag = NumberFormat.currency(locale: 'de_DE', symbol: '€').format(p.kleinunternehmer ? d.netto : d.brutto);
    return _zumUnterschreiben(d.id, p, '${d.typ == 'rechnung' ? 'Rechnung' : 'Angebot'} ${d.nummer} über $betrag',
        await PdfHelper.build(d, p, k), Unterschriften.stand(d));
  }

  /// Der unterschriebene Inhalt eines Vertrags; ändert er sich, gilt eine offene Unterschrift nicht.
  static String vertragStand(Vertrag v) => jsonEncode([v.typ, v.titel, v.parteiName, v.ort, v.inhalt]);

  static Future<String> vertrag(Vertrag v, Profil p, Customer? k) async =>
      _zumUnterschreiben('vertrag:${v.id}', p, v.titel, await PdfHelper.buildVertrag(v, p, k), vertragStand(v));

  static Future<String> nachweis(Nachweis n, Profil p, Customer? k) async =>
      _zumUnterschreiben('nachweis:${n.id}', p, n.titel, await n.pdf(p, k), '');

  /// Kurzer Link auf die eigene Galerieseite; [fragment] ist alles hinter dem # des langen Links.
  static Future<String> galerie(String galerieId, String fragment) async =>
      '${Betrieb.webAdresse}/g.html#${await _anlegen('galerie', galerieId, {'fragment': fragment}, laenge: 10, gueltig: null)}';

  /// Was der Kunde eingetragen hat, ersetzt die Felder; leer Gelassenes bleibt, wie es war.
  static Customer mitAngaben(Customer c, Map<String, dynamic> a) {
    String? w(String feld, String? alt) {
      final t = '${a[feld] ?? ''}'.trim();
      return t.isEmpty ? alt : t;
    }

    return Customer(
      id: c.id,
      userId: c.userId,
      name: w('name', c.name)!,
      unternehmen: w('unternehmen', c.unternehmen),
      instagramHandle: w('instagram', c.instagramHandle)?.replaceFirst('@', ''),
      email: w('email', c.email),
      telefon: w('telefon', c.telefon),
      notizen: c.notizen,
      adresse: w('adresse', c.adresse),
      plzOrt: w('plz_ort', c.plzOrt),
      createdAt: c.createdAt,
    );
  }

  static Future<void>? _laeuft;

  static Future<void> abholen() => _laeuft ??= _abholen().whenComplete(() => _laeuft = null);

  static Future<void> _abholen() async {
    if (!moeglich) return;
    try {
      final zeilen = await _tabelle.select('id,art,bezug,antwort,beantwortet_at,stand:inhalt->>stand').not('antwort', 'is', null);
      if (zeilen.isEmpty) return;
      final texte = <String>[];
      for (final z in zeilen) {
        final a = Map<String, dynamic>.from(z['antwort'] as Map);
        if (z['art'] == 'kontakt') {
          final c = (await SupabaseService.getCustomers()).where((x) => x.id == z['bezug']).firstOrNull;
          if (c == null) continue; // dieses Gerät kennt den Kunden noch nicht
          await SupabaseService.saveCustomer(mitAngaben(c, a));
          texte.add('${c.name} hat die Kontaktdaten eingetragen.');
        } else if (z['art'] == 'rechnung' && '${z['bezug']}'.startsWith('vertrag:')) {
          final v = (await SupabaseService.getVertraege()).where((x) => 'vertrag:${x.id}' == z['bezug']).firstOrNull;
          if (v == null) continue;
          if (z['stand'] == vertragStand(v)) {
            await SupabaseService.saveVertrag(v.copyWith(
                unterschriftGegenpartei: a['unterschrift'] as String,
                status: 'unterschrieben',
                unterschriebenAm: DateTime.tryParse('${z['beantwortet_at']}')?.toLocal() ?? DateTime.now()));
            texte.add('„${v.titel}“ wurde unterschrieben.');
          } else {
            texte.add('„${v.titel}“ wurde nach dem Versenden geändert, die Unterschrift gilt nicht. Senden Sie einen neuen Link.');
          }
        } else if (z['art'] == 'rechnung' && '${z['bezug']}'.startsWith('nachweis:')) {
          final n = (await Nachweis.alle()).where((x) => 'nachweis:${x.id}' == z['bezug']).firstOrNull;
          if (n == null) continue;
          await n.mit(kunde: a['unterschrift'] as String, am: DateTime.tryParse('${z['beantwortet_at']}')?.toLocal()).speichern();
          texte.add('${n.titel} wurde unterschrieben.');
        } else if (z['art'] == 'rechnung') {
          final d = (await SupabaseService.getDokumente()).where((x) => x.id == z['bezug']).firstOrNull;
          if (d == null) continue;
          await Unterschriften.speichereKunde(d, a['unterschrift'] as String,
              inhalt: z['stand'] as String?, am: DateTime.tryParse('${z['beantwortet_at']}')?.toLocal());
          texte.add('${d.typ == 'rechnung' ? 'Rechnung' : 'Angebot'} ${d.nummer} wurde unterschrieben.');
        }
        await _tabelle.delete().eq('id', z['id'] as String);
      }
      if (texte.isEmpty) return;
      neu.value++;
      melde?.call(texte.join(' '));
    } catch (e) {
      debugPrint('Kundenlinks: $e'); // ohne Netz beim nächsten Mal
    }
  }

  /// Beim Start und danach jede Minute nachsehen.
  static void start() {
    unawaited(abholen());
    Timer.periodic(const Duration(minutes: 1), (_) => abholen());
  }
}
