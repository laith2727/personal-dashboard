import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/betrieb.dart';
import '../../models/customer.dart';
import '../../models/dokument.dart';
import '../../models/profil.dart';
import '../../models/project.dart';
import '../../models/vertrag.dart';
import '../../services/edge_api.dart';
import '../../services/pdf_helper.dart';
import '../../services/supabase_service.dart';

class _Vorlage {
  final String name;
  final String betreff;
  final String text;
  const _Vorlage(this.name, this.betreff, this.text);
}

const _vorlagen = [
  _Vorlage(
    'Anfrage beantworten',
    'Ihre Anfrage – {projekt}',
    '{anrede}\n\nvielen Dank für Ihre Anfrage. Gerne setze ich {projekt} für Sie um.\n\n'
        'Damit ich Ihnen ein passendes Angebot unterbreiten kann, benötige ich noch einige '
        'Angaben: Termin, Ort, Umfang sowie den Verwendungszweck der Aufnahmen.\n\n'
        'Gerne besprechen wir die Details auch telefonisch. Teilen Sie mir hierfür einfach '
        'einen passenden Zeitpunkt mit.\n\nMit freundlichen Grüßen\n{absender}',
  ),
  _Vorlage(
    'Angebot senden',
    'Angebot – {projekt}',
    '{anrede}\n\nanbei übersende ich Ihnen mein Angebot für {projekt}.\n\n'
        'Das Angebot ist 30 Tage gültig. Bei Rückfragen stehe ich Ihnen jederzeit gerne zur '
        'Verfügung.\n\nMit freundlichen Grüßen\n{absender}',
  ),
  _Vorlage(
    'Terminbestätigung',
    'Terminbestätigung – {projekt}',
    '{anrede}\n\nhiermit bestätige ich Ihnen unseren Termin für {projekt}.\n\n'
        'Bitte denken Sie an eine Ansprechperson vor Ort, den Zugang zur Location sowie '
        'gegebenenfalls erforderliche Genehmigungen.\n\nIch freue mich auf die '
        'Zusammenarbeit.\n\nMit freundlichen Grüßen\n{absender}',
  ),
  _Vorlage(
    'Auslieferung',
    'Ihre Aufnahmen – {projekt}',
    '{anrede}\n\nIhre Aufnahmen zu {projekt} sind fertig. '
        'Über den folgenden Link erreichen Sie die Galerie:\n\n{link}\n\n'
        'Bitte geben Sie mir Rückmeldung, ob alles Ihren Vorstellungen entspricht oder ob '
        'Sie Änderungswünsche haben.\n\nMit freundlichen Grüßen\n{absender}',
  ),
  _Vorlage(
    'Rechnung senden',
    'Rechnung – {projekt}',
    '{anrede}\n\nanbei erhalten Sie die Rechnung zu {projekt}. '
        'Ich bitte Sie, den Rechnungsbetrag innerhalb von 14 Tagen auf das angegebene Konto '
        'zu überweisen.\n\nVielen Dank für die angenehme Zusammenarbeit.\n\n'
        'Mit freundlichen Grüßen\n{absender}',
  ),
  _Vorlage(
    'Zahlungserinnerung',
    'Zahlungserinnerung – {projekt}',
    '{anrede}\n\nich erlaube mir, Sie freundlich an die offene Rechnung zu {projekt} zu '
        'erinnern. Sollten Sie die Zahlung bereits veranlasst haben, betrachten Sie dieses '
        'Schreiben bitte als gegenstandslos.\n\nBei Fragen melden Sie sich gerne bei mir.\n\n'
        'Mit freundlichen Grüßen\n{absender}',
  ),
  _Vorlage(
    'Nachfassen / Feedback',
    'Ihr Feedback zu {projekt}',
    '{anrede}\n\nich hoffe, Sie sind mit {projekt} zufrieden. '
        'Über eine kurze Bewertung oder eine Empfehlung würde ich mich sehr freuen.\n\n'
        'Sollten Sie erneut ein Projekt planen, stehe ich Ihnen gerne zur Verfügung.\n\n'
        'Mit freundlichen Grüßen\n{absender}',
  ),
];

