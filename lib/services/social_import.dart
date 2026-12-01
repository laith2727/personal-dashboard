import 'dart:convert';

import 'package:csv/csv.dart';

import '../models/social.dart';

/// Liest CSV- oder JSON-Exporte (TikTok Studio, Instagram, YouTube Studio u. a.)
/// und erkennt Spalten über deutsche und englische Bezeichnungen.
class SocialImport {
  SocialImport._();

  static const _alias = <String, List<String>>{
    'datum': [
      'post time', 'posttime', 'date', 'datum', 'published', 'veröffentlicht',
      'veroeffentlicht', 'create time', 'createtime', 'timestamp', 'time', 'posted',
      'publish time', 'video publish time', 'veröffentlichungszeitpunkt', 'uhrzeit',
    ],
    'caption': [
      'video title', 'title', 'caption', 'beschreibung', 'text', 'titel',
      'description', 'video description', 'videotitel', 'bildunterschrift',
    ],
    'views': [
      'views', 'total views', 'video views', 'aufrufe', 'wiedergaben', 'plays',
      'impressions', 'impressionen', 'play count', 'ansichten',
    ],
    'reach': ['reach', 'reichweite', 'accounts reached', 'erreichte konten', 'unique viewers'],
    'likes': ['likes', 'total likes', 'gefällt mir', 'like count', 'hearts', 'digg count', 'mentions j’aime'],
    'kommentare': ['comments', 'total comments', 'kommentare', 'comment count'],
    'shares': ['shares', 'total shares', 'geteilt', 'teilungen', 'share count', 'reposts'],
    'saves': [
      'saves', 'total saves', 'gespeichert', 'speicherungen', 'bookmarks',
      'favorites', 'collect count', 'saved',
    ],
    'url': ['url', 'link', 'permalink', 'video link', 'share url', 'video url'],
    'typ': ['type', 'typ', 'media type', 'format', 'media product type'],
    'dauer': ['duration', 'dauer', 'video duration', 'videodauer'],
    'watch': [
      'average watch time', 'avg watch time', 'average time watched',
      'durchschnittliche wiedergabezeit', 'avg. watch time',
    ],
  };

  static String _norm(String s) =>
      s.replaceFirst('﻿', '').trim().toLowerCase().replaceAll(RegExp(r'[\s_\-]+'), ' ');

  static int _fnv(String s) {
    var h = 0x811c9dc5;
    for (final c in utf8.encode(s)) {
      h = ((h ^ c) * 0x01000193) & 0xFFFFFFFF;
    }
    return h;
  }

  static int? zahl(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.round();
    var s = v.toString().trim().toLowerCase();
    if (s.isEmpty || s == '-' || s == 'n/a') return null;
    var faktor = 1.0;
    if (s.endsWith('k') || s.endsWith('tsd')) {
      faktor = 1e3;
      s = s.replaceAll(RegExp(r'(k|tsd)$'), '');
    } else if (s.endsWith('m') || s.endsWith('mio')) {
      faktor = 1e6;
      s = s.replaceAll(RegExp(r'(m|mio)$'), '');
    }
    s = s.replaceAll(RegExp(r'[^\d.,]'), '');
    if (s.isEmpty) return null;
    final hatBeides = s.contains('.') && s.contains(',');
    if (hatBeides) {
      // letztes Trennzeichen ist das Komma der Dezimalstellen
      s = s.lastIndexOf(',') > s.lastIndexOf('.')
          ? s.replaceAll('.', '').replaceAll(',', '.')
          : s.replaceAll(',', '');
    } else if (s.contains(',')) {
      s = RegExp(r',\d{3}$').hasMatch(s) ? s.replaceAll(',', '') : s.replaceAll(',', '.');
    } else if (RegExp(r'\.\d{3}$').hasMatch(s) && s.split('.').length > 1) {
      s = s.replaceAll('.', '');
    }
    final d = double.tryParse(s);
    return d == null ? null : (d * faktor).round();
  }

