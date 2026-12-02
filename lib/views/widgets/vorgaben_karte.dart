import 'package:flutter/material.dart';

import '../../services/vorgaben.dart';

/// Vorgaben für neue Angebote und Rechnungen und die Abschnitte der Startseite.
class VorgabenKarte extends StatefulWidget {
  const VorgabenKarte({super.key});

  @override
  State<VorgabenKarte> createState() => _VorgabenKarteState();
}

class _VorgabenKarteState extends State<VorgabenKarte> {
  Vorgaben _v = Vorgaben.aktuell;

  @override
  void initState() {
    super.initState();
    Vorgaben.laden().then((v) {
      if (mounted) setState(() => _v = v);
    });
  }

  Future<void> _setze(Vorgaben v) async {
    setState(() => _v = v);
    try {
      await Vorgaben.speichern(v);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Speichern fehlgeschlagen: $e')));
    }
  }

  Widget _zahl(String label, num wert, ValueChanged<String> fertig, {String? hilfe}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          key: ValueKey('$label$wert'),
          initialValue: '$wert'.replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ','),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label, helperText: hilfe),
          onFieldSubmitted: fertig,
          onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
          onChanged: (t) {
            final n = num.tryParse(t.trim().replaceAll(',', '.'));
            if (n != null && n >= 0 && n <= 365) fertig(t);
          },
        ),
      );

  num? _n(String t) => num.tryParse(t.trim().replaceAll(',', '.'));

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _zahl('Zahlungsziel für Rechnungen (Tage)', _v.zahlungsziel,
            (t) => _setze(_v.mit(zahlungsziel: _n(t)?.round() ?? _v.zahlungsziel))),
        _zahl('Angebote gültig (Tage)', _v.angebotGueltig,
            (t) => _setze(_v.mit(angebotGueltig: _n(t)?.round() ?? _v.angebotGueltig))),
        _zahl('Umsatzsteuer (%)', _v.ustSatz, (t) => _setze(_v.mit(ustSatz: _n(t)?.toDouble() ?? _v.ustSatz)),
            hilfe: 'Gilt nicht als Kleinunternehmer. Ändern Sie den Satz je Rechnung bei Bedarf.'),
        const SizedBox(height: 8),
        Text('Startseite', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in Vorgaben.startseite)
            FilterChip(
              label: Text(a),
              selected: !_v.startseiteAus.contains(a),
              onSelected: (an) =>
                  _setze(_v.mit(startseiteAus: an ? ({..._v.startseiteAus}..remove(a)) : {..._v.startseiteAus, a})),
            ),
        ]),
      ]);
}
