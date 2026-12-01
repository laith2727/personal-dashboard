import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/content_plan.dart';
import 'package:personal_dashboard/models/social.dart';
import 'package:personal_dashboard/services/recovery.dart';
import 'package:personal_dashboard/services/social_analytics.dart';
import 'package:personal_dashboard/services/social_import.dart';

String _jwt(Map<String, dynamic> payload) {
  String b(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${b({'alg': 'none'})}.${b(payload)}.sig';
}

void recoveryTests() {
  final jetzt = DateTime.utc(2026, 12, 1, 12);
  final iat = jetzt.millisecondsSinceEpoch ~/ 1000 - 10;
  test('Recovery-Sitzung wird erkannt', () {
    final t = _jwt({'iat': iat, 'amr': [{'method': 'otp', 'timestamp': iat}]});
    expect(istRecoverySitzung(t, '2026-12-01T11:59:00Z', jetzt), true);
  });
  test('Normale Anmeldung, alte Sitzung oder fehlender Reset sind keine Recovery', () {
    final pw = _jwt({'iat': iat, 'amr': [{'method': 'password'}]});
    final alt = _jwt({'iat': iat - 600, 'amr': [{'method': 'otp'}]});
    final otp = _jwt({'iat': iat, 'amr': [{'method': 'otp'}]});
    expect(istRecoverySitzung(pw, '2026-12-01T11:59:00Z', jetzt), false);
    expect(istRecoverySitzung(alt, '2026-12-01T11:59:00Z', jetzt), false);
    expect(istRecoverySitzung(otp, null, jetzt), false);
    expect(istRecoverySitzung('kaputt', 'x', jetzt), false);
  });
}

void main() {
  recoveryTests();
  autoProblemTests();
  test('zahl erkennt Formate', () {
    expect(SocialImport.zahl('1.234'), 1234);
    expect(SocialImport.zahl('1,234'), 1234);
    expect(SocialImport.zahl('1.234,5'), 1235);
    expect(SocialImport.zahl('1,2K'), 1200);
    expect(SocialImport.zahl('2M'), 2000000);
    expect(SocialImport.zahl('-'), null);
    expect(SocialImport.zahl(42), 42);
  });

  test('datum erkennt Formate', () {
    expect(SocialImport.datum('05.03.2024 14:30'), DateTime(2024, 3, 5, 14, 30));
    expect(SocialImport.datum('3/5/2024'), DateTime(2024, 3, 5));
    expect(SocialImport.datum('2024-03-05 14:30:00'), DateTime(2024, 3, 5, 14, 30));
    expect(SocialImport.datum('kein datum'), null);
  });

  test('parse liest TikTok-CSV und erzeugt stabile Ids', () {
    const csv = 'Post time,Video title,Total views,Total likes\n'
        '2024-03-05 10:00:00,Hallo #Foto #foto,"1,200",50\n'
        '2024-03-06 10:00:00,Zweites,300,10\n';
    final a = SocialImport.parse(csv, 'tiktok');
    final b = SocialImport.parse(csv, 'tiktok');
    expect(a.length, 2);
    expect(a.first.views, 1200);
    expect(a.first.hashtags, ['#foto']);
    expect(a.first.externeId, b.first.externeId);
    expect(a.first.externeId != a.last.externeId, true);
  });

  test('parse ohne erkennbare Daten wirft', () {
    expect(() => SocialImport.parse('a,b\n1,2\n', 'tiktok'), throwsFormatException);
  });

  test('Engagement-Rate und Zusammenfassung', () {
    final p = SocialPost(
        plattform: 'instagram',
        veroeffentlichtAm: DateTime(2024, 1, 1),
        reach: 200,
        likes: 10,
        kommentare: 5,
        shares: 3,
        saves: 2);
    expect(p.er, 10);
    final s = SocialAnalytics.summary([p]);
    expect(s.interaktionen, 20);
    expect(s.avgEr, 10);
  });
}

void autoProblemTests() {
  final jetzt = DateTime(2026, 12, 1, 12);
  final spaeter = jetzt.add(const Duration(hours: 2));
  String? p({
    String plattform = 'instagram',
    String format = 'reel',
    String? pfad = 'u/x.mp4',
    String? typ = 'video',
    DateTime? geplant,
  }) =>
      ContentPlanItem.autoProblem(
          plattform: plattform,
          format: format,
          medienPfad: pfad,
          medienTyp: typ,
          geplant: geplant ?? spaeter,
          jetzt: jetzt);

  test('autoProblem: gültige Fälle', () {
    expect(p(), null);
    expect(p(format: 'foto', typ: 'bild'), null);
    expect(p(format: 'story', typ: 'bild'), null);
  });

  test('autoProblem: Ablehnungen', () {
    expect(p(plattform: 'tiktok'), isNotNull);
    expect(p(format: 'karussell'), isNotNull);
    expect(p(pfad: null), isNotNull);
    expect(p(typ: 'bild'), isNotNull);
    expect(p(format: 'foto', typ: 'video'), isNotNull);
    expect(p(geplant: jetzt.subtract(const Duration(minutes: 1))), ContentPlanItem.terminVergangen);
    expect(
        ContentPlanItem.autoProblem(
            plattform: 'instagram', format: 'reel', medienPfad: 'u/x', medienTyp: 'video', geplant: null, jetzt: jetzt),
        ContentPlanItem.terminFehlt);
  });
}