/// Dieselben Vorlagen in der Du-Form, in der Reihenfolge von [_vorlagen].
const _duVorlagen = [
  _Vorlage(
    'Anfrage beantworten',
    'Deine Anfrage – {projekt}',
    '{anrede}\n\nvielen Dank für deine Anfrage. Gerne setze ich {projekt} für dich um.\n\n'
        'Damit ich dir ein passendes Angebot machen kann, brauche ich noch ein paar Angaben: '
        'Termin, Ort, Umfang und wofür du die Aufnahmen nutzen möchtest.\n\n'
        'Wir können die Details auch gern am Telefon besprechen. Sag mir einfach, wann es dir passt.\n\n'
        'Viele Grüße\n{absender}',
  ),
  _Vorlage(
    'Angebot senden',
    'Angebot – {projekt}',
    '{anrede}\n\nanbei findest du mein Angebot für {projekt}.\n\n'
        'Es ist 30 Tage gültig. Wenn du Fragen hast, melde dich jederzeit.\n\nViele Grüße\n{absender}',
  ),
  _Vorlage(
    'Terminbestätigung',
    'Terminbestätigung – {projekt}',
    '{anrede}\n\nhiermit bestätige ich unseren Termin für {projekt}.\n\n'
        'Denk bitte an eine Ansprechperson vor Ort, den Zugang zur Location und nötige Genehmigungen.\n\n'
        'Ich freue mich darauf.\n\nViele Grüße\n{absender}',
  ),
  _Vorlage(
    'Auslieferung',
    'Deine Aufnahmen – {projekt}',
    '{anrede}\n\ndeine Aufnahmen zu {projekt} sind fertig. Hier geht es zur Galerie:\n\n{link}\n\n'
        'Sag mir gern, ob alles passt oder ob du Änderungswünsche hast.\n\nViele Grüße\n{absender}',
  ),
  _Vorlage(
    'Rechnung senden',
    'Rechnung – {projekt}',
    '{anrede}\n\nanbei bekommst du die Rechnung zu {projekt}. Bitte überweise den Betrag innerhalb '
        'von 14 Tagen auf das angegebene Konto.\n\nDanke für die schöne Zusammenarbeit.\n\nViele Grüße\n{absender}',
  ),
  _Vorlage(
    'Zahlungserinnerung',
    'Zahlungserinnerung – {projekt}',
    '{anrede}\n\nkurze Erinnerung an die offene Rechnung zu {projekt}. Falls du schon überwiesen hast, '
        'ist diese Nachricht hinfällig.\n\nBei Fragen melde dich gern.\n\nViele Grüße\n{absender}',
  ),
  _Vorlage(
    'Nachfassen / Feedback',
    'Dein Feedback zu {projekt}',
    '{anrede}\n\nich hoffe, du bist mit {projekt} zufrieden. Über eine kurze Bewertung oder eine '
        'Empfehlung würde ich mich sehr freuen.\n\nWenn du wieder etwas planst, bin ich gern dabei.\n\n'
        'Viele Grüße\n{absender}',
  ),
];

/// Anrede für die gewählte Form; beim Du reicht der Vorname.
String anrede(String? name, {required bool du}) {
  final n = name?.trim() ?? '';
  if (du) return n.isEmpty ? 'Hallo,' : 'Hallo ${n.split(RegExp(r'\s+')).first},';
  return n.isEmpty ? 'Sehr geehrte Damen und Herren,' : 'Guten Tag $n,';
}

class MailView extends StatefulWidget {
  const MailView({super.key});

  @override
  State<MailView> createState() => _MailViewState();
}

