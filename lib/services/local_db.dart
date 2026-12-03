import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'local_persistence_stub.dart'
    if (dart.library.io) 'local_persistence_io.dart' as persist;

/// Speichert den Gesamtstand (Tabellen mit Zeilen) als JSON.
abstract class LocalPersistence {
  Future<String?> load();
  Future<void> save(String json);
}

/// Kleiner lokaler Ersatz für die Supabase-Abfragen, die die App nutzt
/// (select, insert, update, delete, upsert mit eq, like, order, range, single, maybeSingle).
/// Zeilen liegen als JSON-Objekte je Tabelle; für eine Person mit einigen tausend Einträgen reicht das.
/// Gelöschte Zeilen bleiben als Löschmarke (`_geloescht`) erhalten, damit der Abgleich zwischen Geräten
/// ein Löschen von einem fehlenden Eintrag unterscheiden kann. Beim Zusammenführen gewinnt je Zeile der neuere `updated_at`.
/// shortcut: gesamter Stand im Speicher und als eine Datei, bei sehr großen Datenmengen auf SQLite umstellen.
class LocalDb {
  LocalDb(this._persistence);

  static LocalDb? _instance;
  /// Für Tests: eigener Speicher.
  static set instance(LocalDb db) => _instance = db;
  static LocalDb get instance => _instance ??= LocalDb(persist.createPersistence());

