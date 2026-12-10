import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';

import '../../models/customer.dart';
import '../../models/profil.dart';
import '../../services/kundenlink.dart';
import '../../services/nachweis.dart';
import '../../services/supabase_service.dart';
import '../../services/unterschriften.dart';
import 'confirm.dart';
import 'link_dialog.dart';
import 'signature_dialog.dart';

/// Die eigene hinterlegte Unterschrift; fehlt sie, wird einmal danach gefragt.
Future<String?> eigeneUnterschrift(BuildContext context) async {
  var b64 = await Unterschriften.meine();
  if (b64 == null && context.mounted) {
    b64 = await showSignatureDialog(context, 'Zuerst Ihre eigene Unterschrift');
    if (b64 != null) await Unterschriften.speichereMeine(b64);
  }
  return b64;
}

void _melde(BuildContext context, String t) {
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
}

/// Ansehen, unterschreiben, versenden und löschen eines Stundennachweises.
Future<void> zeigeNachweis(BuildContext context, Nachweis n, Customer? kunde) async {
  final profil = await SupabaseService.getProfil();
  if (!context.mounted) return;
  await Navigator.push(context,
      MaterialPageRoute<void>(builder: (_) => _NachweisSeite(nachweis: n, kunde: kunde, profil: profil)));
}

class _NachweisSeite extends StatefulWidget {
  const _NachweisSeite({required this.nachweis, required this.kunde, required this.profil});

  final Nachweis nachweis;
  final Customer? kunde;
  final Profil profil;

  @override
  State<_NachweisSeite> createState() => _NachweisSeiteState();
}

class _NachweisSeiteState extends State<_NachweisSeite> {
  late Nachweis _n = widget.nachweis;

  @override
  void initState() {
    super.initState();
    Kundenlink.neu.addListener(_laden);
  }

  @override
  void dispose() {
    Kundenlink.neu.removeListener(_laden);
    super.dispose();
  }

  Future<void> _laden() async {
    final n = (await Nachweis.alle()).where((x) => x.id == _n.id).firstOrNull;
    if (n != null && mounted) setState(() => _n = n);
  }

  Future<void> _tue(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      if (mounted) _melde(context, 'Fehler: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _unterschreiben({required bool selbst}) => _tue(() async {
        final b64 = selbst
            ? await eigeneUnterschrift(context)
            : await showSignatureDialog(context, 'Unterschrift ${widget.kunde?.name ?? 'Kunde'}');
        if (b64 == null) return;
        final neu = selbst ? _n.mit(ich: b64) : _n.mit(kunde: b64);
        await neu.speichern();
        if (mounted) setState(() => _n = neu);
      });

  Future<void> _link() => _tue(() async {
        if (_n.ich == null) await _unterschreiben(selbst: true);
        if (!mounted) return;
        _melde(context, 'Der Link wird erstellt');
        final link = await Kundenlink.nachweis(_n, widget.profil, widget.kunde);
        if (!mounted) return;
        await zeigeKundenlink(context,
            link: link,
            betreff: '${_n.titel} zum Unterschreiben',
            an: widget.kunde?.email ?? '',
            telefon: widget.kunde?.telefon ?? '',
            zurueck: () => Kundenlink.zurueckziehen('rechnung', 'nachweis:${_n.id}'));
      });

  Future<void> _loeschen() => _tue(() async {
        if (!await confirmDelete(context, '${_n.titel} löschen?', hint: 'Die Zeiteinträge bleiben erhalten.')) return;
        if (Kundenlink.moeglich) await Kundenlink.zurueckziehen('rechnung', 'nachweis:${_n.id}');
        await SupabaseService.deleteExtra(_n.id);
        if (mounted) Navigator.pop(context);
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Stundennachweis'), actions: [
          IconButton(tooltip: 'Löschen', icon: const Icon(Icons.delete_outline), onPressed: _loeschen),
        ]),
        body: Column(children: [
          Expanded(
            child: PdfPreview(
              key: ValueKey('${_n.ich?.length}-${_n.kunde?.length}'),
              build: (_) => _n.pdf(widget.profil, widget.kunde),
              pdfFileName: 'Stundennachweis.pdf',
              canChangeOrientation: false,
              canChangePageFormat: false,
              canDebug: false,
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
                if (_n.ich == null)
                  OutlinedButton(onPressed: () => _unterschreiben(selbst: true), child: const Text('Ich unterschreibe')),
                if (_n.kunde == null)
                  OutlinedButton(onPressed: () => _unterschreiben(selbst: false), child: const Text('Kunde unterschreibt hier')),
                if (_n.kunde == null && Kundenlink.moeglich)
                  FilledButton(onPressed: _link, child: const Text('Per Link unterschreiben lassen')),
                if (_n.fertig)
                  Text('Unterschrieben am ${DateFormat('dd.MM.yyyy').format(_n.am ?? DateTime.now())}'),
              ]),
            ),
          ),
        ]),
      );
}
