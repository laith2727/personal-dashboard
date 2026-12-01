import '../models/social.dart';

class FormatStat {
  final String typ;
  final int anzahl;
  final double? avgEr;
  final double? avgReach;
  final double? avgViews;
  final double avgInter;
  FormatStat(this.typ, this.anzahl, this.avgEr, this.avgReach, this.avgViews, this.avgInter);
}

class HashtagStat {
  final String tag;
  final int anzahl;
  final double? avgEr;
  final double avgInter;
  HashtagStat(this.tag, this.anzahl, this.avgEr, this.avgInter);
}

class SlotStat {
  final int wochentag; // 1 = Montag … 7 = Sonntag
  final int block; // 0..7 (je 3 Stunden)
  final int anzahl;
  final double score;
  SlotStat(this.wochentag, this.block, this.anzahl, this.score);

  String get label =>
      '${SocialAnalytics.wochentage[wochentag - 1]}, ${block * 3}–${block * 3 + 3} Uhr';
}

class Summary {
  final int beitraege;
  final int views;
  final int reach;
  final int interaktionen;
  final int likes;
  final int kommentare;
  final int shares;
  final int saves;
  final double? avgEr;
  final double? medianEr;
  Summary({
    required this.beitraege,
    required this.views,
    required this.reach,
    required this.interaktionen,
    required this.likes,
    required this.kommentare,
    required this.shares,
    required this.saves,
    required this.avgEr,
    required this.medianEr,
  });
}

class SocialAnalytics {
  SocialAnalytics._();