  final LocalPersistence _persistence;
  Map<String, List<Map<String, dynamic>>> _tables = {};
  bool _loaded = false;
  Future<void> _writeQueue = Future.value();

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    final raw = await _persistence.load();
    if (raw != null && raw.trim().isNotEmpty) {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _tables = {
        for (final e in decoded.entries)
          e.key: [for (final r in e.value as List) Map<String, dynamic>.from(r as Map)]
      };
    }
    _alteMarkenEntfernen();
    _loaded = true;
  }

  final _changes = StreamController<void>.broadcast();

  /// Meldet jede Änderung der Daten (für den Abgleich im Hintergrund).
  Stream<void> get changes => _changes.stream;

  static const _marke = '_geloescht';

  /// Zeilen mit den eigenen Schlüsseln, damit sie über den Abgleich auf andere Geräte kommen. Nie Teil eines Exports.
  static const schluesselTabelle = '_zugang';
  static const _marken_tage = 90;

  static DateTime _ts(Map<String, dynamic> r) =>
      DateTime.tryParse((r['updated_at'] ?? r['created_at'] ?? '') as String)?.toUtc() ??
      DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  Future<void> _flush() {
    _changes.add(null);
    final json = jsonEncode(_tables);
    // ein fehlgeschlagenes Speichern darf die folgenden nicht blockieren
    _writeQueue = _writeQueue.catchError((_) {}).then((_) => _persistence.save(json));
    return _writeQueue;
  }

  /// Gesamten Stand ohne gelöschte Einträge als Text, zum Sichern.
  Future<String> exportJson() async {
    await ensureLoaded();
    return const JsonEncoder.withIndent('  ').convert({
      'exportiert_am': DateTime.now().toIso8601String(),
      for (final e in _tables.entries)
        if (e.key != schluesselTabelle) e.key: e.value.where((r) => r[_marke] != true).toList(),
    });
  }

  /// Liest eine Sicherung ein: den Export dieser App oder den Datenexport der Online-Version.
  /// Eingelesene Einträge ersetzen gleichnamige (gleiche id) und gelten als neu geändert, damit sie auch beim Abgleich gewinnen.
  /// Mit [alsAlt] gelten sie als uralt: beim Abgleich gewinnt dann jede andere Fassung.
  Future<int> importJson(String text, {bool alsAlt = false}) async {
    final Object? roh;
    try {
      roh = jsonDecode(text);
    } catch (_) {
      throw const FormatException('Die Datei ist keine gültige Sicherung.');
    }
    if (roh is! Map) throw const FormatException('Die Datei ist keine gültige Sicherung.');
    await ensureLoaded();
    final now = (alsAlt ? DateTime.utc(1970) : DateTime.now().toUtc()).toIso8601String();
    var anzahl = 0;
    for (final e in roh.entries) {
      final liste = e.value;
      if (liste is! List) continue;
      final tabelle = e.key as String;
      for (final z in liste.whereType<Map>()) {
        final r = Map<String, dynamic>.from(z);
        if (tabelle == 'profiles') r['id'] = 'profil';
        if (r['id'] == null) continue;
        if (r.containsKey('user_id') || tabelle == 'profiles') r['user_id'] = 'lokal';
        r.remove(_marke);
        r['updated_at'] = now;
        final rows = _tables.putIfAbsent(tabelle, () => []);
        rows.removeWhere((x) => x['id'] == r['id']);
        rows.add(r);
        anzahl++;
      }
    }
    if (anzahl == 0) throw const FormatException('In der Datei wurden keine Einträge gefunden.');
    await _flush();
    return anzahl;
  }

  /// Entfernt alles von diesem Gerät, ohne Spuren (auch Löschmarken und Sicherungskopie).
  Future<void> wipe() async {
    _tables = {};
    _loaded = true;
    await _flush();
    await _flush(); // zweimal: auch die Sicherungskopie des vorigen Stands wird leer
  }

  /// Stand mit Löschmarken, so wie er zwischen Geräten abgeglichen wird.
  Future<String> snapshotJson() async {
    await ensureLoaded();
    return jsonEncode(_tables);
  }

  /// Führt den Stand eines anderen Geräts ein. Je Zeile gewinnt die neuere Änderung, bei Gleichstand die eigene.
  /// [lokalGeaendert]: der eigene Stand hat sich verändert. [fremdVeraltet]: der andere Stand muss den eigenen noch bekommen.
  Future<({bool lokalGeaendert, bool fremdVeraltet})> mergeJson(String remote) async {
    await ensureLoaded();
    final decoded = jsonDecode(remote) as Map<String, dynamic>;
    var lokal = false;
    var fremd = false;
    final tabellen = {...decoded.keys, ..._tables.keys};
    for (final t in tabellen) {
      final eigene = _tables[t] ?? [];
      final fremde = [for (final r in (decoded[t] as List? ?? const [])) Map<String, dynamic>.from(r as Map)];
      final eigeneId = {for (final r in eigene) r['id']: r};
      final fremdeId = {for (final r in fremde) r['id']: r};
      for (final f in fremde) {
        final e = eigeneId[f['id']];
        if (e == null) {
          eigene.add(f);
          lokal = true;
        } else if (_ts(f).isAfter(_ts(e)) ||
            // zwei noch nie geänderte Schlüssel: die Fassung am Abgleichort gilt
            (t == schluesselTabelle && _ts(f) == _ts(e) && f['wert'] != e['wert'])) {
          eigene[eigene.indexOf(e)] = f;
          lokal = true;
        } else if (_ts(e).isAfter(_ts(f))) {
          fremd = true;
        }
      }
      for (final e in eigene) {
        if (!fremdeId.containsKey(e['id'])) fremd = true;
      }
      _tables[t] = eigene;
    }
    if (lokal) await _flush();
    return (lokalGeaendert: lokal, fremdVeraltet: fremd);
  }

  /// Übernimmt geänderte Schlüssel in die Daten. Neu erfasste gelten als uralt, geänderte und entfernte als neu.
  Future<void> merkeSchluessel(Map<String, String> werte) async {
    await ensureLoaded();
    final rows = _tables[schluesselTabelle] ?? [];
    final alt = {for (final r in rows) '${r['id']}': r};
    var geaendert = false;
    for (final id in {...werte.keys, ...alt.keys}) {
      final wert = werte[id] ?? '';
      final r = alt[id];
      if (r != null && '${r['wert'] ?? ''}' == wert) continue;
      final am = r == null ? DateTime.utc(1970) : DateTime.now().toUtc();
      rows
        ..remove(r)
        ..add({'id': id, 'wert': wert, 'updated_at': am.toIso8601String()});
      geaendert = true;
    }
    if (!geaendert) return;
    _tables[schluesselTabelle] = rows;
    await _flush();
  }

  /// Schlüssel aus den Daten; ein leerer Text heißt entfernt.
  Future<Map<String, String>> schluessel() async {
    await ensureLoaded();
    return {for (final r in _tables[schluesselTabelle] ?? const <Map<String, dynamic>>[]) '${r['id']}': '${r['wert'] ?? ''}'};
  }

  /// Nimmt die Schlüssel spurlos aus den Daten, etwa vor einem unverschlüsselten Abgleich.
  Future<void> vergissSchluessel() async {
    await ensureLoaded();
    if (_tables.remove(schluesselTabelle) != null) await _flush();
  }

  /// Lebende Zeilen einer Tabelle als Kopien.
  Future<List<Map<String, dynamic>>> zeilen(String tabelle) async {
    await ensureLoaded();
    return [
      for (final r in _tables[tabelle] ?? const <Map<String, dynamic>>[])
        if (r[_marke] != true) jsonDecode(jsonEncode(r)) as Map<String, dynamic>
    ];
  }

  void _alteMarkenEntfernen() {
    final grenze = DateTime.now().toUtc().subtract(const Duration(days: _marken_tage));
    for (final rows in _tables.values) {
      rows.removeWhere((r) => r[_marke] == true && _ts(r).isBefore(grenze));
    }
  }

  /// Löscht alles. Mit Löschmarken, damit ein verbundenes Gerät die Daten nicht zurückbringt.
  Future<void> deleteAll() async {
    await ensureLoaded();
    final now = DateTime.now().toUtc().toIso8601String();
    for (final rows in _tables.values) {
      for (final r in rows) {
        final id = r['id'];
        r
          ..clear()
          ..addAll({'id': id, _marke: true, 'updated_at': now});
      }
    }
    await _flush();
  }

  LocalTable from(String table) => LocalTable(this, table);

  static String newId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    return '${h(0)}${h(1)}${h(2)}${h(3)}-${h(4)}${h(5)}-${h(6)}${h(7)}-${h(8)}${h(9)}-${h(10)}${h(11)}${h(12)}${h(13)}${h(14)}${h(15)}';
  }
}

