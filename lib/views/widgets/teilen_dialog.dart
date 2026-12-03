import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../main.dart' show navigatorKey;

enum TeilenZiel { oeffnen, speichern, mail, whatsapp, drucken, system }

/// Welche Wege es auf dem Gerät gibt. Auf dem Mac ersetzt dieses Fenster das Teilen-Menü des Systems.
List<TeilenZiel> teilenZiele(
    {required bool web, required TargetPlatform system, required bool pdf}) {
  final mobil =
      system == TargetPlatform.android || system == TargetPlatform.iOS;
  return [
    if (!web && !mobil) TeilenZiel.oeffnen,
    TeilenZiel.speichern,
    // auf dem Handy wählt das Teilen-Menü des Systems Mail, WhatsApp und andere Apps mit Anhang
    if (mobil) TeilenZiel.system else ...[TeilenZiel.mail, TeilenZiel.whatsapp],
    if (pdf) TeilenZiel.drucken,
  ];
}

const _mac = MethodChannel('pd/teilen');

/// Fragt, was mit der Datei geschehen soll.
Future<void> teile(Uint8List bytes, String name, {String? betreff}) async {
  final context = navigatorKey.currentContext;
  if (context == null) return;
  final pdf = name.toLowerCase().endsWith('.pdf');
  final ziele =
      teilenZiele(web: kIsWeb, system: defaultTargetPlatform, pdf: pdf);
  await showDialog<void>(
    context: context,
    builder: (_) => _TeilenDialog(
        bytes: bytes,
        name: name,
        betreff: betreff ?? name.replaceAll(RegExp(r'\.[^.]*$'), ''),
        ziele: ziele),
  );
}

class _TeilenDialog extends StatefulWidget {
  const _TeilenDialog(
      {required this.bytes,
      required this.name,
      required this.betreff,
      required this.ziele});

  final Uint8List bytes;
  final String name, betreff;
  final List<TeilenZiel> ziele;

  @override
  State<_TeilenDialog> createState() => _TeilenDialogState();
}

class _TeilenDialogState extends State<_TeilenDialog> {
  String? _stand;
  bool _laeuft = false;

  bool get _istMac => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;
  String get _mime => switch (widget.name.toLowerCase().split('.').last) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        'jpg' || 'jpeg' => 'image/jpeg',
        'csv' => 'text/csv',
        _ => 'application/octet-stream',
      };

  XFile get _datei =>
      XFile.fromData(widget.bytes, name: widget.name, mimeType: _mime);

  /// Legt die Datei kurz ab, damit andere Programme sie öffnen oder anhängen können.
  Future<String> _ablegen() async {
    final pfad =
        '${(await getApplicationCacheDirectory()).path}/${widget.name.replaceAll(RegExp(r'[/\\:]'), '-')}';
    await _datei.saveTo(pfad);
    return pfad;
  }

  Future<bool> _speichern() async {
    if (kIsWeb) {
      await Printing.sharePdf(
          bytes: widget.bytes,
          filename: widget.name); // im Browser ein Download
      return true;
    }
    return await FilePicker.platform
            .saveFile(fileName: widget.name, bytes: widget.bytes) !=
        null;
  }

  Uri get _mailAdresse => Uri(
      scheme: 'mailto',
      query: 'subject=${Uri.encodeComponent(widget.betreff)}');

  Future<String?> _tue(TeilenZiel z) async {
    switch (z) {
      case TeilenZiel.oeffnen:
        if (!await launchUrl(Uri.file(await _ablegen())))
          throw Exception('Kein Programm zum Öffnen gefunden.');
        return null;
      case TeilenZiel.speichern:
        return await _speichern() ? 'Gespeichert.' : null;
      case TeilenZiel.drucken:
        await Printing.layoutPdf(
            onLayout: (_) async => widget.bytes, name: widget.name);
        return null;
      case TeilenZiel.system:
        await Share.shareXFiles([_datei],
            subject: widget.betreff, fileNameOverrides: [widget.name]);
        return null;
      case TeilenZiel.mail:
        if (_istMac) {
          if (await _mac.invokeMethod<bool>('mail',
                  {'pfad': await _ablegen(), 'betreff': widget.betreff}) ==
              true) {
            return 'Neue E-Mail mit Anhang geöffnet.';
          }
          throw Exception(
              'Auf diesem Mac ist kein E-Mail-Programm eingerichtet.');
        }
        // anderswo kann ein Mail-Link nichts anhängen
        if (!await _speichern()) return null;
        await launchUrl(_mailAdresse);
        return 'Datei gespeichert. Hängen Sie sie in der neuen E-Mail an.';
      case TeilenZiel.whatsapp:
        if (_istMac) {
          if (await _mac
                  .invokeMethod<bool>('kopieren', {'pfad': await _ablegen()}) !=
              true) {
            throw Exception('Die Datei ließ sich nicht kopieren.');
          }
          if (!await launchUrl(Uri.parse('whatsapp://')))
            await launchUrl(Uri.parse('https://web.whatsapp.com'));
          return 'Datei kopiert. Öffnen Sie in WhatsApp den Chat und fügen Sie sie mit ⌘V ein.';
        }
        if (!await _speichern()) return null;
        await launchUrl(Uri.parse('https://web.whatsapp.com'),
            mode: LaunchMode.externalApplication);
        return 'Datei gespeichert. Ziehen Sie sie in den Chat.';
    }
  }

  Future<void> _waehle(TeilenZiel z) async {
    setState(() => _laeuft = true);
    String? stand;
    try {
      stand = await _tue(z);
    } catch (e) {
      stand = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) {
      setState(() {
        _laeuft = false;
        _stand = stand;
      });
    }
  }

  (IconData, String) _anzeige(TeilenZiel z) => switch (z) {
        TeilenZiel.oeffnen => (Icons.visibility_outlined, 'Ansehen'),
        TeilenZiel.speichern => (
            Icons.save_alt,
            kIsWeb ? 'Herunterladen' : 'Auf dem Gerät speichern'
          ),
        TeilenZiel.mail => (Icons.mail_outline, 'Per E-Mail senden'),
        TeilenZiel.whatsapp => (Icons.chat_outlined, 'Über WhatsApp senden'),
        TeilenZiel.drucken => (Icons.print_outlined, 'Drucken'),
        TeilenZiel.system => (
            Icons.send_outlined,
            'E-Mail, WhatsApp oder andere App'
          ),
      };

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final z in widget.ziele)
                    ListTile(
                      leading: Icon(_anzeige(z).$1,
                          color: Theme.of(context).colorScheme.primary),
                      title: Text(_anzeige(z).$2),
                      enabled: !_laeuft,
                      onTap: () => _waehle(z),
                    ),
                  if (_stand != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Text(_stand!,
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant)),
                    ),
                ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Schließen'))
        ],
      );
}