  static const wochentage = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];

  static double? _avg(Iterable<double> v) {
    final l = v.toList();
    if (l.isEmpty) return null;
    return l.reduce((a, b) => a + b) / l.length;
  }

  static double? _median(List<double> v) {
    if (v.isEmpty) return null;
    final s = [...v]..sort();
    final m = s.length ~/ 2;
    return s.length.isOdd ? s[m] : (s[m - 1] + s[m]) / 2;
  }

  static Summary summary(List<SocialPost> p) {
    int sum(int? Function(SocialPost) f) => p.fold(0, (a, x) => a + (f(x) ?? 0));
    final ers = p.map((x) => x.er).whereType<double>().toList();
    return Summary(
      beitraege: p.length,
      views: sum((x) => x.views),
      reach: sum((x) => x.reach),
      interaktionen: p.fold(0, (a, x) => a + x.inter),
      likes: sum((x) => x.likes),
      kommentare: sum((x) => x.kommentare),
      shares: sum((x) => x.shares),
      saves: sum((x) => x.saves),
      avgEr: _avg(ers),
      medianEr: _median(ers),
    );
  }

  static List<FormatStat> byFormat(List<SocialPost> p) {
    final groups = <String, List<SocialPost>>{};
    for (final x in p) {
      groups.putIfAbsent(x.typ, () => []).add(x);
    }
    final out = groups.entries.map((e) {
      final l = e.value;
      return FormatStat(
        e.key,
        l.length,
        _avg(l.map((x) => x.er).whereType<double>()),
        _avg(l.where((x) => x.reach != null).map((x) => x.reach!.toDouble())),
        _avg(l.where((x) => x.views != null).map((x) => x.views!.toDouble())),
        _avg(l.map((x) => x.inter.toDouble())) ?? 0,
      );
    }).toList()
      ..sort((a, b) => (b.avgEr ?? -1).compareTo(a.avgEr ?? -1));
    return out;
  }

  /// Wert eines Beitrags für Zeit-/Hashtag-Auswertungen: ER, sonst Interaktionen.
  static double _score(SocialPost x, bool nutzeEr) =>
      nutzeEr ? (x.er ?? 0) : x.inter.toDouble();

  static bool _hatEr(List<SocialPost> p) => p.where((x) => x.er != null).length >= p.length / 2;

  /// Heatmap: Wochentag × 3-Stunden-Block, Durchschnittswert je Zelle.
  static Map<int, Map<int, SlotStat>> heatmap(List<SocialPost> p) {
    final nutzeEr = _hatEr(p);
    final cells = <String, List<double>>{};
    for (final x in p) {
      final d = x.veroeffentlichtAm;
      cells.putIfAbsent('${d.weekday}-${d.hour ~/ 3}', () => []).add(_score(x, nutzeEr));
    }
    final out = <int, Map<int, SlotStat>>{};
    cells.forEach((k, v) {
      final parts = k.split('-').map(int.parse).toList();
      out.putIfAbsent(parts[0], () => {})[parts[1]] =
          SlotStat(parts[0], parts[1], v.length, v.reduce((a, b) => a + b) / v.length);
    });
    return out;
  }

  static bool heatmapNutztEr(List<SocialPost> p) => _hatEr(p);

  static List<SlotStat> topSlots(List<SocialPost> p, {int n = 3}) {
    final all = heatmap(p).values.expand((m) => m.values).toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    final reliable = all.where((s) => s.anzahl >= 2).toList();
    return (reliable.length >= n ? reliable : all).take(n).toList();
  }

  static List<HashtagStat> hashtags(List<SocialPost> p, {int minCount = 2}) {
    final nutzeEr = _hatEr(p);
    final m = <String, List<SocialPost>>{};
    for (final x in p) {
      for (final h in x.hashtags) {
        m.putIfAbsent(h, () => []).add(x);
      }
    }
    final out = m.entries.where((e) => e.value.length >= minCount).map((e) {
      final l = e.value;
      return HashtagStat(
        e.key,
        l.length,
        nutzeEr ? _avg(l.map((x) => x.er).whereType<double>()) : null,
        _avg(l.map((x) => x.inter.toDouble())) ?? 0,
      );
    }).toList()
      ..sort((a, b) => nutzeEr
          ? (b.avgEr ?? -1).compareTo(a.avgEr ?? -1)
          : b.avgInter.compareTo(a.avgInter));
    return out;
  }

  /// Wirkung der Hashtag-Anzahl: Gruppen 0–5, 6–15, 16+.
  static Map<String, double?> byHashtagCount(List<SocialPost> p) {
    final nutzeEr = _hatEr(p);
    double? avg(bool Function(int) f) {
      final l = p.where((x) => f(x.hashtags.length));
      return _avg(l.map((x) => _score(x, nutzeEr)));
    }

    return {
      '0–5': avg((n) => n <= 5),
      '6–15': avg((n) => n > 5 && n <= 15),
      '16+': avg((n) => n > 15),
    };
  }

  static Map<String, double?> byCaptionLength(List<SocialPost> p) {
    final nutzeEr = _hatEr(p);
    int len(SocialPost x) => (x.caption ?? '').replaceAll(RegExp(r'#\S+'), '').trim().length;
    double? avg(bool Function(int) f) =>
        _avg(p.where((x) => f(len(x))).map((x) => _score(x, nutzeEr)));
    return {
      'kurz (bis 100)': avg((n) => n <= 100),
      'mittel (101–300)': avg((n) => n > 100 && n <= 300),
      'lang (über 300)': avg((n) => n > 300),
    };
  }

  /// Beiträge pro Woche der letzten [weeks] Wochen (älteste zuerst).
  static List<MapEntry<DateTime, int>> postsPerWeek(List<SocialPost> p, {int weeks = 12}) {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final out = <MapEntry<DateTime, int>>[];
    for (var i = weeks - 1; i >= 0; i--) {
      final start = monday.subtract(Duration(days: 7 * i));
      final end = start.add(const Duration(days: 7));
      out.add(MapEntry(
        start,
        p.where((x) => !x.veroeffentlichtAm.isBefore(start) && x.veroeffentlichtAm.isBefore(end)).length,
      ));
    }
    return out;
  }

  /// ER-Verlauf je Monat (älteste zuerst).
  static List<MapEntry<DateTime, double>> erPerMonth(List<SocialPost> p) {
    final m = <DateTime, List<double>>{};
    for (final x in p) {
      final e = x.er;
      if (e == null) continue;
      m.putIfAbsent(DateTime(x.veroeffentlichtAm.year, x.veroeffentlichtAm.month), () => []).add(e);
    }
    final keys = m.keys.toList()..sort();
    return [for (final k in keys) MapEntry(k, m[k]!.reduce((a, b) => a + b) / m[k]!.length)];
  }

  static List<SocialPost> rank(List<SocialPost> p, String metrik, {bool absteigend = true}) {
    num wert(SocialPost x) => switch (metrik) {
          'er' => x.er ?? -1,
          'views' => x.views ?? -1,
          'reach' => x.reach ?? -1,
          'likes' => x.likes ?? -1,
          'shares' => x.shares ?? -1,
          'saves' => x.saves ?? -1,
          'kommentare' => x.kommentare ?? -1,
          _ => x.inter,
        };
    final l = p.where((x) => wert(x) >= 0).toList()
      ..sort((a, b) => absteigend ? wert(b).compareTo(wert(a)) : wert(a).compareTo(wert(b)));
    return l;
  }

  /// Regelbasierte Empfehlungen in förmlicher Anrede.
  static List<String> empfehlungen(List<SocialPost> p) {
    final out = <String>[];
    final mitDaten = p.where((x) => x.hatKennzahlen).toList();
    if (mitDaten.length < 5) {
      return [
        'Für belastbare Empfehlungen brauchen wir mindestens 5 Beiträge mit Kennzahlen. '
            'Aktuell liegen ${mitDaten.length} vor.',
      ];
    }
    final nutzeEr = _hatEr(mitDaten);
    final einheit = nutzeEr ? 'Engagement-Rate' : 'Interaktionen';

    final formate = byFormat(mitDaten).where((f) => f.anzahl >= 2).toList();
    if (formate.length >= 2) {
      final b = formate.first;
      final s = formate.last;
      if (b.typ != s.typ && (b.avgEr ?? 0) > 0) {
        out.add(
          '${SocialPost.typLabels[b.typ] ?? b.typ}s erzielen mit durchschnittlich '
          '${(b.avgEr ?? 0).toStringAsFixed(1)} % die höchste Engagement-Rate, '
          '${SocialPost.typLabels[s.typ] ?? s.typ}s mit ${(s.avgEr ?? 0).toStringAsFixed(1)} % die niedrigste. '
          'Setzen Sie bevorzugt auf das stärkere Format.',
        );
      }
    }

    final slots = topSlots(mitDaten, n: 1);
    if (slots.isNotEmpty && slots.first.anzahl >= 2) {
      out.add('Ihre Beiträge funktionieren am besten ${slots.first.label} '
          '(${slots.first.anzahl} Beiträge, höchster Durchschnitt bei $einheit).');
    }

    final hc = byHashtagCount(mitDaten);
    final best = hc.entries.where((e) => e.value != null).toList()
      ..sort((a, b) => b.value!.compareTo(a.value!));
    if (best.length >= 2 && best.first.value! > best.last.value! * 1.15) {
      out.add('Beiträge mit ${best.first.key} Hashtags schneiden bei $einheit am besten ab. '
          'Testen Sie diese Menge gezielt.');
    }

    final cl = byCaptionLength(mitDaten);
    final cb = cl.entries.where((e) => e.value != null).toList()
      ..sort((a, b) => b.value!.compareTo(a.value!));
    if (cb.length >= 2 && cb.first.value! > cb.last.value! * 1.15) {
      out.add('Texte der Länge „${cb.first.key}“ erzielen die beste $einheit.');
    }

    final wochen = postsPerWeek(p, weeks: 8);
    final avgWoche = wochen.fold<int>(0, (a, e) => a + e.value) / wochen.length;
    if (avgWoche < 2) {
      out.add('Sie veröffentlichen im Schnitt nur ${avgWoche.toStringAsFixed(1)} Beiträge pro Woche. '
          'Für stetiges Wachstum werden 3 bis 5 Beiträge pro Woche empfohlen.');
    }

    final saves = mitDaten.where((x) => x.saves != null && (x.reach ?? 0) > 0).toList();
    if (saves.length >= 5) {
      final top = rank(saves, 'saves').first;
      out.add('Der Beitrag mit den meisten Speicherungen (${top.saves}) '
          'liefert Hinweise auf besonders nützliche Inhalte. Wiederholen Sie dieses Thema.');
    }

    return out.isEmpty
        ? ['Bisher zeigen sich keine auffälligen Muster. Mit mehr Beiträgen werden die Empfehlungen genauer.']
        : out;
  }
}