class LocalTable {
  LocalTable(this._db, this._name);
  final LocalDb _db;
  final String _name;

  LocalQuery select([String columns = '*']) => LocalQuery(_db, _name, 'select')..returnRows = true;
  LocalQuery insert(Object data) => LocalQuery(_db, _name, 'insert')..data = data;
  LocalQuery update(Map<String, dynamic> data) => LocalQuery(_db, _name, 'update')..data = data;
  LocalQuery delete() => LocalQuery(_db, _name, 'delete');
  LocalQuery upsert(Object data, {String? onConflict}) =>
      LocalQuery(_db, _name, 'upsert')
        ..data = data
        ..conflict = onConflict?.split(',').map((e) => e.trim()).toList();
}

/// Verhält sich wie ein Future, damit `await _db.from(…).select().eq(…)` unverändert funktioniert.
class LocalQuery implements Future<dynamic> {
  LocalQuery(this._db, this._table, this._op);

  final LocalDb _db;
  final String _table;
  final String _op;
  Object? data;
  List<String>? conflict;
  bool returnRows = false;
  bool _single = false;
  bool _maybe = false;
  final _filters = <bool Function(Map<String, dynamic>)>[];
  String? _orderBy;
  bool _asc = true;
  int? _from;
  int? _to;
  Future<dynamic>? _result;

  LocalQuery eq(String col, Object? value) {
    _filters.add((r) => r[col] == value);
    return this;
  }

  LocalQuery like(String col, String pattern) {
    final re = RegExp('^${RegExp.escape(pattern).replaceAll('%', '.*').replaceAll('_', '.')}\$', dotAll: true);
    _filters.add((r) => r[col] is String && re.hasMatch(r[col] as String));
    return this;
  }

  LocalQuery order(String col, {bool ascending = true}) {
    _orderBy = col;
    _asc = ascending;
    return this;
  }

  LocalQuery range(int from, int to) {
    _from = from;
    _to = to;
    return this;
  }

  LocalQuery select([String columns = '*']) {
    returnRows = true;
    return this;
  }

  LocalQuery single() {
    _single = true;
    returnRows = true;
    return this;
  }

  LocalQuery maybeSingle() {
    _maybe = true;
    returnRows = true;
    return this;
  }

  static int _cmp(dynamic a, dynamic b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1; // NULL zuletzt, wie in Postgres
    if (b == null) return -1;
    if (a is num && b is num) return a.compareTo(b);
    return a.toString().compareTo(b.toString());
  }

