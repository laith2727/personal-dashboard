import 'package:flutter/material.dart';

import '../../config/betrieb.dart';
import '../../services/supabase_service.dart';
import '../einrichtung/einrichtung_view.dart';
import '../widgets/version_zeile.dart';

class Ziel {
  const Ziel(this.route, this.name, this.icon);
  final String route;
  final String name;
  final IconData icon;
}

/// Diese Gruppe ist im Menü zugeklappt.
const weitere = 'Weitere Werkzeuge';

const navigation = <String, List<Ziel>>{
  '': [Ziel('/dashboard', 'Start', Icons.home_outlined), Ziel('/suche', 'Suche', Icons.search)],
  'Arbeit': [
    Ziel('/pipeline', 'Projekte', Icons.view_kanban_outlined),
    Ziel('/calendar', 'Kalender', Icons.calendar_month_outlined),
    Ziel('/customers', 'Kunden', Icons.people_outline),
    Ziel('/shotlists', 'Shotlists', Icons.list_alt_outlined),
    Ziel('/equipment', 'Equipment', Icons.photo_camera_outlined),
    Ziel('/zeiten', 'Zeiterfassung', Icons.timer_outlined),
  ],
  'Geschäft': [
    Ziel('/dokumente', 'Angebote und Rechnungen', Icons.receipt_long_outlined),
    Ziel('/rechner', 'Rechner', Icons.calculate_outlined),
    Ziel('/social', 'Instagram', Icons.query_stats_outlined),
  ],
  weitere: [
    Ziel('/finanzen', 'Finanzen', Icons.account_balance_wallet_outlined),
    Ziel('/posten', 'Auf Instagram posten', Icons.send_outlined),
    Ziel('/content', 'Content-Planer', Icons.event_note_outlined),
    Ziel('/galerien', 'Galerien', Icons.photo_library_outlined),
    Ziel('/planer', 'Ausrüstungsplaner', Icons.backpack_outlined),
    Ziel('/locations', 'Locations', Icons.place_outlined),
    Ziel('/vertraege', 'Verträge und Releases', Icons.draw_outlined),
    Ziel('/mail', 'E-Mail-Vorlagen', Icons.mail_outline),
    Ziel('/links', 'Verknüpfungen', Icons.link),
    Ziel('/ki', 'KI-Assistent', Icons.forum_outlined),
  ],
  'Konto': [Ziel('/hilfe', 'Hilfe und Anleitung', Icons.help_outline), Ziel('/profil', 'Einstellungen', Icons.settings_outlined)],
};

/// Ohne eigene Auswahl ist nur das Wesentliche sichtbar.
final standardAus = {for (final z in navigation[weitere]!) z.route};

/// Vom Nutzer ausgeblendete Menüpunkte; die Seiten bleiben erreichbar.
final ausgeblendet = ValueNotifier<Set<String>>({...standardAus});

/// Diese Punkte bleiben immer sichtbar.
const festeZiele = {'/dashboard', '/hilfe', '/profil'};

Future<void> ladeNavigation() async {
  try {
    final e = (await SupabaseService.getExtras('navigation')).firstOrNull;
    ausgeblendet.value =
        e == null ? standardAus : {for (final r in e.daten['ausgeblendet'] as List? ?? const []) '$r'};
  } catch (_) {} // beim Ladefehler bleibt die bisherige Auswahl
}

Future<void> speichereNavigation(Set<String> weg) async {
  ausgeblendet.value = weg;
  final e = (await SupabaseService.getExtras('navigation')).firstOrNull;
  await SupabaseService.saveExtra('navigation', {'ausgeblendet': weg.toList()}, id: e?.id ?? '');
}

/// Dialog zum Ausblenden von Menüpunkten (Einstellungen und Einrichtung).
Future<void> menueAnpassen(BuildContext context) async {
  final bote = ScaffoldMessenger.of(context);
  final weg = {...ausgeblendet.value};
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Menü anpassen'),
        content: SizedBox(
          width: 360,
          child: ListView(shrinkWrap: true, children: [
            for (final z in navigation.values.expand((l) => l).where((z) => !festeZiele.contains(z.route)))
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(z.name),
                value: !weg.contains(z.route),
                onChanged: (v) => setD(() => v == true ? weg.remove(z.route) : weg.add(z.route)),
              ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Speichern')),
        ],
      ),
    ),
  );
  if (ok != true) return;
  try {
    await speichereNavigation(weg);
  } catch (e) {
    bote.showSnackBar(SnackBar(content: Text('Speichern fehlgeschlagen: $e')));
  }
}

