import 'dart:convert';

import 'package:fl_chart/fl_chart.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'instagram_view.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/social.dart';
import '../../services/edge_api.dart';
import '../../services/social_analytics.dart';
import '../../services/social_import.dart';
import '../../services/supabase_service.dart';
import '../widgets/confirm.dart';

String _n(num? v) {
  if (v == null) return '–';
  if (v.abs() >= 1e6) return '${(v / 1e6).toStringAsFixed(1)} Mio.';
  if (v.abs() >= 1e4) return '${(v / 1e3).toStringAsFixed(1)} Tsd.';
  return NumberFormat.decimalPattern('de').format(v.round());
}

String _p(double? v) =>
    v == null ? '–' : '${v.toStringAsFixed(1).replaceAll('.', ',')} %';

class SocialAnalyticsView extends StatefulWidget {
  const SocialAnalyticsView({super.key});

  @override
  State<SocialAnalyticsView> createState() => _SocialAnalyticsViewState();
}

class _SocialAnalyticsViewState extends State<SocialAnalyticsView> {
  List<SocialPost> _alle = [];
  List<SocialTag> _tage = [];
  List<SocialPublikum> _publikum = [];
  bool _laedt = true;
  bool _busy = false;
  String? _fehler;
  String _plattform = 'alle';
  int _tageFilter = 90; // 0 = alles
  String _sort = 'er';
  String _importPlattform = 'tiktok';

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    setState(() {
      _laedt = true;
      _fehler = null;
    });
    try {
      final r = await Future.wait([
        SupabaseService.getSocialPosts(),
        SupabaseService.getSocialTage(),
        SupabaseService.getSocialPublikum(),
      ]);
      if (!mounted) return;
      setState(() {
        _alle = r[0] as List<SocialPost>;
        _tage = r[1] as List<SocialTag>;
        _publikum = r[2] as List<SocialPublikum>;
      });
    } catch (e) {
      if (mounted) setState(() => _fehler = '$e');
    } finally {
      if (mounted) setState(() => _laedt = false);
    }
  }

  /// Neu laden ohne Ladekreis, damit der offene Reiter stehen bleibt.
  Future<void> _leiseLaden() async {
    try {
      final r = await Future.wait([SupabaseService.getSocialPosts(), SupabaseService.getSocialTage(), SupabaseService.getSocialPublikum()]);
      if (!mounted) return;
      setState(() {
        _alle = r[0] as List<SocialPost>;
        _tage = r[1] as List<SocialTag>;
        _publikum = r[2] as List<SocialPublikum>;
      });
    } catch (_) {}
  }

  List<SocialPost> get _posts {
    final grenze = _tageFilter == 0
        ? null
        : DateTime.now().subtract(Duration(days: _tageFilter));
    return _alle
        .where((p) =>
            (_plattform == 'alle' || p.plattform == _plattform) &&
            (grenze == null || p.veroeffentlichtAm.isAfter(grenze)))
        .toList();
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _sync() async {
    setState(() => _busy = true);
    try {
      final r = await EdgeApi.instagramSync();
      _snack(
          'Instagram aktualisiert: ${r['beitraege']} Beiträge, ${r['tage']} Tage.');
      await _laden();
    } catch (e) {
      _snack('Synchronisierung fehlgeschlagen: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'json', 'txt'],
      withData: true,
    );
    final bytes = res?.files.single.bytes;
    if (bytes == null) return;
    setState(() => _busy = true);
    try {
      final posts = SocialImport.parse(
          utf8.decode(bytes, allowMalformed: true), _importPlattform);
      await SupabaseService.saveSocialPosts(posts);
      _snack('${posts.length} Beiträge importiert.');
      await _laden();
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (e) {
      _snack('Import fehlgeschlagen: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loeschen(
      {String? plattform, String? quelle, required String was}) async {
    if (!await confirmDelete(context, '$was löschen?',
        hint:
            'Die Beiträge werden dauerhaft entfernt. Ein späterer Import oder Abgleich stellt sie wieder her.')) {
      return;
    }
    try {
      await SupabaseService.deleteSocialPosts(
          plattform: plattform, quelle: quelle);
      await _laden();
    } catch (e) {
      _snack('Löschen fehlgeschlagen: $e');
    }
  }

  Future<void> _manuell() async {
    final neu = await Navigator.of(context).push<SocialPost>(
        MaterialPageRoute(builder: (_) => const _ManuellView()));
    if (neu == null) return;
    try {
      await SupabaseService.saveSocialPosts([neu]);
      await _laden();
    } catch (e) {
      _snack('Speichern fehlgeschlagen: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Instagram und Social'),
          actions: [
            IconButton(
                tooltip: 'Aktualisieren',
                onPressed: _laden,
                icon: const Icon(Icons.refresh)),
          ],
          bottom: const TabBar(isScrollable: true, tabs: [
            Tab(text: 'Übersicht'),
            Tab(text: 'Konto'),
            Tab(text: 'Beiträge'),
            Tab(text: 'Beste Zeiten'),
            Tab(text: 'Inhalte'),
            Tab(text: 'Publikum'),
            Tab(text: 'Daten'),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _manuell,
          icon: const Icon(Icons.add),
          label: const Text('Beitrag'),
        ),
        body: _laedt
            ? const Center(child: CircularProgressIndicator())
            : _fehler != null
                ? Center(child: Text('Fehler: $_fehler'))
                : Column(children: [
                    _filter(),
                    Expanded(
                      child: TabBarView(children: [
                        _uebersicht(),
                        InstagramKonto(onGeaendert: _leiseLaden),
                        _beitraege(),
                        _zeiten(),
                        _inhalte(),
                        _publikumTab(),
                        _daten(),
                      ]),
                    ),
                  ]),
      ),
    );
  }

  Widget _filter() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'alle', label: Text('Alle')),
                  ButtonSegment(value: 'instagram', label: Text('Instagram')),
                  ButtonSegment(value: 'tiktok', label: Text('TikTok')),
                ],
                selected: {_plattform},
                onSelectionChanged: (s) => setState(() => _plattform = s.first),
              ),
              DropdownButton<int>(
                value: _tageFilter,
                items: const [
                  DropdownMenuItem(value: 30, child: Text('30 Tage')),
                  DropdownMenuItem(value: 90, child: Text('90 Tage')),
                  DropdownMenuItem(value: 365, child: Text('12 Monate')),
                  DropdownMenuItem(value: 0, child: Text('Gesamt')),
                ],
                onChanged: (v) => setState(() => _tageFilter = v ?? 90),
              ),
            ]),
      );

  Widget _leer() => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Noch keine Daten im gewählten Bereich. Verbinden Sie Instagram oder importieren Sie '
            'eine Datei im Tab „Daten“, oder legen Sie einen Beitrag manuell an.',
            textAlign: TextAlign.center,
          ),
        ),
      );

  Widget _kpi(String label, String wert, {String? hinweis}) => Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: 130,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(wert, style: Theme.of(context).textTheme.headlineSmall),
              if (hinweis != null)
                Text(hinweis, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      );

  Widget _titel(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium),
      );

  // ---------- Übersicht ----------
  Widget _uebersicht() {
    final p = _posts;
    if (p.isEmpty && _tage.isEmpty) return _leer();
    final s = SocialAnalytics.summary(p);
    final scheme = Theme.of(context).colorScheme;
    final ig = _tage
        .where((t) => t.plattform == 'instagram' && t.follower != null)
        .toList();
    final wochen = SocialAnalytics.postsPerWeek(p, weeks: 12);
    final erMonat = SocialAnalytics.erPerMonth(p);
    // aus den Ständen selbst: die lokale App bekommt keinen fertigen Tageszuwachs
    final staende = ig.where((t) => t.follower != null).toList();
    final zuwachs = staende.length < 2 ? null : staende.last.follower! - staende.first.follower!;

    return ListView(padding: const EdgeInsets.all(12), children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        _kpi('Beiträge', _n(s.beitraege)),
        _kpi('Aufrufe', _n(s.views)),
        _kpi('Reichweite', _n(s.reach)),
        _kpi('Interaktionen', _n(s.interaktionen)),
        _kpi('Ø Engagement', _p(s.avgEr), hinweis: 'Median ${_p(s.medianEr)}'),
        if (staende.isNotEmpty)
          _kpi('Follower', _n(staende.last.follower),
              hinweis: zuwachs == null
                  ? null
                  : '${zuwachs >= 0 ? '+' : ''}$zuwachs in ${staende.last.tag.difference(staende.first.tag).inDays} Tagen'),
      ]),
      _titel('Empfehlungen'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final e in SocialAnalytics.empfehlungen(_posts))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.lightbulb_outline, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(e)),
                    ]),
              ),
          ]),
        ),
      ),
      if (ig.length >= 2) ...[
        _titel('Follower-Entwicklung (Instagram)'),
        SizedBox(
          height: 200,
          child: LineChart(LineChartData(
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: (ig.length / 4).ceilToDouble().clamp(1, 100),
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= ig.length) return const SizedBox();
                    return Text(DateFormat('d.M.').format(ig[i].tag),
                        style: const TextStyle(fontSize: 10));
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 44,
                  getTitlesWidget: (v, _) =>
                      Text(_n(v), style: const TextStyle(fontSize: 10)),
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var i = 0; i < ig.length; i++)
                    FlSpot(i.toDouble(), ig[i].follower!.toDouble())
                ],
                isCurved: true,
                color: scheme.primary,
                dotData: const FlDotData(show: false),
                belowBarData: BarAreaData(
                    show: true, color: scheme.primary.withOpacity(.12)),
              ),
            ],
          )),
        ),
      ],
      _titel('Beiträge pro Woche'),
      SizedBox(
        height: 160,
        child: BarChart(BarChartData(
          gridData: const FlGridData(show: true, drawVerticalLine: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: const AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true, reservedSize: 26, interval: 1)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                interval: 3,
                getTitlesWidget: (v, _) {
                  final i = v.toInt();
                  if (i < 0 || i >= wochen.length) return const SizedBox();
                  return Text(DateFormat('d.M.').format(wochen[i].key),
                      style: const TextStyle(fontSize: 10));
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < wochen.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                    toY: wochen[i].value.toDouble(),
                    color: scheme.primary,
                    width: 12),
              ]),
          ],
        )),
      ),
      if (erMonat.length >= 2) ...[
        _titel('Engagement-Rate pro Monat'),
        SizedBox(
          height: 180,
          child: LineChart(LineChartData(
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, _) => Text('${v.toStringAsFixed(0)} %',
                      style: const TextStyle(fontSize: 10)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: (erMonat.length / 4).ceilToDouble().clamp(1, 100),
                  getTitlesWidget: (v, _) {
                    final i = v.toInt();
                    if (i < 0 || i >= erMonat.length) return const SizedBox();
                    return Text(
                        DateFormat('MMM yy', 'de_DE').format(erMonat[i].key),
                        style: const TextStyle(fontSize: 10));
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var i = 0; i < erMonat.length; i++)
                    FlSpot(i.toDouble(), erMonat[i].value)
                ],
                isCurved: true,
                color: scheme.tertiary,
              ),
            ],
          )),
        ),
      ],
      const SizedBox(height: 80),
    ]);
  }

  // ---------- Beiträge ----------
  Widget _beitraege() {
    final l = SocialAnalytics.rank(_posts, _sort);
    if (_posts.isEmpty) return _leer();
    const sortOpts = {
      'er': 'Engagement-Rate',
      'views': 'Aufrufe',
      'reach': 'Reichweite',
      'likes': 'Likes',
      'kommentare': 'Kommentare',
      'shares': 'Shares',
      'saves': 'Speicherungen',
      'inter': 'Interaktionen',
    };
    final df = DateFormat('d.M.yyyy HH:mm');
    return ListView(padding: const EdgeInsets.all(12), children: [
      Row(children: [
        const Text('Sortiert nach: '),
        DropdownButton<String>(
          value: _sort,
          items: [
            for (final e in sortOpts.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value))
          ],
          onChanged: (v) => setState(() => _sort = v ?? 'er'),
        ),
      ]),
      for (final x in l.take(200))
        Card(
          child: ListTile(
            leading: Icon(switch (x.typ) {
              'reel' || 'video' => Icons.movie_outlined,
              'karussell' => Icons.view_carousel_outlined,
              'story' => Icons.amp_stories_outlined,
              _ => Icons.image_outlined,
            }),
            title: Text(
              (x.caption ?? '').isEmpty ? '(ohne Text)' : x.caption!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${SocialPost.plattformLabels[x.plattform] ?? x.plattform} · ${SocialPost.typLabels[x.typ] ?? x.typ} · ${df.format(x.veroeffentlichtAm)}\n'
              'Aufrufe ${_n(x.views)} · Reichweite ${_n(x.reach)} · Likes ${_n(x.likes)} · Komm. ${_n(x.kommentare)} · '
              'Shares ${_n(x.shares)} · Gespeichert ${_n(x.saves)} · ER ${_p(x.er)}',
            ),
            isThreeLine: true,
            trailing: PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'open' && x.url != null) {
                  await launchUrl(Uri.parse(x.url!),
                      mode: LaunchMode.externalApplication);
                }
                if (v == 'edit') {
                  final neu = await Navigator.of(context).push<SocialPost>(
                      MaterialPageRoute(
                          builder: (_) => _ManuellView(vorlage: x)));
                  if (neu != null && mounted) {
                    await SupabaseService.saveSocialPosts([neu]);
                    await _laden();
                  }
                }
                if (v == 'del' &&
                    mounted &&
                    await confirmDelete(context, 'Beitrag löschen?')) {
                  await SupabaseService.deleteSocialPost(x.id);
                  await _laden();
                }
              },
              itemBuilder: (_) => [
                if (x.url != null)
                  const PopupMenuItem(value: 'open', child: Text('Öffnen')),
                const PopupMenuItem(value: 'edit', child: Text('Bearbeiten')),
                const PopupMenuItem(value: 'del', child: Text('Löschen')),
              ],
            ),
          ),
        ),
      const SizedBox(height: 80),
    ]);
  }

  // ---------- Beste Zeiten ----------
  Widget _zeiten() {
    final p = _posts.where((x) => x.hatKennzahlen).toList();
    if (p.length < 3) return _leer();
    final map = SocialAnalytics.heatmap(p);
    final maxScore = map.values
        .expand((m) => m.values)
        .fold<double>(0, (a, s) => s.score > a ? s.score : a);
    final scheme = Theme.of(context).colorScheme;
    final einheit = SocialAnalytics.heatmapNutztEr(p)
        ? 'Ø Engagement-Rate'
        : 'Ø Interaktionen';
    return ListView(padding: const EdgeInsets.all(12), children: [
      Text(
          'Wann funktionieren Ihre Beiträge am besten? Bewertung: $einheit je Zeitfenster.',
          style: Theme.of(context).textTheme.bodyMedium),
      _titel('Beste Zeitfenster'),
      for (final s in SocialAnalytics.topSlots(p))
        ListTile(
          dense: true,
          leading: const Icon(Icons.schedule),
          title: Text(s.label),
          subtitle: Text(
              '${s.anzahl} Beiträge · Ø ${s.score.toStringAsFixed(1).replaceAll('.', ',')}'),
        ),
      _titel('Heatmap (Wochentag × Uhrzeit)'),
      Row(children: [
        const SizedBox(width: 34),
        for (var b = 0; b < 8; b++)
          Expanded(
              child: Center(
                  child:
                      Text('${b * 3}', style: const TextStyle(fontSize: 10)))),
      ]),
      for (var d = 1; d <= 7; d++)
        Row(children: [
          SizedBox(width: 34, child: Text(SocialAnalytics.wochentage[d - 1])),
          for (var b = 0; b < 8; b++)
            Expanded(
              child: Tooltip(
                message: map[d]?[b] == null
                    ? 'Keine Beiträge'
                    : '${map[d]![b]!.anzahl} Beiträge · Ø ${map[d]![b]!.score.toStringAsFixed(1)}',
                child: Container(
                  height: 34,
                  margin: const EdgeInsets.all(1.5),
                  decoration: BoxDecoration(
                    color: map[d]?[b] == null || maxScore == 0
                        ? scheme.surfaceContainerHighest.withOpacity(.4)
                        : scheme.primary.withOpacity(
                            .15 + .85 * (map[d]![b]!.score / maxScore)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Center(
                    child: Text(
                        map[d]?[b] == null ? '' : '${map[d]![b]!.anzahl}',
                        style: const TextStyle(fontSize: 10)),
                  ),
                ),
              ),
            ),
        ]),
      const SizedBox(height: 8),
      Text(
          'Zahl in der Zelle = Anzahl der Beiträge. Zellen mit nur einem Beitrag sind wenig aussagekräftig.',
          style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  // ---------- Inhalte ----------
  Widget _inhalte() {
    final p = _posts.where((x) => x.hatKennzahlen).toList();
    if (p.isEmpty) return _leer();
    final formate = SocialAnalytics.byFormat(p);
    final tags = SocialAnalytics.hashtags(p).take(15).toList();
    final hc = SocialAnalytics.byHashtagCount(p);
    final cl = SocialAnalytics.byCaptionLength(p);
    final nutzeEr = SocialAnalytics.heatmapNutztEr(p);
    String f(double? v) =>
        v == null ? '–' : (nutzeEr ? _p(v) : v.toStringAsFixed(0));
    final maxEr =
        formate.fold<double>(0, (a, e) => (e.avgEr ?? 0) > a ? e.avgEr! : a);
    return ListView(padding: const EdgeInsets.all(12), children: [
      _titel('Formate im Vergleich'),
      for (final e in formate)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                '${SocialPost.typLabels[e.typ] ?? e.typ} · ${e.anzahl} Beiträge · '
                'Ø ER ${_p(e.avgEr)} · Ø Reichweite ${_n(e.avgReach)} · Ø Aufrufe ${_n(e.avgViews)}'),
            const SizedBox(height: 4),
            LinearProgressIndicator(
                value: maxEr == 0 ? 0 : (e.avgEr ?? 0) / maxEr, minHeight: 8),
          ]),
        ),
      _titel('Anzahl Hashtags'),
      for (final e in hc.entries)
        ListTile(
            dense: true,
            title: Text('${e.key} Hashtags'),
            trailing: Text(f(e.value))),
      _titel('Textlänge'),
      for (final e in cl.entries)
        ListTile(dense: true, title: Text(e.key), trailing: Text(f(e.value))),
      _titel('Stärkste Hashtags (mind. 2 Verwendungen)'),
      if (tags.isEmpty) const Text('Noch zu wenige wiederholte Hashtags.'),
      for (final t in tags)
        ListTile(
          dense: true,
          title: Text(t.tag),
          subtitle: Text('${t.anzahl}× verwendet'),
          trailing: Text(nutzeEr ? _p(t.avgEr) : t.avgInter.toStringAsFixed(0)),
        ),
      const SizedBox(height: 40),
    ]);
  }

  // ---------- Publikum ----------
  Widget _publikumTab() {
    final pub = _publikum
        .where((x) => _plattform == 'alle' || x.plattform == _plattform)
        .toList();
    if (pub.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Keine Publikumsdaten. Instagram liefert sie erst ab 100 Followern über die Verbindung; '
            'für TikTok gibt es keinen Abruf.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    const arten = {
      'land': 'Länder',
      'stadt': 'Städte',
      'alter': 'Altersgruppen',
      'geschlecht': 'Geschlecht'
    };
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final a in arten.entries)
        ...() {
          final l = pub.where((x) => x.art == a.key).toList()
            ..sort((x, y) => y.wert.compareTo(x.wert));
          if (l.isEmpty) return <Widget>[];
          final summe = l.fold<double>(0, (s, x) => s + x.wert);
          return <Widget>[
            _titel(a.value),
            for (final x in l.take(10))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${x.schluessel} · ${_p(summe == 0 ? null : x.wert / summe * 100)}'),
                      LinearProgressIndicator(
                          value: summe == 0 ? 0 : x.wert / summe, minHeight: 6),
                    ]),
              ),
          ];
        }(),
    ]);
  }

  // ---------- Daten ----------
  Widget _daten() {
    final anz = {
      for (final k in SocialPost.plattformLabels.keys)
        k: _alle.where((x) => x.plattform == k).length,
    };
    return ListView(padding: const EdgeInsets.all(12), children: [
      _titel('Instagram'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                  'Ruft Ihre Beiträge, Kennzahlen, den 30-Tage-Verlauf und die Zielgruppe ab. '
                  'Voraussetzung: Instagram ist verbunden (Business- oder Creator-Konto). In der lokalen App tragen Sie dafür unter Einstellungen, „Zugänge“ Ihr Token ein.'),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _busy ? null : _sync,
                icon: const Icon(Icons.sync),
                label: Text(_busy ? 'Bitte warten …' : 'Jetzt synchronisieren'),
              ),
              const SizedBox(height: 4),
              Text('${anz['instagram']} Instagram-Beiträge gespeichert'),
            ]),
          ),
        ),
            _titel('TikTok und weitere: Datei importieren'),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
                'TikTok bietet keine freie Schnittstelle. Laden Sie in TikTok Studio unter '
                '„Analysen“ den Export als CSV herunter und wählen Sie ihn hier aus. '
                'Erkannt werden deutsche und englische Spaltennamen (Datum, Titel, Aufrufe, Likes, Kommentare, Shares, Speicherungen). '
                'Auch CSV-Exporte anderer Plattformen sowie JSON-Dateien funktionieren.'),
            const SizedBox(height: 8),
            Row(children: [
              DropdownButton<String>(
                value: _importPlattform,
                items: [
                  for (final e in SocialPost.plattformLabels.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) =>
                    setState(() => _importPlattform = v ?? 'tiktok'),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _import,
                icon: const Icon(Icons.upload_file),
                label: const Text('Datei wählen'),
              ),
            ]),
            const SizedBox(height: 4),
            Text('${anz['tiktok']} TikTok-Beiträge gespeichert'),
          ]),
        ),
      ),
      _titel('Daten verwalten'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton(
            onPressed: () =>
                _loeschen(quelle: 'import', was: 'Importierte Beiträge'),
            child: const Text('Importierte Beiträge löschen')),
        OutlinedButton(
            onPressed: () =>
                _loeschen(plattform: 'instagram', was: 'Instagram-Beiträge'),
            child: const Text('Instagram-Beiträge löschen')),
        OutlinedButton(
            onPressed: () =>
                _loeschen(plattform: 'tiktok', was: 'TikTok-Beiträge'),
            child: const Text('TikTok-Beiträge löschen')),
      ]),
    ]);
  }
}

