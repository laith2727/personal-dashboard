import 'package:flutter_test/flutter_test.dart';
import 'package:personal_dashboard/models/calendar.dart';
import 'package:personal_dashboard/models/content_plan.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/models/dokument.dart';
import 'package:personal_dashboard/models/equipment.dart';
import 'package:personal_dashboard/models/finanz.dart';
import 'package:personal_dashboard/models/location.dart';
import 'package:personal_dashboard/models/profil.dart';
import 'package:personal_dashboard/models/project.dart';
import 'package:personal_dashboard/models/social.dart';
import 'package:personal_dashboard/models/vertrag.dart';
import 'package:personal_dashboard/models/zeit.dart';
import 'package:personal_dashboard/services/local_db.dart';
import 'package:personal_dashboard/services/nachweis.dart';
import 'package:personal_dashboard/services/supabase_service.dart' as s;
import 'package:personal_dashboard/services/zugang.dart';

class _Mem implements LocalPersistence {
  String? data;
  @override
  Future<String?> load() async => data;
  @override
  Future<void> save(String json) async => data = json;
}

/// Jede Datenbank-Funktion der App läuft einmal im lokalen Modus durch. Fängt Typfehler, die erst zur Laufzeit auftreten.
void main() {
  test('Stundennachweis: Abschrift mit Summe, zwei Unterschriften, PDF', () async {
    LocalDb.instance = LocalDb(_Mem());
    final start = DateTime(2026, 3, 2, 9);
    await s.SupabaseService.saveZeit(Zeit(kundeId: 'k1', start: start, ende: start.add(const Duration(minutes: 90))));
    final z = (await s.SupabaseService.getZeiten()).single;
    expect(z.kundeId, 'k1');
    await Nachweis.aus('k1', 'Stundennachweis 02.03.2026', [z], (_) => 'Schnitt').speichern();
    var n = (await Nachweis.alle()).single;
    expect(n.dauer.inMinutes, 90);
    expect(n.zeitIds, {z.id});
    expect(n.fertig, isFalse);
    const png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
    await n.mit(ich: png).speichern();
    n = (await Nachweis.alle()).single;
    await n.mit(kunde: png).speichern();
    n = (await Nachweis.alle()).single;
    expect(n.fertig, isTrue);
    expect(n.am, isNotNull);
    expect((await n.pdf(Profil(), null)).length, greaterThan(1000));
  });

  test('Zeit anhalten und fortsetzen: die Pause zählt nicht mit', () async {
    LocalDb.instance = LocalDb(_Mem());
    await s.SupabaseService.startZeit(stundensatz: 80);
    var z = (await s.SupabaseService.getZeiten()).single;
    final start = z.start;
    await s.SupabaseService.pauseZeit(z.id, jetzt: start.add(const Duration(minutes: 30)));
    z = (await s.SupabaseService.getZeiten()).single;
    expect((z.laeuft, z.dauer.inMinutes), (false, 30));
    expect(await s.SupabaseService.pausierteZeiten(), {z.id});
    await s.SupabaseService.fortsetzenZeit(z, jetzt: start.add(const Duration(minutes: 90)));
    z = (await s.SupabaseService.getZeiten()).single;
    expect(z.laeuft, isTrue);
    expect(await s.SupabaseService.pausierteZeiten(), isEmpty);
    await s.SupabaseService.stopZeit(z.id, jetzt: start.add(const Duration(minutes: 105)));
    expect((await s.SupabaseService.getZeiten()).single.dauer.inMinutes, 45);
  });

  setUp(() {
    LocalDb.instance = LocalDb(_Mem());
    Zugang.speicher = _Mem();
  });
  const d = s.SupabaseService.getCustomers;

  test('Kunden, Projekte, Kalender', () async {
    await s.SupabaseService.saveCustomer(Customer(name: 'A'));
    final k = (await d()).single;
    await s.SupabaseService.saveCustomer(Customer(id: k.id, name: 'B'));
    expect((await d()).single.name, 'B');

    final p = await s.SupabaseService.saveProject(Project(
        id: '', userId: '', titel: 'P', typ: ProjektTyp.foto, status: ProjektStatus.konzept, shotlist: const [], createdAt: DateTime.now()));
    expect(p.id, isNotEmpty);
    await s.SupabaseService.saveProject(p.copyWith(titel: 'P2'));
    await s.SupabaseService.updateProjectStatus(p.id, ProjektStatus.shooting);
    await s.SupabaseService.saveShotlist(p);
    expect((await s.SupabaseService.getProjects()).single.status, ProjektStatus.shooting);

    await s.SupabaseService.saveCalendarItem(CalendarItem(titel: 'T', datumZeit: DateTime(2026, 12, 3)));
    await s.SupabaseService.saveCalendarItems([CalendarItem(titel: 'U', datumZeit: DateTime(2026, 12, 4))]);
    final kal = await s.SupabaseService.getCalendarItems();
    expect(kal.length, 2);
    await s.SupabaseService.deleteCalendarItem(kal.first.id);
    await s.SupabaseService.deleteProject(p.id);
    await s.SupabaseService.deleteCustomer(k.id);
    expect(await d(), isEmpty);
  });

  test('Equipment, Zeiten, Locations, Finanzen, Verträge', () async {
    final geraet = await s.SupabaseService.saveEquipment(Equipment(name: 'Kamera'));
    expect((await s.SupabaseService.getEquipment()).single.id, geraet);
    await s.SupabaseService.saveExtra('rechnung', {'name': 'r.pdf'}, bezug: geraet);
    await s.SupabaseService.deleteEquipment(geraet);
    for (final e in await s.SupabaseService.getPapierkorb()) {
      await s.SupabaseService.endgueltigLoeschen(e);
    }
    expect(await s.SupabaseService.getExtras('rechnung'), isEmpty);
    await s.SupabaseService.startZeit(beschreibung: 'Schnitt');
    final z = (await s.SupabaseService.getZeiten()).single;
    await s.SupabaseService.stopZeit(z.id);
    await s.SupabaseService.saveZeit(Zeit(start: DateTime.now()));
    await s.SupabaseService.deleteZeit(z.id);
    await s.SupabaseService.saveLocation(LocationItem(name: 'Hafen'));
    await s.SupabaseService.deleteLocation((await s.SupabaseService.getLocations()).single.id);
    await s.SupabaseService.saveFinanz(FinanzEintrag(typ: 'einnahme', betrag: 5, datum: DateTime.now()));
    await s.SupabaseService.deleteFinanz((await s.SupabaseService.getFinanzen()).single.id);
    await s.SupabaseService.saveVertrag(Vertrag(typ: 'release', titel: 'R'));
    await s.SupabaseService.deleteVertrag((await s.SupabaseService.getVertraege()).single.id);
  });

  test('Dokumente mit fortlaufender Nummer', () async {
    final n1 = await s.SupabaseService.nextDokumentNummer('rechnung', 'R');
    await s.SupabaseService.saveDokument(Dokument(typ: 'rechnung', nummer: n1, datum: DateTime.now()));
    final n2 = await s.SupabaseService.nextDokumentNummer('rechnung', 'R');
    expect(n2, isNot(n1));
    await s.SupabaseService.deleteDokument((await s.SupabaseService.getDokumente()).single.id);
  });

  test('Content-Planer mit Kalender, Social, Profil, Chats, Sonstiges', () async {
    await s.SupabaseService.saveContentPlan(ContentPlanItem(titel: 'Idee', geplantFuer: DateTime(2027)));
    var c = (await s.SupabaseService.getContentPlan()).single;
    await s.SupabaseService.planInKalender(c);
    c = (await s.SupabaseService.getContentPlan()).single;
    expect(c.kalenderId, isNotNull);
    await s.SupabaseService.planInKalender(c);
    expect((await s.SupabaseService.getCalendarItems()).length, 1);
    await s.SupabaseService.deleteContentPlan(c.id);

    await s.SupabaseService.saveSocialPosts([SocialPost(plattform: 'tiktok', externeId: 'x', veroeffentlichtAm: DateTime.now())]);
    final post = (await s.SupabaseService.getSocialPosts()).single;
    await s.SupabaseService.getSocialTage();
    await s.SupabaseService.getSocialPublikum();
    await s.SupabaseService.deleteSocialPost(post.id);
    await s.SupabaseService.deleteSocialPosts(plattform: 'tiktok');

    await s.SupabaseService.getProfil();
    await s.SupabaseService.saveProfil(Profil(vorname: 'L', eingerichtet: true));
    expect((await s.SupabaseService.getProfil()).vorname, 'L');
    await s.SupabaseService.getGoogleStatus();
    expect(await s.SupabaseService.getInsights(), null);
    await s.SupabaseService.getFeedToken();
    final chat = await s.SupabaseService.createChat('x');
    await s.SupabaseService.addChatMessage(chat, 'user', 'hi');
    await s.SupabaseService.renameChat(chat, 'y');
    await s.SupabaseService.getChats();
    await s.SupabaseService.getChatMessages(chat);
    await s.SupabaseService.deleteChat(chat);
    await s.SupabaseService.disconnectInstagram();
    await s.SupabaseService.signOut();
  });
}
