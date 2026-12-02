import 'package:flutter/material.dart';

import '../../services/suche.dart';

class SucheView extends StatefulWidget {
  const SucheView({super.key});

  @override
  State<SucheView> createState() => _SucheViewState();
}

class _SucheViewState extends State<SucheView> {
  List<Treffer>? _alle;
  String _eingabe = '';

  @override
  void initState() {
    super.initState();
    _laden();
  }

  Future<void> _laden() async {
    final a = await ladeSuchbares();
    if (mounted) setState(() => _alle = a);
  }

  @override
  Widget build(BuildContext context) {
    final treffer = filtere(_alle ?? const [], _eingabe);
    final leise =
        TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Suche')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                autofocus: true,
                decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    labelText: 'Kunde, Projekt, Rechnung, Termin …'),
                onChanged: (v) => setState(() => _eingabe = v),
              ),
            ),
            if (_alle == null) const LinearProgressIndicator(),
            Expanded(
              child: treffer.isEmpty
                  ? Center(
                      child: Text(
                          _eingabe.trim().isEmpty
                              ? 'Geben Sie einen Suchbegriff ein.'
                              : 'Keine Treffer.',
                          style: leise))
                  : ListView.builder(
                      itemCount: treffer.length,
                      itemBuilder: (context, i) {
                        final t = treffer[i];
                        return ListTile(
                          leading: SizedBox(
                              width: 80, child: Text(t.art, style: leise)),
                          title: Text(t.titel),
                          subtitle: t.info.isEmpty ? null : Text(t.info),
                          onTap: () async {
                            await Navigator.pushNamed(context, t.route,
                                arguments: t.objekt);
                            await _laden();
                          },
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
