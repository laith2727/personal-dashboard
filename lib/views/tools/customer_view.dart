import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../services/kunden_import.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'galerien_view.dart';

import '../../models/calendar.dart';
import '../../models/customer.dart';
import '../../models/dokument.dart';
import '../../models/project.dart';
import '../../services/galerie.dart';
import '../../services/google_direkt.dart';
import '../../services/kundenlink.dart';
import '../../services/zugang.dart';
import '../../services/supabase_service.dart';
import '../widgets/anhang_dialog.dart';
import '../widgets/confirm.dart';
import '../widgets/leer.dart';
import '../widgets/link_dialog.dart';
import '../widgets/wischbar.dart';

class CustomerView extends StatefulWidget {
  const CustomerView({super.key});

  @override
  State<CustomerView> createState() => _CustomerViewState();
}

class _CustomerViewState extends State<CustomerView> {
  List<Customer> _customers = [];
  List<Project> _projekte = [];
  List<Dokument> _dokumente = [];
  List<CalendarItem> _termine = [];
  bool _loading = true;
  String _query = '';
  String? _gewaehlt;

  @override
  void initState() {
    super.initState();
    _load();
    // Antworten aus Kundenlinks sofort zeigen
    Kundenlink.neu.addListener(_load);
    Kundenlink.abholen();
  }