/// Seiten, die im Gerüst mit Navigation erscheinen.
bool imGeruest(String pfad) =>
    pfad == '/mehr' || navigation.values.any((l) => l.any((z) => z.route == pfad));

Future<void> abmelden(BuildContext context) async {
  await SupabaseService.signOut();
  EinrichtungsGate.fertigFuer = null;
  if (context.mounted) Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
}

/// Seitenleiste auf breiten Fenstern, untere Leiste auf dem Handy.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.route, required this.child});

  final String route;
  final Widget child;

  static const _unten = [
    Ziel('/dashboard', 'Start', Icons.home_outlined),
    Ziel('/pipeline', 'Projekte', Icons.view_kanban_outlined),
    Ziel('/calendar', 'Kalender', Icons.calendar_month_outlined),
    Ziel('/customers', 'Kunden', Icons.people_outline),
    Ziel('/mehr', 'Mehr', Icons.menu),
  ];

  void _gehe(BuildContext context, String ziel) {
    if (ziel != route) Navigator.pushNamedAndRemoveUntil(context, ziel, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (MediaQuery.sizeOf(context).width < 1000) {
      final i = _unten.indexWhere((z) => z.route == route);
      return Scaffold(
        body: child,
        bottomNavigationBar: NavigationBar(
          height: 64,
          backgroundColor: scheme.surfaceContainerLowest,
          selectedIndex: i < 0 ? _unten.length - 1 : i,
          onDestinationSelected: (n) => _gehe(context, _unten[n].route),
          destinations: [for (final z in _unten) NavigationDestination(icon: Icon(z.icon), label: z.name)],
        ),
      );
    }
    return Scaffold(
      body: Row(children: [
        Material(
          color: scheme.surfaceContainerLowest,
          child: SizedBox(width: 264, child: SafeArea(child: Menue(aktiv: route, onWahl: (z) => _gehe(context, z)))),
        ),
        VerticalDivider(width: 1, thickness: 1, color: scheme.outlineVariant),
        Expanded(child: child),
      ]),
    );
  }
}

class Menue extends StatefulWidget {
  const Menue({super.key, required this.aktiv, required this.onWahl});

  final String aktiv;
  final ValueChanged<String> onWahl;

  @override
  State<Menue> createState() => _MenueState();
}

class _MenueState extends State<Menue> {
  /// Bleibt beim Seitenwechsel erhalten.
  static bool _offen = false;

  @override
  void initState() {
    super.initState();
    ladeNavigation();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget zeile(String name, IconData icon, bool an, VoidCallback tap) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Material(
            color: an ? scheme.surfaceContainerHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: tap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(children: [
                  Icon(icon, size: 18, color: an ? scheme.primary : scheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: an ? scheme.onSurface : scheme.onSurfaceVariant)),
                  ),
                ]),
              ),
            ),
          ),
        );

    return ValueListenableBuilder<Set<String>>(
        valueListenable: ausgeblendet,
        builder: (context, weg, _) => ListView(padding: const EdgeInsets.symmetric(vertical: 16), children: [
      for (final gruppe in navigation.entries) ...[
        if (gruppe.key == weitere) ...[
          if (gruppe.value.any((z) => !weg.contains(z.route))) ...[
            const SizedBox(height: 16),
            zeile(weitere, _offen ? Icons.expand_less : Icons.expand_more, false, () => setState(() => _offen = !_offen)),
          ],
        ] else if (gruppe.key.isNotEmpty && gruppe.value.any((z) => !weg.contains(z.route)))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
            child: Text(gruppe.key, style: theme.textTheme.labelMedium?.copyWith(color: scheme.outline)),
          ),
        for (final z in gruppe.value)
          if (!weg.contains(z.route) && (gruppe.key != weitere || _offen || z.route == widget.aktiv))
            zeile(z.name, z.icon, z.route == widget.aktiv, () => widget.onWahl(z.route)),
      ],
      if (!Betrieb.lokal || Betrieb.konto) zeile('Abmelden', Icons.logout, false, () => abmelden(context)),
      const VersionsZeile(),
    ]));
  }
}

/// Auf dem Handy: alle Bereiche als Liste.
class MehrView extends StatelessWidget {
  const MehrView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Alle Bereiche')),
        body: Menue(aktiv: '/mehr', onWahl: (z) => Navigator.pushNamed(context, z)),
      );
}