  static DateTime? datum(dynamic v) {
    if (v == null) return null;
    if (v is num) {
      // Unix-Zeit in Sekunden oder Millisekunden
      final n = v.toInt();
      return DateTime.fromMillisecondsSinceEpoch(n > 20000000000 ? n : n * 1000);
    }
    final s = v.toString().trim();
    if (s.isEmpty) return null;
    if (RegExp(r'^\d{9,13}$').hasMatch(s)) return datum(int.parse(s));
    final iso = DateTime.tryParse(s.replaceFirst(' ', 'T'));
    if (iso != null) return iso.toLocal();
    final de = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})(?:[ ,T]+(\d{1,2}):(\d{2}))?').firstMatch(s);
    if (de != null) {
      return DateTime(int.parse(de[3]!), int.parse(de[2]!), int.parse(de[1]!),
          int.tryParse(de[4] ?? '') ?? 0, int.tryParse(de[5] ?? '') ?? 0);
    }
    final us = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})(?:[ ,T]+(\d{1,2}):(\d{2}))?').firstMatch(s);
    if (us != null) {
      return DateTime(int.parse(us[3]!), int.parse(us[1]!), int.parse(us[2]!),
          int.tryParse(us[4] ?? '') ?? 0, int.tryParse(us[5] ?? '') ?? 0);
    }
    return null;
  }

  static List<String> hashtags(String? caption) => caption == null
      ? const []
      : RegExp(r'#[\p{L}\p{N}_]+', unicode: true)
          .allMatches(caption)
          .map((m) => m[0]!.toLowerCase())
          .toSet()
          .toList();

  static String _typ(String? roh, String plattform, double? dauer) {
    final t = (roh ?? '').toLowerCase();
    if (t.contains('reel')) return 'reel';
    if (t.contains('story')) return 'story';
    if (t.contains('carousel') || t.contains('karussell') || t.contains('album')) return 'karussell';
    if (t.contains('image') || t.contains('foto') || t.contains('photo')) return 'foto';
    if (t.contains('video')) return 'video';
    return plattform == 'tiktok' ? 'video' : 'sonstige';
  }

  /// Wirft [FormatException] mit verständlicher Meldung, wenn nichts erkannt wurde.
  static List<SocialPost> parse(String inhalt, String plattform) {
    final text = inhalt.replaceFirst('﻿', '').trim();
    if (text.isEmpty) throw const FormatException('Die Datei ist leer.');
    final List<Map<String, dynamic>> zeilen;
    if (text.startsWith('{') || text.startsWith('[')) {
      zeilen = _jsonZeilen(jsonDecode(text));
    } else {
      zeilen = _csvZeilen(text);
    }
    final out = <SocialPost>[];
    for (final z in zeilen) {
      final p = _zeile(z, plattform);
      if (p != null) out.add(p);
    }
    if (out.isEmpty) {
      throw const FormatException(
          'Es wurden keine Beiträge erkannt. Erwartet werden mindestens Datum und eine Kennzahl (z. B. Aufrufe).');
    }
    return out;
  }

  static List<Map<String, dynamic>> _csvZeilen(String text) {
    final first = text.split('\n').first;
    final delim = ';'.allMatches(first).length > ','.allMatches(first).length
        ? ';'
        : (('\t'.allMatches(first).length > ','.allMatches(first).length) ? '\t' : ',');
    final rows = CsvToListConverter(
      fieldDelimiter: delim,
      eol: text.contains('\r\n') ? '\r\n' : '\n',
      shouldParseNumbers: false,
    ).convert(text);
    if (rows.length < 2) return [];
    final head = rows.first.map((e) => _norm(e.toString())).toList();
    return [
      for (final r in rows.skip(1))
        {for (var i = 0; i < head.length && i < r.length; i++) head[i]: r[i]}
    ];
  }

  static List<Map<String, dynamic>> _jsonZeilen(dynamic j) {
    List? liste;
    if (j is List) {
      liste = j;
    } else if (j is Map) {
      // Instagram-/TikTok-Exporte verschachteln die Liste unter beliebigem Schlüssel
      for (final v in j.values) {
        if (v is List && v.isNotEmpty && v.first is Map) {
          liste = v;
          break;
        }
        if (v is Map) {
          for (final w in v.values) {
            if (w is List && w.isNotEmpty && w.first is Map) {
              liste = w;
              break;
            }
          }
          if (liste != null) break;
        }
      }
    }
    if (liste == null) return [];
    return [
      for (final e in liste.whereType<Map>()) _flach(Map<String, dynamic>.from(e)),
    ];
  }

  /// Flacht verschachtelte Objekte ab; Schlüssel werden wie CSV-Header normalisiert.
  static Map<String, dynamic> _flach(Map<String, dynamic> m, [Map<String, dynamic>? out]) {
    out ??= {};
    m.forEach((k, v) {
      if (v is Map) {
        _flach(Map<String, dynamic>.from(v), out);
      } else if (v is! List) {
        out!.putIfAbsent(_norm(k), () => v);
      }
    });
    return out;
  }

  static dynamic _hole(Map<String, dynamic> z, String feld) {
    for (final a in _alias[feld]!) {
      final v = z[a];
      if (v != null && v.toString().trim().isNotEmpty) return v;
    }
    return null;
  }

  static SocialPost? _zeile(Map<String, dynamic> z, String plattform) {
    final d = datum(_hole(z, 'datum'));
    if (d == null) return null;
    final caption = _hole(z, 'caption')?.toString().trim();
    final views = zahl(_hole(z, 'views'));
    final reach = zahl(_hole(z, 'reach'));
    final likes = zahl(_hole(z, 'likes'));
    final kommentare = zahl(_hole(z, 'kommentare'));
    final shares = zahl(_hole(z, 'shares'));
    final saves = zahl(_hole(z, 'saves'));
    if ([views, reach, likes, kommentare, shares, saves].every((e) => e == null)) return null;
    final url = _hole(z, 'url')?.toString().trim();
    final dauer = zahl(_hole(z, 'dauer'))?.toDouble();
    final basis = '$plattform|${url ?? ''}|${d.toUtc().toIso8601String()}|${caption ?? ''}';
    return SocialPost(
      plattform: plattform,
      externeId: 'imp_${_fnv(basis).toRadixString(16)}',
      url: (url != null && url.startsWith('http')) ? url : null,
      typ: _typ(_hole(z, 'typ')?.toString(), plattform, dauer),
      caption: caption,
      hashtags: hashtags(caption),
      veroeffentlichtAm: d,
      views: views,
      reach: reach,
      likes: likes,
      kommentare: kommentare,
      shares: shares,
      saves: saves,
      dauerSekunden: dauer,
      wiedergabeSekunden: zahl(_hole(z, 'watch'))?.toDouble(),
      quelle: 'import',
    );
  }
}