  @override
  void dispose() {
    Kundenlink.neu.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        SupabaseService.getCustomers(),
        SupabaseService.getProjects(),
        SupabaseService.getDokumente(),
        SupabaseService.getCalendarItems(),
      ]);
      if (!mounted) return;
      final liste = r[0] as List<Customer>;
      liste.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() {
        _customers = liste;
        _projekte = r[1] as List<Project>;
        _dokumente = r[2] as List<Dokument>;
        _termine = r[3] as List<CalendarItem>;
      });
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
    );
  }

  List<Customer> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _customers;
    return _customers
        .where((c) => [c.name, c.unternehmen, c.instagramHandle, c.email]
            .whereType<String>()
            .any((s) => s.toLowerCase().contains(q)))
        .toList();
  }

  Future<void> _kontaktLink(Customer c) async {
    try {
      final link = await Kundenlink.kontakt(c, await SupabaseService.getProfil());
      if (!mounted) return;
      await zeigeKundenlink(context,
          link: link,
          betreff: 'Bitte tragen Sie hier Ihre Kontaktdaten ein',
          an: c.email ?? '',
          telefon: c.telefon ?? '',
          zurueck: () => Kundenlink.zurueckziehen('kontakt', c.id));
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _openForm([Customer? customer]) async {
    // den aktuellen Stand bearbeiten: der Kunde kann seine Daten inzwischen selbst eingetragen haben
    if (customer != null) {
      try {
        customer = (await SupabaseService.getCustomers()).where((x) => x.id == customer!.id).firstOrNull ?? customer;
      } catch (_) {}
      if (!mounted) return;
    }
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CustomerForm(customer: customer),
    );
    if (saved == true) await _load();
  }

  Future<void> _importieren() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'txt'], withData: true);
    final bytes = r?.files.single.bytes;
    if (bytes == null) return;
    try {
      String text;
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        text = latin1.decode(bytes); // ältere Tabellenprogramme
      }
      final erg = kundenAusCsv(text, _customers);
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kunden importieren'),
          content: Text('${erg.neu.length} neue Kunden, ${erg.uebersprungen} schon vorhandene werden übersprungen.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
            FilledButton(onPressed: erg.neu.isEmpty ? null : () => Navigator.pop(ctx, true), child: const Text('Importieren')),
          ],
        ),
      );
      if (ok != true) return;
      for (final c in erg.neu) {
        await SupabaseService.saveCustomer(c);
      }
      await _load();
    } catch (e) {
      _showError(e);
      await _load();
    }
  }

  Future<bool> _loeschen(Customer c) async {
    var anzahl = 0;
    try {
      anzahl = (await SupabaseService.getDokumente()).where((d) => d.kundeId == c.id).length;
    } catch (_) {}
    if (!mounted) return false;
    final hinweis = anzahl == 0
        ? '„${c.name}“ kommt für 30 Tage in den Papierkorb.'
        : 'An „${c.name}“ hängen $anzahl Angebote oder Rechnungen. Ohne den Kunden fehlt ihnen der Empfänger. '
            'Speichern Sie vorher die PDF-Dateien. Der Kunde bleibt 30 Tage im Papierkorb.';
    if (!await confirmDelete(context, 'Kunde löschen?', hint: hinweis)) return false;
    try {
      await SupabaseService.deleteCustomer(c.id);
      if (mounted) setState(() => _gewaehlt = null);
      await _load();
      return true;
    } catch (e) {
      _showError(e);
      return false;
    }
  }

  Widget _detail(Customer c, {VoidCallback? nachAenderung, VoidCallback? nachLoeschen}) => _KundeDetail(
        kunde: c,
        projekte: _projekte.where((p) => p.kundeId == c.id).toList(),
        dokumente: _dokumente.where((d) => d.kundeId == c.id).toList(),
        termine: _termine.where((t) => t.kundeId == c.id && !t.erledigt).toList()
          ..sort((a, b) => a.datumZeit.compareTo(b.datumZeit)),
        onKontaktLink: () => _kontaktLink(c),
        onBearbeiten: () async {
          await _openForm(c);
          nachAenderung?.call();
        },
        onLoeschen: () async {
          if (await _loeschen(c)) nachLoeschen?.call();
        },
      );

  /// Auf schmalen Fenstern: Detail als eigene Seite.
  Future<void> _oeffneSeite(Customer c) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => StatefulBuilder(builder: (ctx, neuZeichnen) {
          final aktuell = _customers.where((x) => x.id == c.id).firstOrNull ?? c;
          return Scaffold(
            appBar: AppBar(title: Text(aktuell.name)),
            body: _detail(aktuell,
                nachAenderung: () => neuZeichnen(() {}), nachLoeschen: () => Navigator.pop(ctx)),
          );
        }),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_customers.isEmpty ? 'Kunden' : 'Kunden (${_customers.length})'),
        actions: [IconButton(tooltip: 'Aus CSV importieren', icon: const Icon(Icons.upload_file), onPressed: _loading ? null : _importieren)],
      ),
      floatingActionButton: FloatingActionButton.extended(onPressed: _openForm, icon: const Icon(Icons.add), label: const Text('Neuer Kunde')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _customers.isEmpty
              ? LeerZustand(
                  icon: Icons.people_outline,
                  titel: 'Noch keine Kunden',
                  text: 'Legen Sie Kunden an, um Projekte, Termine und Rechnungen an einem Ort zu sehen.',
                  aktion: 'Ersten Kunden anlegen',
                  onAktion: _openForm,
                )
              : LayoutBuilder(builder: (context, constraints) {
                  final breit = constraints.maxWidth >= 760;
                  if (!breit) return _liste(false);
                  final auswahl = _customers.where((c) => c.id == _gewaehlt).firstOrNull ?? _filtered.firstOrNull;
                  return Row(children: [
                    SizedBox(width: 320, child: _liste(true, auswahl?.id)),
                    VerticalDivider(width: 1, thickness: 1, color: Theme.of(context).colorScheme.outlineVariant),
                    Expanded(child: auswahl == null ? const SizedBox.shrink() : _detail(auswahl)),
                  ]);
                }),
    );
  }

  Widget _liste(bool breit, [String? aktiv]) {
    final scheme = Theme.of(context).colorScheme;
    final list = _filtered;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Suchen', isDense: true),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      Expanded(
        child: list.isEmpty
            ? Center(child: Text('Keine Treffer für „$_query“'))
            : ListView.builder(
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final c = list[i];
                  return Wischbar(key: ValueKey(c.id), aktionen: [WischAktion('Bearbeiten', Icons.edit_outlined, () => _openForm(c)), WischAktion.loeschen(() => _loeschen(c))], child: ListTile(
                    selected: c.id == aktiv,
                    selectedTileColor: scheme.surfaceContainerHigh,
                    leading: CircleAvatar(
                      backgroundColor: scheme.surfaceContainerHigh,
                      foregroundColor: scheme.onSurface,
                      child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase()),
                    ),
                    title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: (c.unternehmen ?? '').isEmpty ? null : Text(c.unternehmen!, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => breit ? setState(() => _gewaehlt = c.id) : _oeffneSeite(c),
                  ));
                },
              ),
      ),
    ]);
  }
}