class _MailViewState extends State<MailView> {
  List<Customer> _customers = [];
  List<Project> _projects = [];
  Profil? _profil;
  Customer? _kunde;
  Project? _projekt;
  int _v = 0;
  bool _du = false;
  List<Dokument> _dokumente = [];
  List<Vertrag> _vertraege = [];
  Map<String, dynamic>? _gmail;
  Object? _anhang;
  bool _sending = false;
  final _betreff = TextEditingController();
  final _text = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _betreff.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
        SupabaseService.getProfil(),
        SupabaseService.getDokumente(),
        SupabaseService.getVertraege(),
      ]);
      final form = (await SupabaseService.getExtras('mailform')).lastOrNull;
      Map<String, dynamic>? gm;
      try {
        gm = await EdgeApi.gmailStatus();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _customers = r[0] as List<Customer>;
        _projects = r[1] as List<Project>;
        _profil = r[2] as Profil;
        _dokumente = (r[3] as List<Dokument>).reversed.toList();
        _vertraege = (r[4] as List<Vertrag>).reversed.toList();
        _gmail = gm;
        _du = form?.text('form') == 'du';
        _loading = false;
      });
      _fill();
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Fehler: $e')));
    }
  }

  String _sub(String s) {
    final absender = (_profil?.inhaber?.isNotEmpty ?? false)
        ? _profil!.inhaber!
        : ((_profil?.firmenname?.isNotEmpty ?? false)
            ? _profil!.firmenname!
            : '[Ihr Name – bitte unter Einstellungen eintragen]');
    return s
        .replaceAll('{anrede}', anrede(_kunde?.name, du: _du))
        .replaceAll('{projekt}', _projekt?.titel ?? (_du ? 'dein Projekt' : 'Ihr Projekt'))
        .replaceAll('{link}', _projekt?.lieferLink ?? '[Link]')
        .replaceAll('{absender}', absender);
  }

  void _fill() {
    final v = (_du ? _duVorlagen : _vorlagen)[_v];
    _betreff.text = _sub(v.betreff);
    _text.text = _sub(v.text);
    setState(() {});
  }

  /// Die Wahl bleibt für das nächste Mal gespeichert.
  Future<void> _form(bool du) async {
    _du = du;
    _fill();
    try {
      final alt = (await SupabaseService.getExtras('mailform')).lastOrNull;
      await SupabaseService.saveExtra('mailform', {'form': du ? 'du' : 'sie'}, id: alt?.id ?? '');
    } catch (_) {} // die Wahl zu merken ist nur Komfort
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<void> _sendGmail() async {
    final to = _kunde?.email?.trim() ?? '';
    if (to.isEmpty) {
      _snack('Wählen Sie einen Kunden mit E-Mail-Adresse');
      return;
    }
    setState(() => _sending = true);
    try {
      String? name;
      String? b64;
      final a = _anhang;
      if (a is Dokument) {
        Customer? k;
        for (final c in _customers) {
          if (c.id == a.kundeId) k = c;
        }
        final bytes = await PdfHelper.build(a, _profil!, k ?? _kunde);
        name = '${a.nummer}.pdf';
        b64 = base64Encode(bytes);
      } else if (a is Vertrag) {
        final bytes = await PdfHelper.buildVertrag(a, _profil!, _kunde);
        name = '${a.titel.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')}.pdf';
        b64 = base64Encode(bytes);
      }
      await EdgeApi.gmailSend(
        to: to,
        subject: _betreff.text,
        text: _text.text,
        attachmentName: name,
        attachmentBase64: b64,
      );
      _snack('E-Mail an $to gesendet');
    } catch (e) {
      _snack('$e');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _open() async {
    final uri = Uri(
      scheme: 'mailto',
      path: _kunde?.email ?? '',
      query: 'subject=${Uri.encodeComponent(_betreff.text)}'
          '&body=${Uri.encodeComponent(_text.text)}',
    );
    final ok = await launchUrl(uri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Mail-App konnte nicht geöffnet werden')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('E-Mail-Vorlagen')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Förmlich (Sie)')),
                        ButtonSegment(value: true, label: Text('Persönlich (Du)')),
                      ],
                      selected: {_du},
                      onSelectionChanged: (v) => _form(v.first),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _vorlagen.length; i++)
                          ChoiceChip(
                            label: Text(_vorlagen[i].name),
                            selected: _v == i,
                            onSelected: (_) {
                              _v = i;
                              _fill();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<Customer?>(
                      initialValue: _kunde,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Kunde'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('– ohne –')),
                        ..._customers.map((c) => DropdownMenuItem(
                            value: c, child: Text(c.email?.isNotEmpty == true ? '${c.name} (${c.email})' : c.name))),
                      ],
                      onChanged: (v) {
                        _kunde = v;
                        _fill();
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<Project?>(
                      initialValue: _projekt,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Projekt'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('– ohne –')),
                        ..._projects.map((p) => DropdownMenuItem(value: p, child: Text(p.titel))),
                      ],
                      onChanged: (v) {
                        _projekt = v;
                        _fill();
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _betreff,
                      decoration: const InputDecoration(labelText: 'Betreff'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _text,
                      minLines: 10,
                      maxLines: 20,
                      decoration: const InputDecoration(labelText: 'Text', alignLabelWithHint: true),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<Object?>(
                      initialValue: _anhang,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'PDF anhängen (nur beim Senden über Gmail)'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('– kein Anhang –')),
                        ..._dokumente.map((d) => DropdownMenuItem<Object?>(
                            value: d, child: Text('${d.typ == 'rechnung' ? 'Rechnung' : 'Angebot'} ${d.nummer}'))),
                        ..._vertraege
                            .map((v) => DropdownMenuItem<Object?>(value: v, child: Text('Vertrag: ${v.titel}'))),
                      ],
                      onChanged: (v) => setState(() => _anhang = v),
                    ),
                    const SizedBox(height: 12),
                    if (_gmail?['connected'] == true)
                      Text('Gmail verbunden: ${_gmail?['email'] ?? ''}', style: Theme.of(context).textTheme.bodySmall)
                    else
                      Row(children: [
                        Expanded(
                          child: Text(_gmail?['message']?.toString() ?? 'Gmail ist nicht verbunden.',
                              style: Theme.of(context).textTheme.bodySmall),
                        ),
                        TextButton(
                          onPressed: () async {
                            try {
                              await EdgeApi.startGoogleOAuth();
                              if (Betrieb.lokal) await _load();
                            } catch (e) {
                              _snack('$e');
                            }
                          },
                          child: const Text('Google verbinden'),
                        ),
                      ]),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          icon: _sending
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.send),
                          label: const Text('Über Gmail senden'),
                          onPressed: _sending || _gmail?['connected'] != true ? null : _sendGmail,
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.mail_outline),
                          label: const Text('In Mail-App öffnen'),
                          onPressed: _open,
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.copy),
                          label: const Text('Text kopieren'),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: '${_betreff.text}\n\n${_text.text}'));
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kopiert')));
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
