import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/customer.dart';
import '../../services/edge_api.dart';
import '../../services/supabase_service.dart';

class PostfachView extends StatefulWidget {
  const PostfachView({super.key});

  @override
  State<PostfachView> createState() => _PostfachViewState();
}

class _PostfachViewState extends State<PostfachView> {
  List<Customer> _customers = [];
  Customer? _kunde;
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _loadingMails = false;
  String? _error;
  bool _needsReconnect = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final c = await SupabaseService.getCustomers();
      if (!mounted) return;
      setState(() {
        _customers = c.where((x) => (x.email ?? '').trim().isNotEmpty).toList();
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  Future<void> _loadMails() async {
    final k = _kunde;
    if (k == null) return;
    setState(() {
      _loadingMails = true;
      _error = null;
      _needsReconnect = false;
      _messages = [];
    });
    try {
      final m = await EdgeApi.gmailMessages(k.email!.trim());
      if (mounted) setState(() => _messages = m);
    } catch (e) {
      final text = '$e'.replaceFirst('Exception: ', '');
      if (mounted) {
        setState(() {
          _error = text;
          _needsReconnect =
              text.contains('verbinde') || text.contains('nicht verbunden') || text.contains('abgelaufen');
        });
      }
    } finally {
      if (mounted) setState(() => _loadingMails = false);
    }
  }

  String _short(String s, int n) => s.length <= n ? s : '${s.substring(0, n)}…';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Postfach'),
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/mail'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Neue E-Mail'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    DropdownButtonFormField<Customer>(
                      initialValue: _kunde,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Kunde (nur mit E-Mail-Adresse)'),
                      items: _customers
                          .map((c) => DropdownMenuItem(
                              value: c, child: Text('${c.name} (${c.email})')))
                          .toList(),
                      onChanged: (c) {
                        setState(() => _kunde = c);
                        _loadMails();
                      },
                    ),
                    const SizedBox(height: 16),
                    if (_loadingMails)
                      const Center(child: CircularProgressIndicator())
                    else if (_error != null)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_error!),
                              if (_needsReconnect)
                                TextButton(
                                  onPressed: () async {
                                    try {
                                      await EdgeApi.startGoogleOAuth();
                                    } catch (e) {
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('$e')));
                                    }
                                  },
                                  child: const Text('Google verbinden'),
                                ),
                            ],
                          ),
                        ),
                      )
                    else if (_kunde != null && _messages.isEmpty)
                      const Text('Keine E-Mails mit diesem Kunden gefunden.')
                    else if (_kunde == null)
                      const Text('Wählen Sie einen Kunden, um die Korrespondenz zu sehen.'),
                    for (final m in _messages)
                      Card(
                        child: ListTile(
                          onTap: () => launchUrl(
                            Uri.parse(
                                'https://mail.google.com/mail/u/0/#all/${m['threadId']}'),
                            mode: LaunchMode.externalApplication,
                          ),
                          title: Text(
                            (m['subject'] as String?)?.isNotEmpty == true
                                ? m['subject'] as String
                                : '(ohne Betreff)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${_short((m['from'] ?? '').toString(), 40)}\n${_short((m['snippet'] ?? '').toString(), 110)}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: true,
                          trailing: Text(
                            _short((m['date'] ?? '').toString().split(' ').take(4).join(' '), 18),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}