/// Alles zu einem Kunden auf einen Blick.
class _KundeDetail extends StatelessWidget {
  const _KundeDetail({
    required this.kunde,
    required this.projekte,
    required this.dokumente,
    required this.termine,
    required this.onKontaktLink,
    required this.onBearbeiten,
    required this.onLoeschen,
  });

  final Customer kunde;
  final List<Project> projekte;
  final List<Dokument> dokumente;
  final List<CalendarItem> termine;
  final VoidCallback onKontaktLink;
  final VoidCallback onBearbeiten;
  final VoidCallback onLoeschen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leise = theme.colorScheme.onSurfaceVariant;
    final geld = NumberFormat.currency(locale: 'de_DE', symbol: '€');
    final tag = DateFormat('d. MMM yyyy', 'de_DE');
    final c = kunde;
    final handle = c.instagramHandle?.replaceFirst('@', '') ?? '';
    final umsatz = dokumente.where((d) => d.typ == 'rechnung' && d.status == 'bezahlt').fold(0.0, (s, d) => s + d.brutto);

    Widget kontakt(IconData icon, String text, Uri uri) => OutlinedButton.icon(
          icon: Icon(icon, size: 18),
          label: Text(text),
          onPressed: () => launchUrl(uri, mode: LaunchMode.externalApplication),
        );

    List<Widget> block(String titel, List<Widget> zeilen, String leer) => [
          const SizedBox(height: 28),
          Text(titel, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          const Divider(height: 1),
          if (zeilen.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text(leer, style: TextStyle(color: leise)))
          else
            ...zeilen,
        ];

    Widget zeile(String titel, String unter, [String? rechts]) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(titel),
          subtitle: Text(unter),
          trailing: rechts == null ? null : Text(rechts),
        );

    return ListView(padding: const EdgeInsets.all(24), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w500)),
            if ((c.unternehmen ?? '').isNotEmpty) Text(c.unternehmen!, style: TextStyle(color: leise)),
            if (umsatz > 0) Text('Bezahlter Umsatz: ${geld.format(umsatz)}', style: TextStyle(color: leise)),
          ]),
        ),
        IconButton(tooltip: 'Bearbeiten', onPressed: onBearbeiten, icon: const Icon(Icons.edit_outlined)),
        IconButton(tooltip: 'Löschen', onPressed: onLoeschen, icon: const Icon(Icons.delete_outline)),
      ]),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if ((c.email ?? '').isNotEmpty) kontakt(Icons.mail_outline, c.email!, Uri(scheme: 'mailto', path: c.email)),
        if ((c.telefon ?? '').isNotEmpty) kontakt(Icons.call_outlined, c.telefon!, Uri(scheme: 'tel', path: c.telefon)),
        if (handle.isNotEmpty) kontakt(Icons.alternate_email, handle, Uri.https('instagram.com', '/$handle')),
      ]),
      if ('${c.adresse ?? ''}${c.plzOrt ?? ''}'.isNotEmpty) ...[
        const SizedBox(height: 16),
        SelectableText([c.adresse, c.plzOrt].where((t) => (t ?? '').isNotEmpty).join(', ')),
      ],
      if ((c.notizen ?? '').isNotEmpty) ...[const SizedBox(height: 16), SelectableText(c.notizen!)],
      if (Kundenlink.moeglich) ...[
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.link, size: 18),
            label: const Text('Kontaktdaten per Link ausfüllen lassen'),
            onPressed: onKontaktLink,
          ),
        ),
      ],
      ...block('Projekte', [for (final p in projekte) zeile(p.titel, p.status.label)], 'Noch kein Projekt für diesen Kunden.'),
      ...block('Nächste Termine', [for (final t in termine.take(5)) zeile(t.titel, tag.format(t.datumZeit))], 'Keine offenen Termine.'),
      const SizedBox(height: 24),
      Text('Galerien', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      GalerieListe(key: ValueKey('g${c.id}'), kundeId: c.id),
      ...block(
        'Angebote und Rechnungen',
        [for (final d in dokumente) zeile(d.nummer, Dokument.statusLabels[d.status] ?? d.status, geld.format(d.brutto))],
        'Noch kein Angebot und keine Rechnung.',
      ),
      const SizedBox(height: 24),
      Text('Eigene Belege', style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      Text('Rechnungen und Quittungen, die außerhalb der App entstanden sind.', style: TextStyle(color: leise)),
      const SizedBox(height: 8),
      AnhangListe(key: ValueKey('b${c.id}'), art: 'kundenbeleg', bezug: c.id, knopf: 'Datei hinzufügen'),
    ]);
  }
}

