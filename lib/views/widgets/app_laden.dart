import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/betrieb.dart';
import 'version_zeile.dart';
import '../../services/standalone_stub.dart' if (dart.library.js_interop) '../../services/standalone_web.dart';

const _basis = 'https://github.com/laith2727/personal-dashboard/releases/latest/download';

/// Je System: Name, Datei im neuesten Release und was beim ersten Start zu tun ist.
const appDateien = <TargetPlatform, (String, String, String)>{
  TargetPlatform.macOS: (
    'macOS',
    'Personal-Dashboard-macOS.zip',
    'ZIP-Datei öffnen und „Personal Dashboard“ in „Programme“ ziehen. Blockiert macOS den ersten Start, öffnen Sie die Systemeinstellungen, „Datenschutz & Sicherheit“, und wählen „Dennoch öffnen“.'
  ),
  TargetPlatform.windows: (
    'Windows',
    'Personal-Dashboard-Windows.zip',
    'ZIP-Datei mit „Alle extrahieren“ entpacken und die EXE-Datei starten. Bei der Warnung „Weitere Informationen“, dann „Trotzdem ausführen“.'
  ),
  TargetPlatform.android: (
    'Android',
    'Personal-Dashboard-Android.apk',
    'Die geladene Datei antippen und die Installation aus dieser Quelle erlauben.'
  ),
};

/// Für Nutzer mit Konto: wie die Web-App selbst zur App wird.
const _alsWebApp = <TargetPlatform, String>{
  TargetPlatform.macOS: 'in Safari „Ablage“, dann „Zum Dock hinzufügen“',
  TargetPlatform.windows: 'in Edge oder Chrome im Menü „App installieren“',
  TargetPlatform.android: 'in Chrome im Menü „App installieren“ oder „Zum Startbildschirm hinzufügen“',
};

String appAdresse(TargetPlatform p) => '$_basis/${appDateien[p]!.$2}';

/// Der Server liefert die Datei als Anhang: der Download startet, die Seite bleibt stehen.
Future<void> _laden(TargetPlatform p) => launchUrl(Uri.parse(appAdresse(p)), webOnlyWindowName: '_self');

/// Auf der Anmeldeseite im Browser: die passende App für das erkannte System.
class LadenHinweis extends StatelessWidget {
  const LadenHinweis({super.key});

  @override
  Widget build(BuildContext context) {
    if (alsAppGestartet) return const SizedBox.shrink();
    final p = defaultTargetPlatform;
    final datei = appDateien[p];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (datei != null)
        FilledButton.icon(
          icon: const Icon(Icons.download),
          label: Text('App für ${datei.$1} laden'),
          onPressed: () {
            _laden(p);
            // dort steht, was beim ersten Start zu tun ist
            Navigator.pushNamed(context, '/laden');
          },
        )
      else if (p == TargetPlatform.iOS)
        FilledButton.icon(
          icon: const Icon(Icons.add_box_outlined),
          label: const Text('Als App auf iPhone oder iPad'),
          onPressed: () => Navigator.pushNamed(context, '/laden'),
        ),
      TextButton(onPressed: () => Navigator.pushNamed(context, '/laden'), child: const Text('Apps für alle Systeme')),
    ]);
  }
}

/// Beim ersten Öffnen im Browser kommt zuerst die passende App, auch wenn man schon angemeldet ist.
class LadenEinstieg extends StatefulWidget {
  const LadenEinstieg({super.key, required this.child, this.imWeb = kIsWeb});

  final Widget child;
  final bool imWeb;

  @override
  State<LadenEinstieg> createState() => _LadenEinstiegState();
}

class _LadenEinstiegState extends State<LadenEinstieg> {
  late bool _zeigen = widget.imWeb &&
      !alsAppGestartet &&
      !ladenGesehen &&
      (appDateien.containsKey(defaultTargetPlatform) || defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Widget build(BuildContext context) => _zeigen
      ? LadenView(onWeiter: () {
          merkeLadenGesehen();
          setState(() => _zeigen = false);
        })
      : widget.child;
}

class LadenView extends StatelessWidget {
  const LadenView({super.key, this.onWeiter, this.mitKonto = false});

  /// Gesetzt beim Einstieg: dann führt ein Knopf weiter zur Web-App.
  final VoidCallback? onWeiter;

