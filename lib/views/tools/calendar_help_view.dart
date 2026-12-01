import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CalendarHelpView extends StatelessWidget {
  const CalendarHelpView({super.key});

  static const _google = [
    'Öffnen Sie Google Kalender im Browser und klicken Sie auf das Zahnrad, dann auf „Einstellungen“.',
    'Wählen Sie „Importieren & Exportieren“ und klicken Sie auf „Exportieren“. Sie erhalten eine ZIP-Datei mit ICS-Dateien.',
    'Alternativ über Google Takeout (takeout.google.com): nur „Kalender“ auswählen und exportieren. Auch dort kommt ICS heraus.',
    'Google liefert ICS, nicht CSV. Wandeln Sie die Datei in einer Tabellenkalkulation oder mit einem Konverter in CSV um.',
  ];

  static const _outlook = [
    'Öffnen Sie Outlook und klicken Sie auf „Datei“, dann „Öffnen & Exportieren“ und „Importieren/Exportieren“.',
    'Wählen Sie „In Datei exportieren“ und anschließend „Durch Trennzeichen getrennte Werte“ (CSV).',
    'Wählen Sie den Kalender als Quelle aus und speichern Sie die Datei.',
  ];

  static const _spalten = [
    ('id', 'Eindeutige Kennung des Eintrags'),
    ('typ', '„task“ oder „event“'),
    ('titel', 'Bezeichnung des Eintrags'),
    ('datum_zeit', 'ISO 8601, z.B. 2026-12-24T18:00:00'),
    ('erledigt', '„true“ oder „false“'),
  ];

  static const _beispiel = '''id,typ,titel,datum_zeit,erledigt
1,event,Weihnachtsessen,2026-12-24T18:00:00,false
2,task,Angebot an Kunde senden,2026-12-28T09:00:00,true''';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kalender importieren – Hilfe')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _header(context, Icons.g_mobiledata, 'Google Kalender'),
              for (var i = 0; i < _google.length; i++) _step(context, i + 1, _google[i]),
              _header(context, Icons.table_chart_outlined, 'Outlook (Desktop)'),
              for (var i = 0; i < _outlook.length; i++) _step(context, i + 1, _outlook[i]),
              _header(context, Icons.fact_check_outlined, 'Erwartete Spalten'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      for (final (name, beschreibung) in _spalten)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 110,
                                child: Text(
                                  name,
                                  style: GoogleFonts.robotoMono(
                                    fontWeight: FontWeight.bold,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                              Expanded(child: Text(beschreibung)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              _header(context, Icons.code, 'Beispiel'),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SelectableText(
                    _beispiel,
                    style: GoogleFonts.robotoMono(
                      fontSize: 13,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, IconData icon, String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Text(title, style: theme.textTheme.titleLarge),
        ],
      ),
    );
  }

  Widget _step(BuildContext context, int nr, String text) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                '$nr',
                style: TextStyle(
                  color: scheme.onPrimaryContainer,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