String? _opt(TextEditingController c) {
  final t = c.text.trim();
  return t.isEmpty ? null : t;
}

class _CustomerForm extends StatefulWidget {
  const _CustomerForm({this.customer});

  final Customer? customer;

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.customer?.name ?? '');
  late final _company =
      TextEditingController(text: widget.customer?.unternehmen ?? '');
  late final _instagram = TextEditingController(
      text: widget.customer?.instagramHandle?.replaceFirst('@', '') ?? '');
  late final _email = TextEditingController(text: widget.customer?.email ?? '');
  late final _phone = TextEditingController(text: widget.customer?.telefon ?? '');
  late final _strasse = TextEditingController(text: widget.customer?.adresse ?? '');
  late final _ort = TextEditingController(text: widget.customer?.plzOrt ?? '');
  late final _notes = TextEditingController(text: widget.customer?.notizen ?? '');
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _company, _instagram, _email, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final base = widget.customer;
    final customer = Customer(
      id: base?.id ?? '',
      userId: base?.userId ?? SupabaseService.currentUser?.id ?? '',
      name: _name.text.trim(),
      unternehmen: _opt(_company),
      instagramHandle: _opt(_instagram)?.replaceFirst('@', ''),
      email: _opt(_email),
      telefon: _opt(_phone),
      notizen: _opt(_notes),
      adresse: _opt(_strasse),
      plzOrt: _opt(_ort),
      createdAt: base?.createdAt ?? DateTime.now(),
    );
    try {
      final id = await SupabaseService.saveCustomer(customer);
      String? ohneGalerie;
      if (base == null && !kIsWeb && (await Zugang.laden()).googleDrive) {
        try {
          await kundenGalerie(Customer(id: id, name: customer.name, createdAt: customer.createdAt));
        } catch (e) {
          ohneGalerie = 'Der Kunde ist gespeichert, die Galerie in Drive ließ sich nicht anlegen: ${GoogleDirekt.fehlertext(e)}';
        }
      }
      if (!mounted) return;
      if (ohneGalerie != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ohneGalerie)));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.customer == null ? 'Neuer Kunde' : 'Kunde bearbeiten',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name ist erforderlich' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _company,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Unternehmen'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _instagram,
                decoration: const InputDecoration(
                  labelText: 'Instagram',
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-Mail'),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isNotEmpty && !t.contains('@')) {
                    return 'Ungültige E-Mail-Adresse';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telefon'),
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _strasse, decoration: const InputDecoration(labelText: 'Straße und Hausnummer')),
              const SizedBox(height: 12),
              TextFormField(controller: _ort, decoration: const InputDecoration(labelText: 'PLZ und Ort')),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Notizen'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Speichern'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
