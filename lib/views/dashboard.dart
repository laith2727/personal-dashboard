import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/betrieb.dart';
import '../models/calendar.dart';
import '../models/dokument.dart';
import '../models/finanz.dart';
import '../models/project.dart';
import '../services/supabase_service.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _Tile {
  final String route;
  final String label;
  final IconData icon;
  final String group;
  const _Tile(this.route, this.label, this.icon, this.group);
}

/// Brauchen einen Server (Instagram-Anmeldung, KI-Dienst) und gibt es in der lokalen Version nicht.
const _nurOnline = {'/instagram', '/ki'};

const _tiles = [
  _Tile('/pipeline', 'Pipeline', Icons.view_kanban_outlined, 'Projekte'),
  _Tile('/customers', 'Kunden', Icons.people_outline, 'Projekte'),
  _Tile('/calendar', 'Kalender', Icons.calendar_month_outlined, 'Projekte'),
  _Tile('/zeiten', 'Zeiterfassung', Icons.timer_outlined, 'Projekte'),
  _Tile('/locations', 'Locations', Icons.place_outlined, 'Projekte'),
  _Tile('/equipment', 'Equipment', Icons.photo_camera_outlined, 'Projekte'),
  _Tile('/dokumente', 'Angebote & Rechnungen', Icons.receipt_long_outlined, 'Business'),
  _Tile('/finanzen', 'Finanzen', Icons.account_balance_wallet_outlined, 'Business'),
  _Tile('/vertraege', 'Verträge & Releases', Icons.draw_outlined, 'Business'),
  _Tile('/mail', 'E-Mail-Vorlagen', Icons.mail_outline, 'Business'),
  _Tile('/instagram', 'Instagram', Icons.insights_outlined, 'Marketing'),
  _Tile('/social', 'Social-Analyse', Icons.query_stats_outlined, 'Marketing'),
  _Tile('/content', 'Content-Planer', Icons.event_note_outlined, 'Marketing'),
  _Tile('/ki', 'KI-Assistent', Icons.auto_awesome_outlined, 'Marketing'),
  _Tile('/links', 'Links', Icons.link, 'Marketing'),
  _Tile('/profil', 'Einstellungen', Icons.settings_outlined, 'Konto'),
];

class _DashboardViewState extends State<DashboardView> {
  final _money = NumberFormat.currency(locale: 'de_DE', symbol: '€');
  final _day = DateFormat('dd.MM.');
  bool _loading = true;

