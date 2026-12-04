import 'package:flutter/material.dart';

import '../widgets/sonne_dialog.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/leer.dart';
import '../../models/location.dart';
import '../../services/supabase_service.dart';
import '../widgets/wischbar.dart';

final _eur = NumberFormat.currency(locale: 'de_DE', symbol: '€');

String? _opt(TextEditingController c) {
  final t = c.text.trim();
  return t.isEmpty ? null : t;
}

Widget _begrenzt(Widget child) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: child,
      ),
    );

String? _mapsLink(LocationItem o) {
  final url = o.mapsUrl?.trim();
  if (url != null && url.isNotEmpty) return url;
  final adr = o.adresse?.trim();
  if (adr == null || adr.isEmpty) return null;
  return 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(adr)}';
}

class LocationsView extends StatefulWidget {
  const LocationsView({super.key});

  @override
  State<LocationsView> createState() => _LocationsViewState();
}

class _LocationsViewState extends State<LocationsView> {
  List<LocationItem> _items = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final liste = await SupabaseService.getLocations();
      if (!mounted) return;
      liste.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() => _items = liste);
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

  List<LocationItem> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items
        .where((o) => [o.name, o.adresse, o.kontakt]
            .whereType<String>()
            .any((s) => s.toLowerCase().contains(q)))
        .toList();
  }

  Future<void> _edit([LocationItem? item]) async {
    final ergebnis = await showDialog<LocationItem>(
      context: context,
      builder: (_) => _LocationDialog(item: item),
    );
    if (ergebnis == null) return;
    try {
      await SupabaseService.saveLocation(ergebnis);
      await _load();
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _confirmDelete(LocationItem o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ort löschen?'),
        content: Text('„${o.name}“ wird dauerhaft entfernt.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SupabaseService.deleteLocation(o.id);
      if (!mounted) return;
      setState(() => _items.removeWhere((x) => x.id == o.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ort gelöscht')),
      );
    } catch (e) {
      _showError(e);
    }
  }

  Future<void> _oeffnen(String url) async {
    try {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('Karte konnte nicht geöffnet werden');
    } catch (e) {
      _showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Locations')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Ort'),
      ),
      body: _begrenzt(
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Name, Adresse oder Kontakt suchen',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final list = _filtered;
    return RefreshIndicator(
      onRefresh: _load,
      child: list.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (_items.isEmpty)
                  LeerZustand(
                    icon: Icons.place_outlined,
                    titel: 'Noch keine Orte',
                    text: 'Drehorte mit Adresse und Notizen sammeln, damit Sie sie wiederfinden.',
                    aktion: 'Ersten Ort anlegen',
                    onAktion: () => _edit(),
                  )
                else
                  const Padding(padding: EdgeInsets.all(32), child: Text('Keine Treffer.', textAlign: TextAlign.center)),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _card(list[i]),
            ),
    );
  }

  Widget _card(LocationItem o) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final adresse = o.adresse?.trim();
    final kontakt = o.kontakt?.trim();
    final notizen = o.notizen?.trim();
    final kosten = o.kosten;
    final link = _mapsLink(o);

    return Wischbar(key: ValueKey(o.id), aktionen: [WischAktion('Bearbeiten', Icons.edit_outlined, () => _edit(o)), WischAktion.loeschen(() => _confirmDelete(o))], child: Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _edit(o),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.place_outlined, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      o.name,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(tooltip: 'Sonnenstand', icon: const Icon(Icons.wb_twilight), onPressed: () => zeigeSonne(context, o)),
                  IconButton(
                    tooltip: 'Löschen',
                    icon: Icon(Icons.delete_outline, color: scheme.error),
                    onPressed: () => _confirmDelete(o),
                  ),
                ],
              ),
              if (adresse != null && adresse.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 32, bottom: 2),
                  child: Text(adresse),
                ),
              if (kontakt != null && kontakt.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 32, bottom: 2),
                  child: Text('Kontakt: $kontakt', style: theme.textTheme.bodySmall),
                ),
              if (kosten != null)
                Padding(
                  padding: const EdgeInsets.only(left: 32, bottom: 2),
                  child: Text(
                    'Kosten: ${_eur.format(kosten)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              if (notizen != null && notizen.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 32, bottom: 2),
                  child: Text(
                    notizen,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: link == null ? null : () => _oeffnen(link),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('In Karten öffnen'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ));
  }
}

class _LocationDialog extends StatefulWidget {
  const _LocationDialog({this.item});

  final LocationItem? item;

  @override
  State<_LocationDialog> createState() => _LocationDialogState();
}

class _LocationDialogState extends State<_LocationDialog> {
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _adresse = TextEditingController(text: widget.item?.adresse ?? '');
  late final _mapsUrl = TextEditingController(text: widget.item?.mapsUrl ?? '');
  late final _kontakt = TextEditingController(text: widget.item?.kontakt ?? '');
  late final _koord = TextEditingController(text: widget.item?.koordinaten ?? '');
  late final _kosten = TextEditingController(
      text: widget.item?.kosten?.toStringAsFixed(2).replaceAll('.', ',') ?? '');
  late final _notizen = TextEditingController(text: widget.item?.notizen ?? '');
  String? _fehler;

  @override
  void dispose() {
    for (final c in [_name, _adresse, _mapsUrl, _koord, _kontakt, _kosten, _notizen]) {
      c.dispose();
    }
    super.dispose();
  }

  void _speichern() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _fehler = 'Name ist erforderlich.');
      return;
    }
    final kostenText = _kosten.text.trim().replaceAll(',', '.');
    final kosten = kostenText.isEmpty ? null : double.tryParse(kostenText);
    if (kostenText.isNotEmpty && kosten == null) {
      setState(() => _fehler = 'Ungültiger Betrag.');
      return;
    }
    final base = widget.item;
    Navigator.pop(
      context,
      LocationItem(
        id: base?.id ?? '',
        userId: base?.userId ?? SupabaseService.currentUser?.id ?? '',
        name: name,
        adresse: _opt(_adresse),
        mapsUrl: _opt(_mapsUrl),
        kontakt: _opt(_kontakt),
        koordinaten: _opt(_koord),
        kosten: kosten,
        notizen: _opt(_notizen),
        createdAt: base?.createdAt ?? DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.item == null ? 'Neuer Ort' : 'Ort bearbeiten'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name *'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _adresse,
              minLines: 1,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Adresse'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _mapsUrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Google-Maps-Link (optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _koord,
              decoration: const InputDecoration(labelText: 'Koordinaten (für den Sonnenstand)', hintText: '52.0270, 8.9010'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _kontakt,
              decoration: const InputDecoration(labelText: 'Kontakt'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _kosten,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Kosten',
                suffixText: '€',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notizen,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Notizen'),
            ),
            if (_fehler != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_fehler!, style: TextStyle(color: scheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: _speichern,
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