  /// Web-Version mit Konto: die heruntergeladene App kennt dieses Konto nicht.
  final bool mitKonto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leise = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    final p = defaultTargetPlatform;
    final datei = appDateien[p];
    Widget titel(String t) => Padding(
        padding: const EdgeInsets.only(top: 32, bottom: 12), child: Text(t, style: theme.textTheme.titleMedium));
    final weiter = onWeiter == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: OutlinedButton(onPressed: onWeiter, child: const Text('Im Browser weitermachen')),
          );
    return Scaffold(
      appBar: AppBar(title: Text(onWeiter == null ? 'App installieren' : 'Personal Dashboard')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (p == TargetPlatform.iOS) ...[if (weiter != null) weiter, const _IphoneAnleitung()],
              if (datei != null) ...[
                Text('Für ${datei.$1}', style: theme.textTheme.headlineSmall),
                const SizedBox(height: 12),
                if (mitKonto) ...[
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('Sie nutzen ein Konto mit E-Mail und Passwort? Dann brauchen Sie keinen Download: '
                          'Wählen Sie ${_alsWebApp[p]} und melden Sie sich an. So haben alle Geräte dieselben Daten. '
                          'Die App zum Herunterladen speichert nur auf diesem Gerät und gleicht nicht mit dem Konto ab.'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton.icon(
                    icon: const Icon(Icons.download),
                    label: Text('App für ${datei.$1} laden'),
                    onPressed: () => _laden(p)),
                const SizedBox(height: 12),
                Text(datei.$3, style: leise),
                if (weiter != null) weiter,
              ],
              titel(datei == null && p != TargetPlatform.iOS ? 'Wählen Sie Ihr System' : 'Andere Systeme'),
              for (final e in appDateien.entries.where((e) => e.key != p))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(e.value.$1),
                  trailing: const Icon(Icons.download),
                  onTap: () => _laden(e.key),
                ),
              if (p != TargetPlatform.iOS) ...[
                titel('iPhone und iPad'),
                const _IphoneAnleitung(),
              ],
              const VersionsZeile(),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Drei Schritte mit gezeichneten Skizzen von Safari.
class _IphoneAnleitung extends StatelessWidget {
  const _IphoneAnleitung();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = theme.colorScheme;
    Widget bild(Widget inhalt) => ExcludeSemantics(
          child: Container(
            height: 128,
            margin: const EdgeInsets.only(top: 8, bottom: 24),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: f.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: f.outlineVariant)),
            child: Center(child: inhalt),
          ),
        );
    Widget markiert(Widget w) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration:
            BoxDecoration(border: Border.all(color: f.primary, width: 2), borderRadius: BorderRadius.circular(8)),
        child: w);
    Widget symbol(IconData i) => Icon(i, color: f.onSurfaceVariant);
    Widget kachel({bool neu = false}) => Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 48,
            height: 48,
            decoration:
                BoxDecoration(color: neu ? f.primary : f.outlineVariant, borderRadius: BorderRadius.circular(12)),
            child: neu ? Icon(Icons.center_focus_strong, color: f.onPrimary) : null,
          ),
          const SizedBox(height: 4),
          Text(neu ? 'Dashboard' : ' ', style: theme.textTheme.labelSmall),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('1. Öffnen Sie diese Seite in Safari. Tippen Sie auf „Teilen“; sehen Sie das Symbol nicht, '
          'öffnen Sie zuerst das Menü neben der Adresse.'),
      bild(Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        markiert(Icon(Icons.menu, color: f.primary)),
        const SizedBox(width: 16),
        symbol(Icons.arrow_forward),
        const SizedBox(width: 16),
        markiert(Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.ios_share, color: f.primary),
          const SizedBox(width: 8),
          const Text('Teilen'),
        ])),
      ])),
      const Text('2. Wählen Sie „Zum Home-Bildschirm“. Fehlt der Eintrag, tippen Sie vorher auf „Mehr anzeigen“.'),
      bild(markiert(const Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.add_box_outlined),
        SizedBox(width: 16),
        Flexible(child: Text('Zum Home-Bildschirm')),
      ]))),
      const Text(
          '3. Tippen Sie oben auf „Hinzufügen“. Die App liegt jetzt mit eigenem Symbol auf dem Home-Bildschirm.'),
      bild(Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [kachel(), kachel(), markiert(kachel(neu: true)), kachel()])),
      if (!Betrieb.lokal)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => launchUrl(Uri.base.resolve('/lokal/'), webOnlyWindowName: '_self'),
            child: const Text('Lieber ohne Konto: Variante öffnen, die nur auf dem Gerät speichert'),
          ),
        ),
    ]);
  }
}