/// Anlegen und Bearbeiten eines Beitrags von Hand.
class _ManuellView extends StatefulWidget {
  final SocialPost? vorlage;
  const _ManuellView({this.vorlage});

  @override
  State<_ManuellView> createState() => _ManuellViewState();
}

class _ManuellViewState extends State<_ManuellView> {
  late String _plattform = widget.vorlage?.plattform ?? 'instagram';
  late String _typ = widget.vorlage?.typ ?? 'reel';
  late DateTime _datum = widget.vorlage?.veroeffentlichtAm ?? DateTime.now();
  late final _caption =
      TextEditingController(text: widget.vorlage?.caption ?? '');
  late final _url = TextEditingController(text: widget.vorlage?.url ?? '');
  final Map<String, TextEditingController> _z = {};

  @override
  void initState() {
    super.initState();
    final v = widget.vorlage;
    final init = {
      'views': v?.views,
      'reach': v?.reach,
      'likes': v?.likes,
      'kommentare': v?.kommentare,
      'shares': v?.shares,
      'saves': v?.saves,
    };
    init.forEach(
        (k, val) => _z[k] = TextEditingController(text: val?.toString() ?? ''));
  }

  @override
  void dispose() {
    _caption.dispose();
    _url.dispose();
    for (final c in _z.values) {
      c.dispose();
    }
    super.dispose();
  }