  double _einnahmen = 0, _ausgaben = 0, _offen = 0;
  int _aktiv = 0;
  List<CalendarItem> _heute = [];
  List<Project> _deadlines = [];
  List<Dokument> _ueberfaellig = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getCalendarItems(),
        SupabaseService.getProjects(),
        SupabaseService.getFinanzen(),
        SupabaseService.getDokumente(),
      ]);
      final kal = r[0] as List<CalendarItem>;
      final proj = r[1] as List<Project>;
      final fin = r[2] as List<FinanzEintrag>;
      final dok = r[3] as List<Dokument>;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final monat = fin.where(
          (f) => f.datum.year == now.year && f.datum.month == now.month);
      final offen = dok.where((d) =>
          d.typ == 'rechnung' && (d.status == 'gesendet' || d.status == 'entwurf'));

      if (!mounted) return;
      setState(() {
        _heute = kal
            .where((k) =>
                !k.erledigt &&
                DateTime(k.datumZeit.year, k.datumZeit.month, k.datumZeit.day) ==
                    today)
            .toList()
          ..sort((a, b) => a.datumZeit.compareTo(b.datumZeit));
        _aktiv = proj.where((p) => p.status != ProjektStatus.erledigt).length;
        _deadlines = proj
            .where((p) =>
                p.status != ProjektStatus.erledigt &&
                p.deadline != null &&
                p.deadline!.isBefore(today.add(const Duration(days: 15))))
            .toList()
          ..sort((a, b) => a.deadline!.compareTo(b.deadline!));
        _einnahmen =
            monat.where((f) => f.istEinnahme).fold(0.0, (s, f) => s + f.betrag);
        _ausgaben =
            monat.where((f) => !f.istEinnahme).fold(0.0, (s, f) => s + f.betrag);
        _offen = offen.fold(0.0, (s, d) => s + d.brutto);
        _ueberfaellig = offen
            .where((d) => d.faelligAm != null && d.faelligAm!.isBefore(today))
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  Future<void> _logout() async {
    await SupabaseService.signOut();
    if (mounted) Navigator.pushReplacementNamed(context, '/');
  }

  static const _positiv = Color(0xFF4CC38A);
  static const _negativ = Color(0xFFE5484D);

  Widget _kpi(String label, String value, {Color? color}) {
    final t = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(value,
                style: t.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: color,
                    fontFeatures: const [FontFeature.tabularFigures()])),
          ],
        ),
      ),
    );
  }

  Widget _card(String title, List<Widget> children, {String? empty}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            if (children.isEmpty)
              Text(empty ?? 'Nichts offen', style: Theme.of(context).textTheme.bodySmall)
            else
              ...children,
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final groups = <String, List<_Tile>>{};
    for (final tile in _tiles) {
      if (Betrieb.lokal && _nurOnline.contains(tile.route)) continue;
      groups.putIfAbsent(tile.group, () => []).add(tile);
    }
    final gewinn = _einnahmen - _ausgaben;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personal Dashboard'),
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          if (!Betrieb.lokal)
            IconButton(
                tooltip: 'Abmelden', onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(DateFormat('MMMM yyyy', 'de_DE').format(DateTime.now()),
                    style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w500)),
                const SizedBox(height: 16),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else ...[
                  GridView(
                    // feste Höhe: das Seitenverhältnis ließ die Karten auf schmalen Fenstern überlaufen
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisExtent: 88,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _kpi('Einnahmen (Monat)', _money.format(_einnahmen)),
                      _kpi('Ausgaben (Monat)', _money.format(_ausgaben)),
                      _kpi('Gewinn (Monat)', _money.format(gewinn),
                          color: gewinn < 0 ? _negativ : _positiv),
                      _kpi('Offene Rechnungen', _money.format(_offen)),
                      _kpi('Aktive Projekte', '$_aktiv'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(builder: (ctx, c) {
                    final wide = c.maxWidth > 700;
                    final heute = _card(
                      'Heute',
                      _heute
                          .map((k) => ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(k.typ == 'event'
                                    ? Icons.event
                                    : Icons.check_circle_outline),
                                title: Text(k.titel),
                                trailing: Text(DateFormat('HH:mm').format(k.datumZeit)),
                              ))
                          .toList(),
                      empty: 'Keine Termine oder Aufgaben heute',
                    );
                    final warn = _card(
                      'Deadlines & Zahlungen',
                      [
                        for (final p in _deadlines)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.flag_outlined),
                            title: Text(p.titel),
                            trailing: Text(_day.format(p.deadline!)),
                          ),
                        for (final d in _ueberfaellig)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.warning_amber, color: t.colorScheme.error),
                            title: Text('Überfällig: ${d.nummer}'),
                            trailing: Text(_money.format(d.brutto)),
                          ),
                      ],
                      empty: 'Keine Deadlines in den nächsten 14 Tagen',
                    );
                    return wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: heute),
                              Expanded(child: warn),
                            ],
                          )
                        : Column(children: [heute, warn]);
                  }),
                ],
                for (final e in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
                    child: Text(e.key,
                        style: t.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w500, color: t.colorScheme.onSurfaceVariant)),
                  ),
                  GridView.extent(
                    maxCrossAxisExtent: 180,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.25,
                    children: [
                      for (final tile in e.value)
                        Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () async {
                              await Navigator.pushNamed(context, tile.route);
                              _load();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(tile.icon, size: 24, color: t.colorScheme.onSurfaceVariant),
                                  const SizedBox(height: 8),
                                  Text(tile.label,
                                      textAlign: TextAlign.center,
                                      style: t.textTheme.bodyMedium),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
