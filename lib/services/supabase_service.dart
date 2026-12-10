import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/calendar.dart';
import '../models/content_plan.dart';
import '../models/customer.dart';
import '../models/dokument.dart';
import '../models/equipment.dart';
import '../models/extra.dart';
import '../models/finanz.dart';
import '../models/location.dart';
import '../models/profil.dart';
import '../models/social.dart';
import '../models/vertrag.dart';
import '../models/zeit.dart';
import '../config/betrieb.dart';
import 'direkt.dart';
import 'local_db.dart';
import 'plan.dart';
import 'zugang.dart';
import '../models/insights.dart';
import '../models/project.dart';

class SupabaseService {
  SupabaseService._();

  /// Online: Supabase. Lokal (Desktop-Version): Datei auf dem eigenen Rechner mit denselben Abfragen.
  static dynamic get _db => Betrieb.lokal ? LocalDb.instance : Supabase.instance.client;

  static final User _lokalerNutzer = User(
    id: 'lokal',
    appMetadata: const {},
    userMetadata: const {},
    aud: 'lokal',
    createdAt: DateTime.utc(2026).toIso8601String(),
  );

  static User? get currentUser =>
      Betrieb.lokal ? _lokalerNutzer : Supabase.instance.client.auth.currentUser;

  static Future<void> signIn(String email, String password) async {
    await Supabase.instance.client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  static Future<void> signUp(String email, String password) async {
    await Supabase.instance.client.auth.signUp(email: email.trim(), password: password);
  }

  static Future<void> signOut() async {
    if (!Betrieb.lokal || Betrieb.konto) await Supabase.instance.client.auth.signOut();
  }

  /// Schickt den Link zum Zurücksetzen. Die Adresse führt zurück in diese App.
  static Future<void> sendPasswordReset(String email, String redirectTo) =>
      Supabase.instance.client.auth.resetPasswordForEmail(email.trim(), redirectTo: redirectTo);

  static Future<void> setNewPassword(String password) =>
      Supabase.instance.client.auth.updateUser(UserAttributes(password: password));

  // bewusst dynamisch: die lokalen Abfragen sind Future<dynamic> und passen zu keinem engeren Future-Typ
  static Future<dynamic> _limited(dynamic Function() f) async {
    try {
      return await f();
    } catch (e) {
      final text = Plan.ausFehler(e);
      if (text != null) throw Exception(text);
      rethrow;
    }
  }

  static String get _uid {
    final u = currentUser;
    if (u == null) throw Exception('Nicht angemeldet');
    return u.id;
  }

  // Kunden
  static Future<List<Customer>> getCustomers() async {
    final rows = await _db.from('kunden').select().order('name');
    return (rows as List)
        .map((e) => Customer.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  /// Gibt die Kennung des Kunden zurück.
  static Future<String> saveCustomer(Customer c) async {
    final data = {...c.toJson(), 'user_id': _uid};
    var id = c.id;
    await _limited(() async {
      if (c.id.isEmpty) {
        id = '${(await _db.from('kunden').insert(data).select().single())['id']}';
      } else {
        await _db.from('kunden').update(data).eq('id', c.id);
      }
    });
    return id;
  }

  static Future<void> deleteCustomer(String id) => _delete('kunden', id);

  // Projekte
  static Future<List<Project>> getProjects() async {
    final rows = await _db.from('projekte').select().order('created_at');
    return (rows as List)
        .map((e) => Project.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Map<String, dynamic> _projectPayload(Project p) {
    final json = p.toJson();
    json['shotlist_daten'] = jsonDecode(jsonEncode(json['shotlist_daten']));
    return {...json, 'user_id': _uid};
  }

  static Future<Project> saveProject(Project p) async {
    final data = _projectPayload(p);
    final Map<String, dynamic> row;
    if (p.id.isEmpty) {
      row = await _limited(
          () => _db.from('projekte').insert(data).select().single());
    } else {
      row = await _db
          .from('projekte')
          .update(data)
          .eq('id', p.id)
          .select()
          .single();
    }
    return Project.fromJson(row);
  }

  static Future<void> updateProjectStatus(String id, ProjektStatus s) async {
    await _db.from('projekte').update({'status': s.db}).eq('id', id);
  }

  static Future<void> saveShotlist(Project p) async {
    await _db.from('projekte').update({
      'shotlist_daten':
          jsonDecode(jsonEncode(p.shotlist.map((s) => s.toJson()).toList())),
    }).eq('id', p.id);
  }

  static Future<void> deleteProject(String id) => _delete('projekte', id);

  // Kalender
  static Future<List<CalendarItem>> getCalendarItems() async {
    final rows = await _db.from('kalender').select().order('datum_zeit');
    return (rows as List)
        .map((e) => CalendarItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> saveCalendarItem(CalendarItem i) async {
    final data = {...i.toJson(), 'user_id': _uid};
    if (i.id.isEmpty) {
      await _db.from('kalender').insert(data);
    } else {
      await _db.from('kalender').update(data).eq('id', i.id);
    }
  }

  static Future<void> saveCalendarItems(List<CalendarItem> items) async {
    if (items.isEmpty) return;
    final uid = _uid;
    await _db
        .from('kalender')
        .insert(items.map((i) => {...i.toJson(), 'user_id': uid}).toList());
  }

  static Future<void> deleteCalendarItem(String id) => _delete('kalender', id);

  // Generische Helfer für einfache Tabellen
  static Future<List<Map<String, dynamic>>> _rows(String table,
      {String? orderBy, bool ascending = false}) async {
    final q = _db.from(table).select();
    final rows = orderBy == null
        ? await q
        : await q.order(orderBy, ascending: ascending);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  static Future<void> _save(
      String table, String id, Map<String, dynamic> json) async {
    final data = {...json, 'user_id': _uid};
    await _limited(() async {
      if (id.isEmpty) {
        await _db.from(table).insert(data);
      } else {
        await _db.from(table).update(data).eq('id', id);
      }
    });
  }

  static Future<void> _delete(String table, String id) async {
    if (papierkorbTabellen.containsKey(table)) {
      final alt = await _db.from(table).select().eq('id', id).maybeSingle();
      if (alt != null) await saveExtra('papierkorb', {'tabelle': table, 'zeile': Map<String, dynamic>.from(alt as Map)}, bezug: id);
    }
    await _db.from(table).delete().eq('id', id);
  }

  /// Diese Einträge lassen sich 30 Tage lang zurückholen.
  static const papierkorbTabellen = {
    'kunden': 'Kunde',
    'projekte': 'Projekt',
    'kalender': 'Termin',
    'finanzen': 'Buchung',
    'dokumente': 'Angebot oder Rechnung',
    'equipment': 'Gerät',
    'zeiten': 'Zeit',
    'locations': 'Location',
    'vertraege': 'Vertrag',
    'content_plan': 'Beitrag',
  };
  static const papierkorbTage = 30;

  /// Räumt Abgelaufenes weg und gibt den Rest zurück, Neuestes zuerst.
  static Future<List<Extra>> getPapierkorb({DateTime? jetzt}) async {
    final grenze = (jetzt ?? DateTime.now()).subtract(const Duration(days: papierkorbTage));
    final bleibt = <Extra>[];
    for (final e in await getExtras('papierkorb')) {
      if (e.createdAt != null && e.createdAt!.isBefore(grenze)) {
        await endgueltigLoeschen(e);
      } else {
        bleibt.add(e);
      }
    }
    return bleibt.reversed.toList();
  }

  static Future<void> wiederherstellen(Extra e) async {
    final tabelle = e.text('tabelle');
    if (!papierkorbTabellen.containsKey(tabelle)) throw Exception('Dieser Eintrag lässt sich nicht zurückholen.');
    final zeile = Map<String, dynamic>.from(e.daten['zeile'] as Map)..['user_id'] = _uid;
    await _db.from(tabelle).upsert(zeile, onConflict: 'id');
    await deleteExtra(e.id);
  }

  /// Entfernt den Eintrag samt seinen Anhängen.
  static Future<void> endgueltigLoeschen(Extra e) async {
    final art = switch (e.text('tabelle')) { 'finanzen' => 'beleg', 'projekte' => 'bild', 'equipment' => 'rechnung', 'dokumente' => 'doksignatur', 'kunden' => 'kundenbeleg', _ => null };
    if (art != null && e.bezug != null) await _db.from('extras').delete().eq('art', art).eq('bezug', e.bezug!);
    if (e.text('tabelle') == 'projekte' && e.bezug != null) {
      await _db.from('extras').delete().eq('art', 'shotplan').eq('bezug', e.bezug!);
      for (final s in (e.daten['zeile'] as Map?)?['shotlist_daten'] as List? ?? const []) {
        final id = (s as Map)['id'] as String?;
        if (id != null) await _db.from('extras').delete().eq('art', 'shotbild').eq('bezug', id);
      }
    }
    await deleteExtra(e.id);
  }

  // Equipment
  static Future<List<Equipment>> getEquipment() async =>
      (await _rows('equipment', orderBy: 'name', ascending: true))
          .map(Equipment.fromJson)
          .toList();
  /// Gibt die Kennung zurück, damit sich gleich eine Rechnung anhängen lässt.
  static Future<String> saveEquipment(Equipment e) async {
    if (e.id.isNotEmpty) {
      await _save('equipment', e.id, e.toJson());
      return e.id;
    }
    var id = '';
    await _limited(() async {
      final r = await _db.from('equipment').insert({...e.toJson(), 'user_id': _uid}).select().single();
      id = r['id'] as String;
    });
    return id;
  }
  static Future<void> deleteEquipment(String id) => _delete('equipment', id);

  // Zeiterfassung
  static Future<List<Zeit>> getZeiten() async =>
      (await _rows('zeiten', orderBy: 'start')).map(Zeit.fromJson).toList();
  static Future<void> saveZeit(Zeit z) => _save('zeiten', z.id, z.toJson());
  static Future<void> startZeit(
      {String? kundeId, String? projektId, String? beschreibung, double? stundensatz}) async {
    await _db.from('zeiten').insert({
      'user_id': _uid,
      'kunde_id': kundeId,
      'projekt_id': projektId,
      'beschreibung': beschreibung,
      'stundensatz': stundensatz,
      'start': DateTime.now().toUtc().toIso8601String(),
    });
  }

  static Future<void> stopZeit(String id, {DateTime? jetzt}) async {
    await _db
        .from('zeiten')
        .update({'ende': (jetzt ?? DateTime.now()).toUtc().toIso8601String()}).eq('id', id);
  }

  /// Kennungen der angehaltenen Zeiten.
  static Future<Set<String>> pausierteZeiten() async => {for (final e in await getExtras('pause')) e.bezug ?? ''};

  static Future<void> pauseZeit(String id, {DateTime? jetzt}) async {
    await stopZeit(id, jetzt: jetzt);
    await saveExtra('pause', const {}, bezug: id);
  }

  /// Beendet das Anhalten, ohne weiterzumessen.
  static Future<void> pauseAufheben(String id) async {
    for (final e in await getExtras('pause', bezug: id)) {
      await deleteExtra(e.id);
    }
  }

  /// Misst im selben Eintrag weiter.
  /// shortcut: der Beginn rückt um die Pause nach hinten, damit die Dauer stimmt; echte Pausenzeiten bräuchten eigene Spalten.
  static Future<void> fortsetzenZeit(Zeit z, {DateTime? jetzt}) async {
    final nun = jetzt ?? DateTime.now();
    final start = z.start.add(nun.difference(z.ende ?? nun));
    await _db.from('zeiten').update({'start': start.toUtc().toIso8601String(), 'ende': null}).eq('id', z.id);
    await pauseAufheben(z.id);
  }

  static Future<void> deleteZeit(String id) => _delete('zeiten', id);

  // Locations
  static Future<List<LocationItem>> getLocations() async =>
      (await _rows('locations', orderBy: 'name', ascending: true))
          .map(LocationItem.fromJson)
          .toList();
  static Future<void> saveLocation(LocationItem l) =>
      _save('locations', l.id, l.toJson());
  static Future<void> deleteLocation(String id) => _delete('locations', id);

  // Finanzen
  static Future<List<FinanzEintrag>> getFinanzen() async =>
      (await _rows('finanzen', orderBy: 'datum'))
          .map(FinanzEintrag.fromJson)
          .toList();
  static Future<void> saveFinanz(FinanzEintrag f) =>
      _save('finanzen', f.id, f.toJson());
  static Future<void> deleteFinanz(String id) => _delete('finanzen', id);

  // Angebote & Rechnungen
  static Future<List<Dokument>> getDokumente() async =>
      (await _rows('dokumente', orderBy: 'datum'))
          .map(Dokument.fromJson)
          .toList();
  static Future<void> saveDokument(Dokument d) async {
    await _save('dokumente', d.id, d.toJson());
    // höchste je vergebene Nummer merken, damit eine gelöschte nicht noch einmal erscheint
    final m = RegExp(r'^(.+-\d{4})-(\d+)$').firstMatch(d.nummer);
    if (m == null) return;
    final alt = await getExtras('zaehler', bezug: m[1]);
    final n = int.parse(m[2]!);
    if (alt.every((e) => e.zahl('max') < n)) await saveExtra('zaehler', {'max': n}, id: alt.firstOrNull?.id ?? '', bezug: m[1]);
  }

  static Future<int> _hoechsteNummer(String reihe) async =>
      (await getExtras('zaehler', bezug: reihe)).fold<int>(0, (a, e) => e.zahl('max').toInt() > a ? e.zahl('max').toInt() : a);
  static Future<void> deleteDokument(String id) async {
    final r = await _db.from('dokumente').select('nummer,typ').eq('id', id).maybeSingle();
    await _delete('dokumente', id);
    // abgerechnete Zeiten werden mit der gelöschten Rechnung wieder frei
    if (r?['typ'] == 'rechnung') await zeitenFreigeben(r!['nummer'] as String);
  }

  /// Zeiten einer gelöschten oder stornierten Rechnung wieder abrechenbar machen.
  static Future<void> zeitenFreigeben(String nummer) async {
    await _db.from('zeiten').update({'abgerechnet': null}).eq('abgerechnet', nummer);
  }

  /// Nächste freie Nummer, z. B. R-2026-003 / A-2026-001.
  static Future<String> nextDokumentNummer(String typ, String prefix) async {
    final year = DateTime.now().year;
    final p = typ == 'angebot' ? 'A' : (prefix.isEmpty ? 'R' : prefix);
    final rows = await _db
        .from('dokumente')
        .select('nummer')
        .eq('typ', typ)
        .like('nummer', '$p-$year-%');
    var max = await _hoechsteNummer('$p-$year');
    for (final r in rows as List) {
      final n = int.tryParse((r['nummer'] as String).split('-').last) ?? 0;
      if (n > max) max = n;
    }
    return '$p-$year-${(max + 1).toString().padLeft(3, '0')}';
  }

  // Content-Planer
  static Future<List<ContentPlanItem>> getContentPlan() async =>
      (await _rows('content_plan', orderBy: 'geplant_fuer', ascending: true))
          .map(ContentPlanItem.fromJson)
          .toList();
  static Future<void> saveContentPlan(ContentPlanItem c) =>
      _save('content_plan', c.id, c.toJson());
  static Future<void> deleteContentPlan(String id) async {
    final r = await _db.from('content_plan').select('medien_pfad').eq('id', id).maybeSingle();
    await _delete('content_plan', id);
    final pfad = r?['medien_pfad'] as String?;
    if (pfad != null) await removeMedium(pfad);
  }

  static const _medienBucket = 'content-medien';

  /// Lädt eine Datei in den eigenen Medienordner und liefert den Pfad.
  static Future<String> uploadMedium(String name, List<int> bytes, String mime) async {
    if (Betrieb.lokal) {
      throw Exception('Das Hochladen für die automatische Veröffentlichung gibt es nur in der Online-Version.');
    }
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : 'bin';
    final pfad = '$_uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _db.storage
        .from(_medienBucket)
        .uploadBinary(pfad, Uint8List.fromList(bytes), fileOptions: FileOptions(contentType: mime));
    return pfad;
  }

  static Future<void> removeMedium(String pfad) async {
    if (Betrieb.lokal) return;
    try {
      await _db.storage.from(_medienBucket).remove([pfad]);
    } catch (_) {
      // Datei fehlt bereits oder gehört nicht mehr uns
    }
  }

  // Social-Analyse
  static Future<List<SocialPost>> getSocialPosts() async {
    final out = <SocialPost>[];
    for (var von = 0;; von += 1000) {
      final r = await _db
          .from('social_posts')
          .select()
          .order('veroeffentlicht_am', ascending: false)
          .range(von, von + 999);
      final l = List<Map<String, dynamic>>.from(r as List);
      out.addAll(l.map(SocialPost.fromJson));
      if (l.length < 1000) return out;
    }
  }
  /// [nurWerte]: fehlende Werte lassen den gespeicherten Stand stehen (nur lokal, online braucht der Stapel gleiche Spalten).
  static Future<void> saveSocialPosts(List<SocialPost> posts, {bool nurWerte = false}) async {
    final uid = _uid;
    // Gleiche externe_id in einem Stapel würde den ganzen Upsert abbrechen.
    final eindeutig = <String, SocialPost>{};
    final ohneId = <SocialPost>[];
    for (final p in posts) {
      p.externeId.isEmpty ? ohneId.add(p) : eindeutig[p.externeId] = p;
    }
    final rows = [
      for (final p in [...eindeutig.values, ...ohneId]) {...p.toJson(), 'user_id': uid}
    ];
    if (nurWerte) {
      for (final r in rows) {
        r.removeWhere((_, v) => v == null);
      }
    }
    for (var i = 0; i < rows.length; i += 100) {
      await _db
          .from('social_posts')
          .upsert(rows.skip(i).take(100).toList(), onConflict: 'user_id,plattform,externe_id');
    }
  }
  static Future<void> deleteSocialPost(String id) => _delete('social_posts', id);
  static Future<void> deleteSocialPosts({String? plattform, String? quelle}) async {
    var q = _db.from('social_posts').delete().eq('user_id', _uid);
    if (plattform != null) q = q.eq('plattform', plattform);
    if (quelle != null) q = q.eq('quelle', quelle);
    await q;
  }
  static Future<List<SocialTag>> getSocialTage() async =>
      (await _rows('social_tagesstand', orderBy: 'tag', ascending: true))
          .map(SocialTag.fromJson)
          .toList();
  static Future<List<SocialPublikum>> getSocialPublikum() async =>
      (await _rows('social_publikum')).map(SocialPublikum.fromJson).toList();

  /// Legt den Kalender-Eintrag zum Planer-Eintrag an oder gleicht den verknüpften ab.
  static Future<void> planInKalender(ContentPlanItem c) async {
    final d = c.geplantFuer;
    if (d == null) throw Exception('Bitte zuerst ein Datum festlegen.');
    final daten = {
      'titel': 'Posten: ${c.titel}',
      'datum_zeit': d.toUtc().toIso8601String(),
      'projekt_id': c.projektId,
      'kunde_id': c.kundeId,
      'erledigt': c.status == 'veroeffentlicht',
      'notizen': '${ContentPlanItem.plattformLabels[c.plattform] ?? c.plattform}, '
          '${ContentPlanItem.formatLabels[c.format] ?? c.format}',
    };
    if (c.kalenderId != null) {
      final r = await _db.from('kalender').update(daten).eq('id', c.kalenderId!).select('id');
      if ((r as List).isNotEmpty) return;
    }
    final neu = await _db
        .from('kalender')
        .insert({...daten, 'typ': 'task', 'ganztaegig': false, 'user_id': _uid})
        .select('id')
        .single();
    await _db.from('content_plan').update({'kalender_id': neu['id']}).eq('id', c.id);
  }

  /// Lokale App: speichert, was direkt von Instagram geholt wurde.
  static Future<void> speichereInstagram(InstagramStand s) async {
    // scheitert beim Abruf eine Kennzahl (etwa an Instagrams Mengengrenze), bleibt der alte Wert
    await saveSocialPosts(s.beitraege, nurWerte: true);
    for (final t in s.tage) {
      await _db.from('social_tagesstand').upsert({...t, 'plattform': 'instagram', 'user_id': _uid}, onConflict: 'user_id,plattform,tag');
    }
    for (final z in s.publikum) {
      await _db.from('social_publikum').upsert({...z, 'plattform': 'instagram', 'user_id': _uid}, onConflict: 'user_id,plattform,art,schluessel');
    }
    final reichweite = s.tage.fold<int>(0, (a, t) => a + ((t['reach'] as int?) ?? 0));
    await _db.from('instagram_insights_public').upsert({
      'id': 'instagram',
      'user_id': _uid,
      'insta_username': s.konto,
      'follower_count': s.follower,
      'reach_impressions': {
        'reach': reichweite,
        'interactions': s.beitraege.fold<int>(0, (a, p) => a + p.inter),
        'konto': s.profil,
        'monat': s.monat,
      },
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'id');
  }

  // Extras
  /// Arten, von denen es nur einen gültigen Eintrag gibt; gelesen wird immer der letzte.
  static const einzelne = {
    'vorgaben', 'navigation', 'links', 'preise', 'kalkulation', 'rechnungslayout', 'logo', 'unterschrift', 'mailform', 'darstellung', 'zugaenge', 'kurzlink' //
  };

  static Future<List<Extra>> getExtras(String art, {String? bezug}) async {
    var q = _db.from('extras').select().eq('art', art);
    if (bezug != null) q = q.eq('bezug', bezug);
    final r = await q.order('created_at', ascending: true);
    final zeilen = [for (final e in r as List) Map<String, dynamic>.from(e as Map)];
    // zwei Geräte können je eine Zeile angelegt haben: die zuletzt geänderte steht am Ende und gilt
    if (einzelne.contains(art)) {
      String stand(Map<String, dynamic> z) => '${z['updated_at'] ?? z['created_at'] ?? ''}';
      zeilen.sort((a, b) => stand(a).compareTo(stand(b)));
    }
    return [for (final z in zeilen) Extra.fromJson(z)];
  }

  static Future<void> saveExtra(String art, Map<String, dynamic> daten, {String id = '', String? bezug}) =>
      _save('extras', id, {'art': art, 'bezug': bezug, 'daten': daten});

  static Future<void> deleteExtra(String id) => _delete('extras', id);

  // Verträge & Releases
  static Future<List<Vertrag>> getVertraege() async =>
      (await _rows('vertraege', orderBy: 'created_at'))
          .map(Vertrag.fromJson)
          .toList();
  static Future<void> saveVertrag(Vertrag v) => _save('vertraege', v.id, v.toJson());
  static Future<void> deleteVertrag(String id) => _delete('vertraege', id);

  // Profil & Plan
  static Future<Profil> getProfil() async {
    final row = await _db.from('profiles').select().maybeSingle();
    if (row != null) return Profil.fromJson(row);
    // Lokal nichts anlegen: ein leeres neues Profil würde beim Abgleich das ausgefüllte eines anderen Geräts verdrängen
    if (!Betrieb.lokal) await _db.from('profiles').insert({'user_id': _uid});
    return Profil(userId: _uid);
  }

  static Future<void> saveProfil(Profil p) async {
    if (Betrieb.lokal) {
      await _db.from('profiles').upsert({...p.toJson(), 'id': 'profil', 'user_id': _uid}, onConflict: 'id');
      return;
    }
    await _db.from('profiles').update(p.toJson()).eq('user_id', _uid);
  }

  /// Lokale App: Kalender-Zeilen mit allen Feldern, für den Google-Abgleich.
  static Future<List<Map<String, dynamic>>> kalenderRoh() => _rows('kalender');
  static Future<void> kalenderAendern(String id, Map<String, dynamic> werte) async {
    await _db.from('kalender').update(werte).eq('id', id);
  }

  static Future<void> kalenderAnlegen(Map<String, dynamic> werte) async {
    await _db.from('kalender').insert({...werte, 'user_id': _uid});
  }

  // Google-Kalender-Status (ohne Token)
  static Future<Map<String, dynamic>?> getGoogleStatus() async {
    if (Betrieb.lokal) {
      final z = await Zugang.laden();
      return z.googleToken.isEmpty ? null : {'google_email': z.googleMail};
    }
    final row = await _db
        .from('google_verbindungen')
        .select('google_email,last_sync')
        .maybeSingle();
    return row;
  }

  // Kalender-Feed (ICS)
  static Future<String> getFeedToken({bool renew = false}) async {
    if (Betrieb.lokal) return ''; // den Abo-Link gibt es nur online (der Server erzeugt ihn)
    if (renew) await _db.from('kalender_feeds').delete().eq('user_id', _uid);
    var row = await _db.from('kalender_feeds').select('token').maybeSingle();
    row ??= await _db
        .from('kalender_feeds')
        .insert({'user_id': _uid})
        .select('token')
        .single();
    return row['token'] as String;
  }

  // KI-Chats
  static Future<List<Map<String, dynamic>>> getChats() async {
    final rows = await _db
        .from('ki_chats')
        .select('id,titel,updated_at')
        .order('updated_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  static Future<List<Map<String, String>>> getChatMessages(String chatId) async {
    final rows = await _db
        .from('ki_nachrichten')
        .select('rolle,inhalt')
        .eq('chat_id', chatId)
        .order('created_at');
    return (rows as List)
        .map((e) => {
              'role': e['rolle'] as String,
              'content': e['inhalt'] as String,
            })
        .toList();
  }

  static Future<String> createChat(String titel) async {
    final row = await _db
        .from('ki_chats')
        .insert({'titel': titel, 'user_id': _uid})
        .select('id')
        .single();
    return row['id'] as String;
  }

  static Future<void> addChatMessage(
      String chatId, String role, String content) async {
    await _limited(() => _db.from('ki_nachrichten').insert({
          'chat_id': chatId,
          'user_id': _uid,
          'rolle': role,
          'inhalt': content,
        }));
    await _db
        .from('ki_chats')
        .update({'updated_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', chatId);
  }

  static Future<void> deleteChat(String chatId) async {
    await _db.from('ki_chats').delete().eq('id', chatId);
  }

  static Future<void> disconnectInstagram() async {
    if (Betrieb.lokal) {
      final z = await Zugang.laden();
      await Zugang.speichern(z.mit({'instagram': '', 'instagram_am': ''}));
      await _db.from('instagram_insights_public').delete().eq('user_id', _uid);
      return;
    }
    await _db.from('instagram_insights').delete().eq('user_id', _uid);
  }

  static Future<void> renameChat(String chatId, String titel) async {
    await _db.from('ki_chats').update({'titel': titel}).eq('id', chatId);
  }

  // Insights (ohne access_token via View)
  static Future<InstagramInsights?> getInsights() async {
    final row =
        await _db.from('instagram_insights_public').select().maybeSingle();
    return row == null ? null : InstagramInsights.fromJson(row);
  }
}
