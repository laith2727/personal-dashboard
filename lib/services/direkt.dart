import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/social.dart';
import 'social_import.dart';

/// Lokale App: spricht mit eigenen Schlüsseln direkt mit den Anbietern, ohne Server dazwischen.
class Direkt {
  Direkt._();

  static const _ig = 'https://graph.instagram.com';
  static const _v = 'v21.0';

  static Future<Map<String, dynamic>> _get(http.Client c, Uri u) async {
    final r = await c.get(u);
    final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (r.statusCode != 200 || d['error'] != null) {
      throw Exception((d['error'] as Map?)?['message'] ?? 'Instagram-Fehler ${r.statusCode}');
    }
    return d;
  }

  static Uri _uri(String pfad, String token, Map<String, String> p) =>
      Uri.parse('$_ig$pfad').replace(queryParameters: {...p, 'access_token': token});

  /// Verlängert ein langlebiges Token (60 Tage gültig) und gibt das neue zurück.
  static Future<String> tokenVerlaengern(String token, {http.Client? client}) async {
    final d = await _get(client ?? http.Client(), _uri('/refresh_access_token', token, {'grant_type': 'ig_refresh_token'}));
    return d['access_token'] as String? ?? token;
  }

  static int? _zahl(Object? v) => v is num ? v.round() : null;

  static String _typ(Map m) => m['media_product_type'] == 'STORY'
      ? 'story'
      : m['media_product_type'] == 'REELS'
          ? 'reel'
          : switch (m['media_type']) { 'CAROUSEL_ALBUM' => 'karussell', 'IMAGE' => 'foto', 'VIDEO' => 'video', _ => 'sonstige' };

  static Future<Map<String, num?>> _kennzahlen(http.Client c, String token, String id) async {
    for (final metrik in ['reach,saved,shares,likes,comments,views,total_interactions', 'reach,saved,likes,comments', 'reach,views,replies,shares']) {
      try {
        final d = await _get(c, _uri('/$_v/$id/insights', token, {'metric': metrik}));
        return {
          for (final m in d['data'] as List)
            (m as Map)['name'] as String: ((m['values'] as List?)?.firstOrNull as Map?)?['value'] as num? ??
                (m['total_value'] as Map?)?['value'] as num?
        };
      } catch (_) {
        // ältere Beiträge kennen nicht alle Kennzahlen: kleinere Liste versuchen
      }
    }
    return {};
  }

  /// Kennzahlen, die nicht jedes Konto liefert: fehlt eine, bleibt der Rest erhalten.
  static Future<Map<String, dynamic>> _versuch(http.Client c, Uri u) async {
    try {
      return await _get(c, u);
    } catch (_) {
      return const {};
    }
  }

  static const _monatsWerte = [
    'reach', 'views', 'accounts_engaged', 'total_interactions', 'likes', 'comments', 'shares', 'saves', 'replies', 'profile_links_taps'
  ];