  List<Map<String, dynamic>> _matching(List<Map<String, dynamic>> rows) =>
      rows.where((r) => r[LocalDb._marke] != true && _filters.every((f) => f(r))).toList();

  Future<dynamic> _run() async {
    await _db.ensureLoaded();
    final rows = _db._tables.putIfAbsent(_table, () => []);
    final now = DateTime.now().toUtc().toIso8601String();
    var out = <Map<String, dynamic>>[];

    Map<String, dynamic> neu(Map<String, dynamic> d) => {
          'id': LocalDb.newId(),
          'created_at': now,
          'updated_at': now,
          ...jsonDecode(jsonEncode(d)) as Map<String, dynamic>,
        };

    switch (_op) {
      case 'select':
        out = _matching(rows);
      case 'insert':
        final list = data is List ? (data as List).cast<Map<String, dynamic>>() : [data as Map<String, dynamic>];
        for (final d in list) {
          final r = neu(d);
          rows.add(r);
          out.add(r);
        }
        try {
          await _db._flush();
        } catch (_) {
          // was nicht gespeichert werden konnte (voller Speicher), darf spätere Änderungen nicht blockieren
          rows.removeWhere(out.contains);
          rethrow;
        }
      case 'upsert':
        final list = data is List ? (data as List).cast<Map<String, dynamic>>() : [data as Map<String, dynamic>];
        for (final d in list) {
          final key = conflict ?? ['id'];
          final i = d.containsKey(key.first)
              ? rows.indexWhere((r) => r[LocalDb._marke] != true && key.every((k) => r[k] == d[k]))
              : -1;
          if (i >= 0) {
            rows[i] = {...rows[i], ...jsonDecode(jsonEncode(d)) as Map<String, dynamic>, 'updated_at': now};
            out.add(rows[i]);
          } else {
            // id aus den Schlüsseln, damit zwei Geräte denselben Eintrag (z. B. Import) als einen erkennen
            final r = neu({
              if (conflict != null && key.every(d.containsKey)) 'id': 'k:${key.map((k) => d[k]).join('|')}',
              ...d,
            });
            rows.removeWhere((x) => x['id'] == r['id']); // alte Löschmarke ersetzen
            rows.add(r);
            out.add(r);
          }
        }
        await _db._flush();
      case 'update':
        for (final r in _matching(rows)) {
          r
            ..addAll(jsonDecode(jsonEncode(data)) as Map<String, dynamic>)
            ..['updated_at'] = now;
          out.add(r);
        }
        await _db._flush();
      case 'delete':
        final weg = _matching(rows);
        out = [for (final r in weg) Map<String, dynamic>.from(r)];
        for (final r in weg) {
          final id = r['id'];
          r
            ..clear()
            ..addAll({'id': id, LocalDb._marke: true, 'updated_at': now});
        }
        await _db._flush();
    }

    if (_orderBy != null) {
      out.sort((a, b) => _asc ? _cmp(a[_orderBy], b[_orderBy]) : _cmp(b[_orderBy], a[_orderBy]));
    }
    if (_from != null) {
      out = out.skip(_from!).take(_to! - _from! + 1).toList();
    }
    // Kopien zurückgeben, damit Aufrufer den Speicher nicht versehentlich ändern
    out = [for (final r in out) jsonDecode(jsonEncode(r)) as Map<String, dynamic>];

    if (_single) {
      if (out.length != 1) throw Exception('Erwartet war genau ein Eintrag, gefunden: ${out.length}');
      return out.first;
    }
    if (_maybe) return out.isEmpty ? null : out.first;
    return returnRows ? out : null;
  }

  Future<dynamic> get _future => _result ??= _run();

  @override
  Stream<dynamic> asStream() => _future.asStream();
  @override
  Future<dynamic> catchError(Function onError, {bool Function(Object error)? test}) =>
      _future.catchError(onError, test: test);
  @override
  Future<R> then<R>(FutureOr<R> Function(dynamic value) onValue, {Function? onError}) =>
      _future.then(onValue, onError: onError);
  @override
  Future<dynamic> timeout(Duration timeLimit, {FutureOr<dynamic> Function()? onTimeout}) =>
      _future.timeout(timeLimit, onTimeout: onTimeout);
  @override
  Future<dynamic> whenComplete(FutureOr<void> Function() action) => _future.whenComplete(action);
}
