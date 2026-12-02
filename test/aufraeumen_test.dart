import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/finanz.dart';
import 'package:personal_dashboard/services/kunden_import.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:personal_dashboard/services/youtube.dart';
import 'package:personal_dashboard/services/zahl.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

Dokument _r(String nr, [String status = 'entwurf']) => Dokument(typ: 'rechnung', nummer: nr, status: status, datum: DateTime.now());

void main() {
  setUp(() => LocalDb.instance = LocalDb(_Mem()));

  test('eine gelöschte Rechnungsnummer wird nicht neu vergeben', () async {
    final jahr = DateTime.now().year;
    await SupabaseService.saveDokument(_r('R-$jahr-001'));
    await SupabaseService.saveDokument(_r('R-$jahr-002'));
    final zweite = (await SupabaseService.getDokumente()).firstWhere((d) => d.nummer.endsWith('002'));
    await SupabaseService.deleteDokument(zweite.id);
    expect(await SupabaseService.nextDokumentNummer('rechnung', 'R'), 'R-$jahr-003');
    expect([_r('a', 'entwurf').offen, _r('b', 'gesendet').offen, _r('c', 'storniert').offen], [false, true, false]);
  });

  test('Papierkorb: zurückholen mit gleicher Kennung, Belege erst beim endgültigen Löschen weg', () async {
    await SupabaseService.saveFinanz(FinanzEintrag(typ: 'ausgabe', betrag: 5, datum: DateTime(2026), beschreibung: 'Taxi'));
    final f = (await SupabaseService.getFinanzen()).single;
    await SupabaseService.saveExtra('beleg', {'name': 'x'}, bezug: f.id);
    await SupabaseService.deleteFinanz(f.id);
    expect(await SupabaseService.getFinanzen(), isEmpty);
    expect(await SupabaseService.getExtras('beleg'), hasLength(1));
    await SupabaseService.wiederherstellen((await SupabaseService.getPapierkorb()).single);
    expect((await SupabaseService.getFinanzen()).single.id, f.id);
    await SupabaseService.deleteFinanz(f.id);
    expect(await SupabaseService.getPapierkorb(jetzt: DateTime.now().add(const Duration(days: 31))), isEmpty);
    expect(await SupabaseService.getExtras('beleg'), isEmpty);
  });

  test('Kunden aus CSV: Spalten erkannt, Vorhandene übersprungen', () {
    final e = kundenAusCsv('\uFEFFVorname;Nachname;E-Mail;PLZ;Ort\r\nKim;Sommer;kim@x.de;10115;Berlin\r\nAlt;Kunde;alt@x.de;;\r\n;;;;', [Customer(name: 'x', email: 'ALT@x.de')]);
    expect((e.neu.single.name, e.neu.single.plzOrt, e.uebersprungen), ('Kim Sommer', '10115 Berlin', 1));
    expect(() => kundenAusCsv('a,b\n1,2', []), throwsFormatException);
  });

  test('deutsche Zahlen', () => expect((komma(16.25 + 0.001), komma(3, 0)), ('16,3', '3')));

  test('YouTube: Kanal erkennen, Videos und Abonnenten speichern', () async {
    expect(YouTube.kanal('https://www.youtube.com/@studio'), {'forHandle': '@studio'});
    expect(YouTube.kanal('UC1234567890123456789012'), {'id': 'UC1234567890123456789012'});
    expect(YouTube.kanal('zwei worte'), isNull);
    expect(YouTube.sekunden('PT1H2M3S'), 3723);
    final c = MockClient((r) async {
      expect(r.headers['X-Goog-Api-Key'], 'k');
      expect(r.url.query, isNot(contains('key=')));
      final p = r.url.pathSegments.last;
      return http.Response(
          jsonEncode(p == 'channels'
              ? {'items': [{'statistics': {'subscriberCount': '42'}, 'contentDetails': {'relatedPlaylists': {'uploads': 'UU1'}}}]}
              : p == 'playlistItems'
                  ? {'items': [{'contentDetails': {'videoId': 'v1'}}]}
                  : {'items': [{'id': 'v1', 'snippet': {'title': 'Film #kurz', 'publishedAt': '2026-11-01T10:00:00Z'}, 'statistics': {'viewCount': '100', 'likeCount': '7'}, 'contentDetails': {'duration': 'PT45S'}}]}),
          200);
    });
    expect(await YouTube.abrufen('k', '@studio', client: c), 1);
    await YouTube.abrufen('k', '@studio', client: c);
    final v = (await SupabaseService.getSocialPosts()).single;
    expect((v.plattform, v.views, v.dauerSekunden, v.hashtags.single), ('youtube', 100, 45.0, '#kurz'));
    expect((await SupabaseService.getSocialTage()).single.follower, 42);
  });
}