  /// Holt Konto, Beiträge und aktive Stories mit Kennzahlen, 30-Tage-Summen und -Verlauf sowie die Zielgruppe.
  static Future<InstagramStand> instagram(String token, {http.Client? client}) async {
    final c = client ?? http.Client();
    final ich = await _get(c, _uri('/$_v/me', token, {'fields': 'user_id,username,followers_count,media_count'}));

    final medien = <Map>[];
    Uri? weiter = _uri('/$_v/me/media', token, {
      'fields': 'id,caption,media_type,media_product_type,permalink,timestamp,like_count,comments_count,thumbnail_url',
      'limit': '50',
    });
    for (var seite = 0; seite < 6 && weiter != null; seite++) {
      final d = await _get(c, weiter);
      medien.addAll((d['data'] as List).cast<Map>());
      final n = (d['paging'] as Map?)?['next'] as String?;
      weiter = n == null ? null : Uri.parse(n);
    }
    // Stories gibt es nur, solange sie sichtbar sind (24 Stunden); gespeichert bleiben sie in der App
    final stories = await _versuch(c, _uri('/$_v/me/stories', token, {'fields': 'id,caption,media_type,media_product_type,permalink,timestamp,thumbnail_url'}));
    medien.addAll([for (final m in (stories['data'] as List? ?? const [])) {...m as Map, 'media_product_type': 'STORY'}]);
    final beitraege = <SocialPost>[];
    for (var i = 0; i < medien.length; i += 10) {
      beitraege.addAll(await Future.wait(medien.skip(i).take(10).map((m) async {
        final k = await _kennzahlen(c, token, '${m['id']}');
        final caption = m['caption'] as String?;
        num? wiedergabe;
        if (m['media_product_type'] == 'REELS') {
          final w = await _versuch(c, _uri('/$_v/${m['id']}/insights', token, {'metric': 'ig_reels_avg_watch_time'}));
          wiedergabe = (((w['data'] as List?)?.firstOrNull as Map?)?['values'] as List?)?.firstOrNull?['value'] as num?;
        }
        return SocialPost(
          plattform: 'instagram',
          externeId: '${m['id']}',
          url: m['permalink'] as String?,
          typ: _typ(m),
          caption: caption,
          hashtags: SocialImport.hashtags(caption),
          veroeffentlichtAm: SocialImport.datum(m['timestamp']) ?? DateTime.now(),
          views: _zahl(k['views']),
          reach: _zahl(k['reach']),
          likes: _zahl(k['likes']) ?? _zahl(m['like_count']),
          kommentare: _zahl(k['comments']) ?? _zahl(m['comments_count']),
          shares: _zahl(k['shares']),
          saves: _zahl(k['saved']),
          interaktionen: _zahl(k['total_interactions']),
          wiedergabeSekunden: wiedergabe == null ? null : wiedergabe / 1000,
          vorschauUrl: m['thumbnail_url'] as String?,
          quelle: 'api',
        );
      })));
    }

    final jetzt = DateTime.now();
    final seit = '${jetzt.subtract(const Duration(days: 29)).millisecondsSinceEpoch ~/ 1000}';
    final bis = '${jetzt.millisecondsSinceEpoch ~/ 1000}';
    final heute = jetzt.toUtc().toIso8601String().substring(0, 10);
    final tage = <String, Map<String, dynamic>>{
      heute: {'tag': heute, 'follower': _zahl(ich['followers_count'])}
    };
    try {
      final d = await _get(c, _uri('/$_v/me/insights', token, {'metric': 'reach', 'period': 'day', 'metric_type': 'time_series', 'since': seit, 'until': bis}));
      for (final v in (((d['data'] as List).firstOrNull as Map?)?['values'] as List? ?? const [])) {
        final t = ((v as Map)['end_time'] as String).substring(0, 10);
        (tage[t] ??= {'tag': t})['reach'] = _zahl(v['value']);
      }
    } catch (_) {}

    final publikum = <Map<String, dynamic>>[];
    for (final (feld, art) in const [('country', 'land'), ('city', 'stadt'), ('age', 'alter'), ('gender', 'geschlecht')]) {
      try {
        final d = await _get(c, _uri('/$_v/me/insights', token, {'metric': 'follower_demographics', 'period': 'lifetime', 'metric_type': 'total_value', 'breakdown': feld}));
        final erg = ((((d['data'] as List).first as Map)['total_value']['breakdowns'] as List).first as Map)['results'] as List;
        for (final r in erg) {
          publikum.add({'art': art, 'schluessel': ((r as Map)['dimension_values'] as List).join(' / '), 'wert': r['value']});
        }
      } catch (_) {} // erst ab 100 Followern verfügbar
    }

    final mehr = await _versuch(c, _uri('/$_v/me', token, {'fields': 'name,biography,follows_count,website'}));
    final monat = <String, num>{};
    await Future.wait(_monatsWerte.map((w) async {
      final d = await _versuch(c, _uri('/$_v/me/insights', token, {'metric': w, 'period': 'day', 'metric_type': 'total_value', 'since': seit, 'until': bis}));
      final v = (((d['data'] as List?)?.firstOrNull as Map?)?['total_value'] as Map?)?['value'] as num?;
      if (v != null) monat[w] = v;
    }));

    return InstagramStand(
      profil: {
        if (ich['media_count'] != null) 'media_count': ich['media_count'],
        for (final f in const ['name', 'biography', 'follows_count', 'website'])
          if (mehr[f] != null) f: mehr[f],
      },
      monat: {
        for (final w in _monatsWerte)
          if (monat[w] != null) w: monat[w]!
      },
      konto: ich['username'] as String? ?? '',
      follower: _zahl(ich['followers_count']) ?? 0,
      beitraege: beitraege,
      tage: tage.values.toList(),
      publikum: publikum,
    );
  }
}

class InstagramStand {
  InstagramStand({required this.konto, required this.follower, required this.beitraege, required this.tage, required this.publikum, this.profil = const {}, this.monat = const {}});
  final Map<String, dynamic> profil;
  final Map<String, num> monat;
  final String konto;
  final int follower;
  final List<SocialPost> beitraege;
  final List<Map<String, dynamic>> tage;
  final List<Map<String, dynamic>> publikum;
}
