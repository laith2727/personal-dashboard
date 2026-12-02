import 'package:flutter/material.dart';

import '../../services/erinnerungen.dart';

class ErinnerungSchalter extends StatefulWidget {
  const ErinnerungSchalter({super.key});

  @override
  State<ErinnerungSchalter> createState() => ErinnerungSchalterState();
}

class ErinnerungSchalterState extends State<ErinnerungSchalter> {
  bool _an = false;

  @override
  void initState() {
    super.initState();
    Erinnerungen.istAn().then((v) {
      if (mounted) setState(() => _an = v);
    });
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Mitteilungen auf diesem Gerät'),
        subtitle: const Text('Termine eine Stunde vorher, Fristen am Vortag, geplante Beiträge zur geplanten Zeit.'),
        value: _an,
        onChanged: (v) async {
          try {
            final neu = await Erinnerungen.setze(v);
            if (mounted) setState(() => _an = neu);
            if (v && !neu && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Das Gerät erlaubt keine Mitteilungen. Bitte in den Systemeinstellungen freigeben.')));
            }
          } catch (e) {
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Nicht möglich: $e')));
          }
        },
      );
}