  int? _i(String k) => int.tryParse(_z[k]!.text.trim());

  Future<void> _datumWaehlen() async {
    final d = await showDatePicker(
        context: context,
        initialDate: _datum,
        firstDate: DateTime(2015),
        lastDate: DateTime.now().add(const Duration(days: 1)));
    if (d == null || !mounted) return;
    final t = await showTimePicker(
        context: context, initialTime: TimeOfDay.fromDateTime(_datum));
    setState(() => _datum = DateTime(d.year, d.month, d.day,
        t?.hour ?? _datum.hour, t?.minute ?? _datum.minute));
  }

  void _speichern() {
    final caption = _caption.text.trim();
    final v = widget.vorlage;
    Navigator.pop(
      context,
      SocialPost(
        id: v?.id ?? '',
        plattform: _plattform,
        externeId: v?.externeId ?? '',
        url: _url.text.trim().isEmpty ? null : _url.text.trim(),
        typ: _typ,
        caption: caption.isEmpty ? null : caption,
        hashtags: SocialImport.hashtags(caption),
        veroeffentlichtAm: _datum,
        views: _i('views'),
        reach: _i('reach'),
        likes: _i('likes'),
        kommentare: _i('kommentare'),
        shares: _i('shares'),
        saves: _i('saves'),
        interaktionen: v?.interaktionen,
        dauerSekunden: v?.dauerSekunden,
        wiedergabeSekunden: v?.wiedergabeSekunden,
        vorschauUrl: v?.vorschauUrl,
        quelle: v?.quelle ?? 'manuell',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const labels = {
      'views': 'Aufrufe',
      'reach': 'Reichweite',
      'likes': 'Likes',
      'kommentare': 'Kommentare',
      'shares': 'Shares',
      'saves': 'Speicherungen',
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
            widget.vorlage == null ? 'Beitrag anlegen' : 'Beitrag bearbeiten'),
        actions: [
          TextButton(onPressed: _speichern, child: const Text('Speichern'))
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String>(
          initialValue: _plattform,
          decoration: const InputDecoration(
              labelText: 'Plattform', border: OutlineInputBorder()),
          items: [
            for (final e in SocialPost.plattformLabels.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value))
          ],
          onChanged: (v) => setState(() => _plattform = v ?? _plattform),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _typ,
          decoration: const InputDecoration(
              labelText: 'Format', border: OutlineInputBorder()),
          items: [
            for (final e in SocialPost.typLabels.entries)
              DropdownMenuItem(value: e.key, child: Text(e.value))
          ],
          onChanged: (v) => setState(() => _typ = v ?? _typ),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Veröffentlicht'),
          subtitle: Text(DateFormat('d.M.yyyy HH:mm').format(_datum)),
          trailing: const Icon(Icons.edit_calendar_outlined),
          onTap: _datumWaehlen,
        ),
        TextField(
          controller: _caption,
          minLines: 2,
          maxLines: 6,
          decoration: const InputDecoration(
              labelText: 'Text / Titel (Hashtags werden erkannt)',
              border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: _url,
            decoration: const InputDecoration(
                labelText: 'Link', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        for (final e in labels.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: _z[e.key],
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                  labelText: e.value, border: const OutlineInputBorder()),
            ),
          ),
      ]),
    );
  }
}
