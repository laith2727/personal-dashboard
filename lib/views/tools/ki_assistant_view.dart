import 'package:flutter/material.dart';

import '../../config/betrieb.dart';
import '../../models/content_plan.dart';
import '../../models/insights.dart';
import '../../services/edge_api.dart';
import '../../services/ki.dart';
import '../../services/ki_kontext.dart';
import '../../services/supabase_service.dart';
import '../../services/zugang.dart';
import '../widgets/confirm.dart';

class KiAssistantView extends StatefulWidget {
  const KiAssistantView({super.key});

  @override
  State<KiAssistantView> createState() => _KiAssistantViewState();
}

class _KiAssistantViewState extends State<KiAssistantView> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final List<Map<String, String>> _msgs = [];
  InstagramInsights? _insights;
  bool _sending = false;
  String? _chatId;
  List<Map<String, dynamic>> _chats = [];
  Zugang _zugang = Zugang();
  bool _geschaeft = false;

  static const _vorschlaege = [
    'Was steht heute für mich an?',
    'Welches Video lief am besten und warum?',
    'Was sollte ich diese Woche posten?',
    'Wie hat sich mein Konto entwickelt?',
  ];

  @override
  void initState() {
    super.initState();
    _loadInsights();
    EdgeApi.instagramAktuell().then((_) => _loadInsights());
    if (Betrieb.lokal) {
      Zugang.laden().then((z) {
        if (mounted) {
          setState(() {
            _zugang = z;
            _geschaeft = z.kiGeschaeft;
          });
        }
      });
    }
    _loadChats();
  }

  Future<void> _loadInsights() async {
    try {
      final i = await SupabaseService.getInsights();
      if (mounted) setState(() => _insights = i);
    } catch (_) {}
  }

  Future<void> _setzeGeschaeft(bool an) async {
    setState(() => _geschaeft = an);
    if (!Betrieb.lokal) return;
    final z = (await Zugang.laden()).mit({'ki_geschaeft': an ? '1' : ''});
    await Zugang.speichern(z);
    if (mounted) setState(() => _zugang = z);
  }

  String get _kopfzeile {
    final i = _insights;
    final anbieter = !Betrieb.lokal
        ? 'Groq'
        : [KiAnbieter.von(_zugang.kiAnbieter).name, _zugang.kiModell(_zugang.kiAnbieter)].where((t) => t.isNotEmpty).join(', ');
    return '$anbieter. ${i == null ? 'Noch keine Instagram-Daten.' : 'Instagram @${i.instaUsername ?? '?'} mit ${i.followerCount} Followern und allen gespeicherten Beiträgen.'}';
  }

  Future<void> _loadChats() async {
    try {
      final c = await SupabaseService.getChats();
      if (mounted) setState(() => _chats = c);
    } catch (_) {}
  }

  Future<void> _openChat(String id) async {
    try {
      final m = await SupabaseService.getChatMessages(id);
      if (!mounted) return;
      setState(() {
        _chatId = id;
        _msgs
          ..clear()
          ..addAll(m);
      });
      _toEnd();
    } catch (e) {
      _snack('Chat konnte nicht geladen werden: $e');
    }
  }

  void _newChat() => setState(() {
        _chatId = null;
        _msgs.clear();
      });

  Future<void> _renameChat(String id, String alt) async {
    final ctrl = TextEditingController(text: alt);
    final neu = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chat umbenennen'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Speichern')),
        ],
      ),
    );
    ctrl.dispose();
    if (neu == null || neu.isEmpty) return;
    try {
      await SupabaseService.renameChat(id, neu);
      await _loadChats();
    } catch (e) {
      _snack('Umbenennen fehlgeschlagen: $e');
    }
  }

  Future<void> _deleteChat(String id) async {
    try {
      await SupabaseService.deleteChat(id);
      if (_chatId == id) _newChat();
      await _loadChats();
    } catch (e) {
      _snack('Löschen fehlgeschlagen: $e');
    }
  }

  void _snack(String t) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  TextSpan _md(String text) {
    final spans = <InlineSpan>[];
    final bold = RegExp(r'\*\*(.+?)\*\*');
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i]
          .replaceFirst(RegExp(r'^\s*>\s?'), '')
          .replaceFirst(RegExp(r'^\s*[*\-]\s+'), '• ')
          .replaceFirst(RegExp(r'^\s*#{1,6}\s+'), '');
      var pos = 0;
      for (final m in bold.allMatches(line)) {
        if (m.start > pos) spans.add(TextSpan(text: line.substring(pos, m.start)));
        spans.add(TextSpan(
            text: m.group(1), style: const TextStyle(fontWeight: FontWeight.bold)));
        pos = m.end;
      }
      var rest = line.substring(pos).replaceAll('**', '');
      if (RegExp(r'^\s*#{1,6}\s').hasMatch(lines[i]) && pos == 0) {
        spans.add(TextSpan(
            text: rest, style: const TextStyle(fontWeight: FontWeight.bold)));
      } else {
        spans.add(TextSpan(text: rest));
      }
      if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
    }
    return TextSpan(children: spans);
  }

  Future<void> _alsIdee(String antwort) async {
    final erste = antwort.split('\n').map((z) => z.replaceAll(RegExp(r'^[\s\-*0-9.)#]+|\*\*'), '').trim()).firstWhere((z) => z.isNotEmpty, orElse: () => 'Idee');
    final titel = TextEditingController(text: erste.length > 60 ? '${erste.substring(0, 60)}…' : erste);
    final notizen = TextEditingController(text: antwort);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Neue Idee'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: titel, autofocus: true, decoration: const InputDecoration(labelText: 'Titel')),
            const SizedBox(height: 12),
            TextField(controller: notizen, minLines: 4, maxLines: 10, decoration: const InputDecoration(labelText: 'Notizen')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Anlegen')),
        ],
      ),
    );
    if (ok != true || titel.text.trim().isEmpty) return;
    try {
      await SupabaseService.saveContentPlan(ContentPlanItem(titel: titel.text.trim(), notizen: notizen.text.trim()));
      _snack('Im Content-Planer unter „Idee“ angelegt.');
    } catch (e) {
      _snack('Anlegen fehlgeschlagen: $e');
    }
  }

  void _toEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
        }
      });

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    final history = List<Map<String, String>>.of(_msgs);
    setState(() {
      _msgs.add({'role': 'user', 'content': text});
      _sending = true;
      _ctrl.clear();
    });
    _toEnd();
    try {
      if (_chatId == null) {
        final title = text.length > 40 ? '${text.substring(0, 40)}…' : text;
        _chatId = await SupabaseService.createChat(title);
      }
      final chatId = _chatId!;
      await SupabaseService.addChatMessage(chatId, 'user', text);
      final z = Betrieb.lokal ? await Zugang.laden() : Zugang();
      final daten = await ladeKiKontext(
          // online begrenzt der Server die Anfrage, dort läuft Groq
          maxZeichen: Betrieb.lokal ? KiAnbieter.von(z.kiAnbieter).kontextZeichen : 12000,
          geschaeft: _geschaeft);
      final reply = await EdgeApi.askAssistant(text, _insights, daten: daten, history: history);
      if (mounted) setState(() => _msgs.add({'role': 'assistant', 'content': reply}));
      await SupabaseService.addChatMessage(chatId, 'assistant', reply);
      _loadChats();
    } catch (e) {
      if (mounted) {
        setState(() => _msgs.add({'role': 'assistant', 'content': 'Fehler: ${e.toString().replaceFirst('Exception: ', '')}'}));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
      _toEnd();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('KI-Assistent'),
        actions: [
          IconButton(
            tooltip: 'Neuer Chat',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _newChat,
          ),
          Builder(
            builder: (ctx) => IconButton(
              tooltip: 'Frühere Chats',
              icon: const Icon(Icons.history),
              onPressed: () {
                _loadChats();
                Scaffold.of(ctx).openEndDrawer();
              },
            ),
          ),
        ],
      ),
      endDrawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Frühere Chats',
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              Expanded(
                child: _chats.isEmpty
                    ? const Center(child: Text('Noch keine Chats'))
                    : ListView.builder(
                        itemCount: _chats.length,
                        itemBuilder: (ctx, i) {
                          final c = _chats[i];
                          final id = c['id'] as String;
                          return ListTile(
                            selected: id == _chatId,
                            title: Text(c['titel'] as String,
                                maxLines: 2, overflow: TextOverflow.ellipsis),
                            onTap: () {
                              Navigator.pop(ctx);
                              _openChat(id);
                            },
                            trailing: PopupMenuButton<String>(
                              tooltip: 'Mehr',
                              onSelected: (v) async {
                                if (v == 'rename') await _renameChat(id, c['titel'] as String);
                                if (v == 'del' &&
                                    await confirmDelete(context, 'Chat löschen?',
                                        hint: 'Alle Nachrichten dieses Chats werden gelöscht.')) {
                                  await _deleteChat(id);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'rename', child: Text('Umbenennen')),
                                PopupMenuItem(value: 'del', child: Text('Löschen')),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: scheme.surfaceContainerLow,
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(_kopfzeile, style: Theme.of(context).textTheme.bodySmall),
                FilterChip(
                  label: const Text('Termine, Projekte und Finanzen mitgeben'),
                  selected: _geschaeft,
                  onSelected: _setzeGeschaeft,
                ),
                if (Betrieb.lokal)
                  TextButton(
                    onPressed: () => Navigator.pushNamed(context, '/profil').then((_) async {
                      final z = await Zugang.laden();
                      if (mounted) setState(() => _zugang = z);
                    }),
                    child: const Text('KI wählen'),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _msgs.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final v in _vorschlaege)
                            ActionChip(
                              label: Text(v),
                              onPressed: () {
                                _ctrl.text = v;
                                _send();
                              },
                            ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    itemCount: _msgs.length + (_sending ? 1 : 0),
                    itemBuilder: (ctx, i) {
                      if (i == _msgs.length) {
                        return const Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2)),
                          ),
                        );
                      }
                      final m = _msgs[i];
                      final me = m['role'] == 'user';
                      return Align(
                        alignment: me ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(
                              maxWidth: MediaQuery.of(context).size.width * .8 > 560
                                  ? 560
                                  : MediaQuery.of(context).size.width * .8),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: me ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: me || (m['content'] ?? '').startsWith('Fehler: ')
                              ? SelectableText.rich(_md(m['content'] ?? ''))
                              : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                                  SelectableText.rich(_md(m['content'] ?? '')),
                                  TextButton.icon(
                                    icon: const Icon(Icons.event_note_outlined, size: 16),
                                    label: const Text('Als Idee in den Content-Planer'),
                                    onPressed: () => _alsIdee(m['content']!),
                                  ),
                                ]),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Nachricht…',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                      onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
