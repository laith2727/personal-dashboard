import 'package:flutter/material.dart';

import '../../config/betreiber.dart';
import '../../config/betrieb.dart';
import '../../services/zugang.dart';

class _Abschnitt {
  final String titel;
  final String text;
  const _Abschnitt(this.titel, this.text);
}

class _LegalPage extends StatelessWidget {
  final String titel;
  final List<_Abschnitt> abschnitte;
  const _LegalPage({required this.titel, required this.abschnitte});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(titel)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (Betreiber.unvollstaendig)
                Card(
                  color: t.colorScheme.errorContainer,
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Achtung: Die Betreiberangaben in lib/config/betreiber.dart sind noch '
                      'nicht ausgefüllt. Diese Seite ist ein Muster und darf so nicht '
                      'veröffentlicht werden.',
                    ),
                  ),
                ),
              Text(titel, style: t.textTheme.headlineSmall),
              Text('Stand: ${Betreiber.stand}', style: t.textTheme.bodySmall),
              const SizedBox(height: 16),
              for (final a in abschnitte) ...[
                Text(a.titel, style: t.textTheme.titleMedium),
                const SizedBox(height: 6),
                SelectableText(a.text),
                const SizedBox(height: 18),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String get _kontakt => '${Betreiber.name}\n${Betreiber.anschrift}\n'
    'E-Mail: ${Betreiber.email}'
    '${Betreiber.telefon.isEmpty ? '' : '\nTelefon: ${Betreiber.telefon}'}';

class ImpressumView extends StatelessWidget {
  const ImpressumView({super.key});

  @override
  Widget build(BuildContext context) => _LegalPage(
        titel: 'Impressum',
        abschnitte: [
          _Abschnitt('Angaben gemäß § 5 DDG', _kontakt),
          if (Betreiber.ustId.isNotEmpty)
            _Abschnitt('Umsatzsteuer-ID', Betreiber.ustId),
          _Abschnitt('Verantwortlich für den Inhalt', '${Betreiber.name}\n${Betreiber.anschrift}'),
          const _Abschnitt(
            'Streitbeilegung',
            'Wir sind nicht bereit und nicht verpflichtet, an Streitbeilegungsverfahren '
                'vor einer Verbraucherschlichtungsstelle teilzunehmen.',
          ),
        ],
      );
}

/// Datenschutz der lokalen Version: es gibt keinen Server.
List<_Abschnitt> get _datenschutzLokal => [
      _Abschnitt('Verantwortlich für die Veröffentlichung der App', _kontakt),
      const _Abschnitt('Keine Datenübertragung an uns',
          'Die lokale Version hat kein Konto und keinen Server von uns. Ihre Eingaben werden ausschließlich auf Ihrem Gerät gespeichert. Wir erhalten sie nicht und können sie nicht einsehen.'),
      if (Zugang.betreiberGoogle.id.isNotEmpty)
        const _Abschnitt('Mit Google anmelden',
            'Wählen Sie diese Anmeldung, erhält der Anmeldedienst Supabase Ihre E-Mail-Adresse und Ihren Namen von Google. Die App bekommt Zugriff auf den eigenen App-Bereich und selbst angelegte Dateien in Ihrem Drive, auf Kalendertermine und das Senden über Gmail. Die Zugriffsschlüssel bleiben auf Ihrem Gerät; Ihre Daten liegen in Ihrem Drive, nicht beim Betreiber. Die Nutzung der Google-Daten folgt der Google API Services User Data Policy einschließlich der Limited-Use-Anforderungen.'),
      const _Abschnitt('Abgleich zwischen Geräten',
          'Nur wenn Sie ihn einrichten, legt die App eine Datei in dem Ordner oder auf dem WebDAV-Server ab, den Sie wählen. Es gelten die Bedingungen dieses Anbieters. Mit einer Passphrase ist die Datei verschlüsselt. Wählen Sie Google Drive, liegt die Datei im verborgenen App-Bereich Ihres Drive. Ihre eingetragenen Zugänge und Schlüssel sind dann enthalten, ebenso bei Ordner oder Server mit Passphrase; ohne Passphrase verlassen sie dort das Gerät nicht.'),
      const _Abschnitt('Scannen',
          'Die Android-App nutzt zum Scannen den Dokumentenscanner der Google Play-Dienste. Die Aufnahmen werden auf dem Gerät verarbeitet; die Scans speichert die App wie Ihre übrigen Daten.'),
      const _Abschnitt('Galerien',
          'Nur wenn Sie Ihre Nextcloud oder Google Drive verbinden und Dateien hochladen, gehen diese Dateien an diese Cloud. In Google Drive sieht die App nur selbst angelegte Dateien. Link, Passwort der Galerie und Zuordnung werden in Ihren Daten gespeichert. Mit eigenem API-Schlüssel führt der Link auf eine Galerieseite, die der Browser des Kunden zusammen mit den Dateien direkt von Google lädt; Titel, Ihr Name und der Schlüssel stehen im Link. Nur wenn Sie kurze Links einschalten, wird der Inhalt dieses Links auf dem Server dieser App (Supabase) gespeichert, bis Sie die Galerie löschen. Wer den Link kennt, kann die Galerie öffnen; ob Sie Aufnahmen von Personen weitergeben dürfen, verantworten Sie selbst.'),
      const _Abschnitt('KI-Assistent und Instagram',
          'Nur wenn Sie eigene Zugänge eintragen: Fragen an den Assistenten gehen an den von Ihnen gewählten Anbieter (Groq, Anthropic, OpenAI, Google oder Ihren eigenen Server), zusammen mit Ihren Instagram-Daten, Beitragstexten und dem Content-Plan. Termine, Projekttitel, Rechnungsbeträge und Finanzsummen gehen nur mit, wenn Sie das im Assistenten einschalten; Kundennamen werden nicht eigens mitgeschickt. Der Instagram-Abruf geht an Meta, Kalender-Abgleich und E-Mail-Versand an Google. Es gelten die Datenschutzbestimmungen dieser Anbieter, die meist außerhalb der EU verarbeiten.'),
      if (Betrieb.konto)
        const _Abschnitt('Fehler melden',
            'Nur wenn Sie unter „Fehler melden“ etwas senden: Ihr Text, Ihre E-Mail-Adresse, die Version und die Art des Geräts werden bei Supabase gespeichert und dem Betreiber über den E-Mail-Dienst Resend (USA) zugestellt. Beim Löschen des Kontos werden die gespeicherten Meldungen entfernt.'),
      if (Betrieb.konto)
        const _Abschnitt('Links für Kunden',
            'Nur wenn Sie einen Link für Kunden erstellen: Beim Kontaktformular werden der Name des Kunden und Ihr Name, beim Unterschreiben die Seiten des Dokuments samt Ihrer Unterschrift auf dem Server der App (Supabase) gespeichert und jedem angezeigt, der den Link kennt. Was der Kunde einträgt oder unterschreibt, holt die App ab und löscht es mit dem Link vom Server. Unbeantwortete Links gelten 30 Tage und lassen sich jederzeit zurückziehen. Für die Daten Ihrer Kunden sind Sie verantwortlich.'),
      const _Abschnitt('Daten über andere Personen',
          'Speichern Sie Angaben über Kunden, Modelle oder andere Personen, sind Sie dafür selbst verantwortlich.'),
      const _Abschnitt('Löschen und Mitnehmen',
          'Unter Einstellungen können Sie alle Daten exportieren oder vollständig löschen, auf Wunsch auch auf abgeglichenen Geräten.'),
    ];

class DatenschutzView extends StatelessWidget {
  const DatenschutzView({super.key});

  @override
  Widget build(BuildContext context) => Betrieb.lokal
      ? _LegalPage(titel: 'Datenschutzerklärung', abschnitte: _datenschutzLokal)
      : _LegalPage(
        titel: 'Datenschutzerklärung',
        abschnitte: [
          _Abschnitt('1. Verantwortlicher', _kontakt),
          const _Abschnitt(
            '2. Worum es geht',
            'Personal Dashboard ist eine Web- und Android-App für Foto- und Videografen. '
                'Sie verwaltet Kunden, Projekte, Termine, Rechnungen, Verträge und weitere '
                'Geschäftsdaten. Wir verarbeiten personenbezogene Daten nur, soweit das für den '
                'Betrieb der App erforderlich ist.',
          ),
          const _Abschnitt(
            '3. Welche Daten wir verarbeiten',
            '• Kontodaten: E-Mail-Adresse und Passwort (gespeichert als Hash).\n'
                '• Inhalte, die Sie in die App eingeben: Kunden, Projekte, Termine, Buchungen, '
                'Angebote, Rechnungen, Verträge samt Unterschriften, Equipment, Zeiten, Orte, '
                'Notizen und KI-Chats.\n'
                '• Technische Daten: IP-Adresse und Zeitpunkt der Zugriffe in Server-Logs, '
                'notwendig für Sicherheit und Betrieb.\n'
                '• Kommen Sie mit optionalen Diensten in Kontakt (Google, Instagram, KI), gelten '
                'zusätzlich die Angaben in den folgenden Abschnitten.',
          ),
          const _Abschnitt('Links für Kunden',
              'Nur wenn Sie einen Link für Kunden erstellen: Beim Kontaktformular werden der Name des Kunden und Ihr Name, beim Unterschreiben die Seiten des Dokuments samt Ihrer Unterschrift auf dem Server der App (Supabase) gespeichert und jedem angezeigt, der den Link kennt. Was der Kunde einträgt oder unterschreibt, holt die App ab und löscht es mit dem Link vom Server. Unbeantwortete Links gelten 30 Tage und lassen sich jederzeit zurückziehen. Für die Daten Ihrer Kunden sind Sie verantwortlich.'),
          const _Abschnitt(
            '4. Rechtsgrundlagen',
            'Vertragserfüllung (Art. 6 Abs. 1 lit. b DSGVO) für Registrierung und Nutzung der App; '
                'berechtigtes Interesse (Art. 6 Abs. 1 lit. f DSGVO) für Sicherheit, '
                'Missbrauchsschutz und Fehleranalyse; Einwilligung (Art. 6 Abs. 1 lit. a DSGVO) für '
                'optionale Verbindungen zu Google, Instagram oder KI-Funktionen. Eine Einwilligung '
                'können Sie jederzeit mit Wirkung für die Zukunft widerrufen, etwa durch Trennen der '
                'Verbindung in der App.',
          ),
          const _Abschnitt(
            '5. Empfänger und Auftragsverarbeiter',
            '• Supabase (Datenbank, Anmeldung, Serverfunktionen), Rechenzentrum in der EU '
                '(Irland).\n'
                '• Cloudflare (Auslieferung der Web-App).\n'
                '• Google (Kalender und Gmail), nur wenn Sie die Verbindung selbst herstellen.\n'
                '• Meta / Instagram (Kennzahlen Ihres Business-Kontos), nur wenn Sie die Verbindung '
                'selbst herstellen.\n'
                '• Eigene Zugänge: Tragen Sie unter „Zugänge“ einen eigenen KI-Schlüssel ein, '
                'sendet Ihr Browser die Anfragen direkt an den gewählten Anbieter (Groq, Anthropic, OpenAI, '
                'Google oder Ihren eigenen Server). Ein eigenes Instagram-Token wird in Ihrem Konto gespeichert.\n'
                '• Groq (KI-Antworten), nur wenn Sie den KI-Assistenten nutzen. Dabei werden Ihre '
                'Nachrichten, Ihre Instagram-Daten samt Beitragstexten, der Content-Plan und, wenn Sie es einschalten, '
                'Termine, Projekttitel und Finanzzahlen an Groq in den USA übermittelt. '
                'Die Übermittlung stützt sich auf Standardvertragsklauseln.\n'
                'Mit den Dienstleistern bestehen, soweit erforderlich, Verträge zur '
                'Auftragsverarbeitung.',
          ),
          const _Abschnitt(
            '6. Google- und Meta-Daten',
            'Die Nutzung und Weitergabe der von Google-APIs erhaltenen Informationen entspricht der '
                'Google API Services User Data Policy, einschließlich der Anforderungen zur '
                'eingeschränkten Nutzung (Limited Use). Wir nutzen Kalenderdaten ausschließlich, um '
                'Termine zwischen der App und Ihrem Google-Kalender abzugleichen, und Gmail '
                'ausschließlich, um E-Mails in Ihrem Auftrag zu senden. Wir verwenden diese Daten nicht für '
                'Werbung, verkaufen sie nicht und trainieren damit keine KI-Modelle. Instagram-Daten '
                'verwenden wir nur, um Ihnen Ihre eigenen Kennzahlen anzuzeigen.',
          ),
          const _Abschnitt(
            '7. Daten Ihrer Kunden',
            'Wenn Sie Daten Ihrer eigenen Kunden (zum Beispiel Name, E-Mail, Telefon) in der App '
                'speichern, sind Sie dafür selbst verantwortlich und wir verarbeiten sie in Ihrem '
                'Auftrag. Auf Wunsch schließen wir einen Vertrag zur Auftragsverarbeitung mit Ihnen ab.',
          ),
          const _Abschnitt(
            '8. Speicherdauer',
            'Wir speichern Ihre Daten, solange Ihr Konto besteht. Sie können Ihr Konto jederzeit '
                'in den Einstellungen löschen; dabei werden alle Ihre Daten unwiderruflich '
                'gelöscht und Verbindungen zu Google getrennt.',
          ),
          const _Abschnitt(
            '9. Cookies und lokale Speicherung',
            'Die App nutzt ausschließlich technisch notwendigen lokalen Speicher Ihres Browsers, '
                'um Sie angemeldet zu halten. Tracking- oder Werbe-Cookies setzen wir nicht ein.',
          ),
          const _Abschnitt(
            '10. Ihre Rechte',
            'Sie haben das Recht auf Auskunft, Berichtigung, Löschung, Einschränkung der Verarbeitung, '
                'Datenübertragbarkeit und Widerspruch. In den Einstellungen können Sie Ihre Daten als '
                'Datei exportieren und Ihr Konto löschen. Außerdem können Sie sich bei einer '
                'Datenschutz-Aufsichtsbehörde beschweren. Bei Fragen schreibe an ${Betreiber.email}.',
          ),
        ],
      );
}

class AgbView extends StatelessWidget {
  const AgbView({super.key});

  @override
  Widget build(BuildContext context) => _LegalPage(
        titel: 'Nutzungsbedingungen',
        abschnitte: [
          _Abschnitt('1. Anbieter', _kontakt),
          const _Abschnitt(
            '2. Leistung',
            'Personal Dashboard ist eine kostenlose Open-Source-Software zur Verwaltung von Kunden, '
                'Projekten, Terminen, Finanzen, Angeboten, Rechnungen und Verträgen für Foto- und '
                'Videografen. Der Quellcode ist öffentlich einsehbar und steht unter einer freien '
                'Lizenz. Die Nutzung dieser Instanz ist unentgeltlich.',
          ),
          const _Abschnitt(
            '3. Registrierung',
            'Für die Nutzung ist ein Konto erforderlich. Sie müssen wahrheitsgemäße Angaben machen und '
                'Ihre Zugangsdaten geheim halten. Pro Person ist ein Konto vorgesehen.',
          ),
          const _Abschnitt(
            '4. Kostenlos, ohne Gewähr',
            'Die Nutzung ist kostenlos. Es besteht kein Anspruch auf eine bestimmte Verfügbarkeit, '
                'auf Support oder auf den dauerhaften Fortbestand des Angebots. Zum Schutz vor '
                'Missbrauch gelten Obergrenzen, zum Beispiel für KI-Nachrichten pro Tag. Sie können '
                'Ihre Daten jederzeit exportieren und Ihr Konto in den Einstellungen löschen.',
          ),
          const _Abschnitt(
            '5. Ihre Pflichten',
            'Sie dürfen die App nur rechtmäßig nutzen. Sie sind selbst dafür verantwortlich, dass '
                'Inhalte (zum Beispiel Verträge, Rechnungen und Kundendaten) rechtlich zulässig und '
                'korrekt sind. Vertrags- und E-Mail-Vorlagen sind unverbindliche Muster und keine '
                'Rechtsberatung. Missbrauch, Angriffe auf die Systeme und übermäßige '
                'automatisierte Zugriffe sind untersagt.',
          ),
          const _Abschnitt(
            '6. Änderungen und Einstellung',
            'Wir dürfen Funktionen ändern oder das Angebot einstellen. Bei einer Einstellung '
                'informieren wir Sie nach Möglichkeit rechtzeitig, damit Sie Ihre Daten exportieren '
                'können.',
          ),
          const _Abschnitt(
            '7. Haftung',
            'Für unentgeltlich überlassene Leistungen haften wir nur bei Vorsatz und grober '
                'Fahrlässigkeit sowie bei der Verletzung von Leben, Körper oder Gesundheit. Die '
                'Haftung nach dem Produkthaftungsgesetz bleibt unberührt. Sie sind für regelmäßige '
                'Sicherungen wichtiger Daten mitverantwortlich; nutzen Sie dafür den Datenexport.',
          ),
          const _Abschnitt(
            '8. Open Source',
            'Der Quellcode steht unter der GNU Affero General Public License (AGPL-3.0). Sie können '
                'die Software auf eigenen Servern betreiben. Die Lizenz regelt Ihre Rechte am '
                'Quellcode; diese Nutzungsbedingungen gelten für die Nutzung dieser Instanz.',
          ),
          const _Abschnitt(
            '9. Schlussbestimmungen',
            'Es gilt deutsches Recht unter Ausschluss des UN-Kaufrechts; zwingende '
                'Verbraucherschutzvorschriften Ihres Aufenthaltsstaats bleiben unberührt. Sollten '
                'einzelne Bestimmungen unwirksam sein, bleibt der Rest wirksam.',
          ),
        ],
      );
}
