import 'package:flutter/material.dart';
import '../widgets/confirm.dart';
import 'package:intl/intl.dart';
import 'package:personal_dashboard/config/betrieb.dart';
import 'package:personal_dashboard/models/insights.dart';
import 'package:personal_dashboard/services/edge_api.dart';
import 'package:personal_dashboard/services/ki_kontext.dart';
import 'package:personal_dashboard/services/supabase_service.dart';

class InstagramView extends StatefulWidget {
  const InstagramView({super.key});

  @override
  State<InstagramView> createState() => _InstagramViewState();
}

class _InstagramViewState extends State<InstagramView> {
  InstagramInsights? _insights;
  bool _loading = true;
  bool _connecting = false;

  @override
  void initState() {
    super.initState();
    _load();
    EdgeApi.instagramAktuell().then((_) {
      if (mounted) _load();
    });
  }

  Future<void> _disconnect() async {
    if (!await confirmDelete(context, 'Instagram-Verbindung trennen?',
        hint: 'Gespeicherte Kennzahlen und der Zugriffs-Token werden gelöscht. '
            'Sie können sich jederzeit neu verbinden.')) {
      return;
    }
    try {
      await SupabaseService.disconnectInstagram();
      if (mounted) setState(() => _insights = null);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Fehler: $e')));
      }
    }
  }

  Future<void> _load() async {
    try {
      final insights = await SupabaseService.getInsights();
      if (!mounted) return;
      setState(() => _insights = insights);
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _connect() async {
    setState(() => _connecting = true);
    try {
      if (Betrieb.lokal) {
        // lokal: mit dem eigenen Token direkt abrufen
        await EdgeApi.instagramSync();
        await _load();
      } else {
        await EdgeApi.startMetaOAuth();
      }
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Instagram'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Aktualisieren',
            onPressed: _load,
          ),
          if (_insights != null)
            IconButton(
              icon: const Icon(Icons.link_off),
              tooltip: 'Verbindung trennen',
              onPressed: _disconnect,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                FilledButton.icon(
                  onPressed: _connecting ? null : _connect,
                  icon: _connecting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.link),
                  label: const Text(Betrieb.lokal ? 'Instagram jetzt abrufen' : 'Meta Konto verbinden'),
                ),
                const SizedBox(height: 8),
                Text(
                  Betrieb.lokal
                      ? 'Ihr Instagram-Token tragen Sie unter Einstellungen, „Zugänge“ ein.'
                      : 'Nach der Verbindung hier aktualisieren.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                ..._inhalt(theme, scheme),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Summen der letzten 30 Tage und Profilangaben, soweit Instagram sie liefert.
  List<Widget> _monat(ThemeData theme, InstagramInsights i, NumberFormat zahl) {
    final monat = i.reachImpressions['monat'] as Map? ?? const {};
    final konto = i.reachImpressions['konto'] as Map? ?? const {};
    Widget zeile(String name, String wert) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(name, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant))),
            const SizedBox(width: 16),
            Flexible(child: Text(wert, textAlign: TextAlign.end)),
          ]),
        );
    return [
      if (monat.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Letzte 30 Tage', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final e in monat.entries) zeile(monatLabels[e.key] ?? '${e.key}', zahl.format(e.value as num)),
      ],
      if (konto.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text('Profil', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (konto['name'] != null) zeile('Name', '${konto['name']}'),
        if (konto['follows_count'] != null) zeile('Gefolgt', zahl.format(konto['follows_count'] as num)),
        if (konto['media_count'] != null) zeile('Beiträge', zahl.format(konto['media_count'] as num)),
        if (konto['website'] != null) zeile('Webseite', '${konto['website']}'),
        if (konto['biography'] != null) zeile('Biografie', '${konto['biography']}'),
      ],
    ];
  }

  List<Widget> _inhalt(ThemeData theme, ColorScheme scheme) {
    if (_loading) {
      return [const Center(child: CircularProgressIndicator())];
    }
    final i = _insights;
    if (i == null) {
      return [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.insights, size: 48, color: scheme.primary),
                const SizedBox(height: 12),
                Text(
                  'Noch keine Instagram-Daten',
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Verbinden Sie Ihr Meta-Konto, um Follower, Reichweite und Interaktionen zu sehen.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
      ];
    }

    final zahl = NumberFormat.decimalPattern('de_DE');
    final stats = [
      (icon: Icons.group_outlined, label: 'Follower', wert: zahl.format(i.followerCount)),
      (icon: Icons.visibility_outlined, label: 'Reichweite', wert: zahl.format(i.reach)),
      (icon: Icons.favorite_outline, label: 'Interaktionen', wert: zahl.format(i.interactions)),
    ];
    final upd = i.updatedAt;
    final aktualisiert =
        upd == null ? 'Noch nie' : DateFormat('dd.MM.yyyy HH:mm').format(upd.toLocal());
    final handle = i.instaUsername?.replaceFirst('@', '');

    return [
      if (handle != null && handle.isNotEmpty)
        Text('@$handle', style: theme.textTheme.titleMedium),
      if (handle != null && handle.isNotEmpty) const SizedBox(height: 12),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          mainAxisExtent: 120,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: stats.length,
        itemBuilder: (context, n) {
          final s = stats[n];
          return Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(s.icon, color: scheme.primary),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(s.wert, style: theme.textTheme.headlineSmall),
                      Text(s.label, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
      const SizedBox(height: 12),
      Text(
        'Zuletzt aktualisiert: $aktualisiert',
        style: theme.textTheme.bodySmall,
      ),
      ..._monat(theme, i, zahl),
      const SizedBox(height: 16),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.query_stats_outlined),
          label: const Text('Alle Beiträge und Auswertungen'),
          onPressed: () => Navigator.pushNamed(context, '/social'),
        ),
      ),
    ];
  }
}
