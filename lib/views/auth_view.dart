import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:personal_dashboard/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/betrieb.dart';
import '../services/abgleich.dart';
import '../services/google_direkt.dart';
import '../services/zugang.dart';
import 'widgets/version_zeile.dart';
import '../services/konto_sitzung.dart';
import 'widgets/app_laden.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key});

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isLogin = true;
  bool _loading = false;
  bool _obscure = true;
  bool _agree = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final t = value?.trim() ?? '';
    if (t.isEmpty) return 'Bitte E-Mail eingeben';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
      return 'Ungültige E-Mail-Adresse';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    if ((value ?? '').isEmpty) return 'Bitte Passwort eingeben';
    if (!_isLogin && (value ?? '').length < 8) return 'Mindestens 8 Zeichen';
    return null;
  }

  String _fehlertext(Object e) => e.toString().replaceFirst('Exception: ', '');

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_isLogin && !_agree) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Bitte stimmen Sie Datenschutzerklärung und Nutzungsbedingungen zu')));
      return;
    }
    setState(() => _loading = true);
    final email = _email.text.trim();
    final password = _password.text;
    try {
      if (_isLogin) {
        await SupabaseService.signIn(email, password);
      } else {
        await SupabaseService.signUp(email, password);
        if (SupabaseService.currentUser == null) {
          if (!mounted) return;
          setState(() => _isLogin = true);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            duration: Duration(seconds: 8),
            content: Text(
                'Fast geschafft: Wir haben Ihnen eine E-Mail geschickt. Bestätigen Sie den Link darin und melden Sie sich dann an.'),
          ));
          return;
        }
      }
      await KontoSitzung.oeffnen();
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/dashboard');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler: ${_fehlertext(e)}')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Nur, wenn diese Instanz einen Google-Zugang beim Bauen bekommen hat.
  bool get _mitGoogle => Betrieb.konto && Zugang.betreiberGoogle.id.isNotEmpty;

  Future<void> _google() async {
    setState(() => _loading = true);
    try {
      final auth = Supabase.instance.client.auth;
      if (kIsWeb) {
        await auth.signInWithOAuth(OAuthProvider.google, redirectTo: '${Uri.base.origin}${Uri.base.path}');
        return;
      }
      await GoogleDirekt.anmeldenMitKonto((ausweis, zugriff) async {
        await auth.signInWithIdToken(provider: OAuthProvider.google, idToken: ausweis, accessToken: zugriff);
        await KontoSitzung.oeffnen();
      });
      final a = Abgleich.instance;
      if (a.einstellung.art == 'aus' && (await Zugang.laden()).googleAppDaten) {
        await a.speichern(const AbgleichEinstellung(art: 'google'));
      }
      unawaited(a.jetzt());
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed('/dashboard');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Fehler: ${GoogleDirekt.fehlertext(e)}')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _passwortVergessen() async {
    final email = _email.text.trim();
    if (_validateEmail(email) != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Bitte tragen Sie oben Ihre E-Mail-Adresse ein.')));
      return;
    }
    setState(() => _loading = true);
    try {
      await SupabaseService.sendPasswordReset(email, kIsWeb ? '${Uri.base.origin}${Uri.base.path}' : 'https://personaldashboard.duckdns.org/');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        duration: Duration(seconds: 10),
        content: Text('Falls zu dieser Adresse ein Konto besteht, haben wir Ihnen eine E-Mail mit '
            'einem Link zum Zurücksetzen geschickt. Prüfen Sie auch den Spam-Ordner.'),
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Fehler: ${_fehlertext(e)}')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (kIsWeb) ...[const LadenHinweis(), const SizedBox(height: 8)],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.center_focus_strong,
                            size: 48, color: theme.colorScheme.primary),
                        const SizedBox(height: 12),
                        Text(
                          'Personal Dashboard',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Projekte, Kunden und Rechnungen für Foto und Video',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        if (_mitGoogle) ...[
                          FilledButton.icon(
                              onPressed: _loading ? null : _google,
                              icon: const Icon(Icons.login),
                              label: const Text('Mit Google anmelden')),
                          const SizedBox(height: 8),
                          Text('Richtet Konto, Abgleich über Ihr Google Drive, Kalender und Gmail in einem Schritt ein. Mit der Anmeldung akzeptieren Sie die Nutzungsbedingungen und die Datenschutzerklärung unten.',
                              textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 16),
                          Text('oder mit E-Mail und Passwort', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                          const SizedBox(height: 16),
                        ],
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(
                              value: true,
                              label: Text('Anmelden'),
                              icon: Icon(Icons.login),
                            ),
                            ButtonSegment(
                              value: false,
                              label: Text('Registrieren'),
                              icon: Icon(Icons.person_add_alt),
                            ),
                          ],
                          selected: {_isLogin},
                          onSelectionChanged: _loading
                              ? null
                              : (s) => setState(() => _isLogin = s.first),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'E-Mail',
                            prefixIcon: Icon(Icons.mail_outline),
                          ),
                          validator: _validateEmail,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _password,
                          obscureText: _obscure,
                          autofillHints: [
                            _isLogin
                                ? AutofillHints.password
                                : AutofillHints.newPassword,
                          ],
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Passwort',
                            prefixIcon: const Icon(Icons.lock_outline),
                            helperText: _isLogin ? null : 'Mindestens 8 Zeichen',
                            suffixIcon: IconButton(
                              tooltip: _obscure
                                  ? 'Passwort anzeigen'
                                  : 'Passwort verbergen',
                              icon: Icon(_obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: _validatePassword,
                        ),
                        if (!_isLogin)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _agree,
                            onChanged: (v) => setState(() => _agree = v ?? false),
                            title: Wrap(
                              children: [
                                const Text('Ich akzeptiere die '),
                                InkWell(
                                  onTap: () => Navigator.pushNamed(context, '/agb'),
                                  child: Text('Nutzungsbedingungen',
                                      style: TextStyle(
                                          color: theme.colorScheme.primary,
                                          decoration: TextDecoration.underline)),
                                ),
                                const Text(' und die '),
                                InkWell(
                                  onTap: () => Navigator.pushNamed(context, '/datenschutz'),
                                  child: Text('Datenschutzerklärung',
                                      style: TextStyle(
                                          color: theme.colorScheme.primary,
                                          decoration: TextDecoration.underline)),
                                ),
                                const Text('.'),
                              ],
                            ),
                          ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _loading ? null : _submit,
                          child: _loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : Text(_isLogin ? 'Anmelden' : 'Konto erstellen'),
                        ),
                        if (_isLogin)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _loading ? null : _passwortVergessen,
                              child: const Text('Passwort vergessen?'),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          children: [
                            for (final l in const {
                              'Impressum': '/impressum',
                              'Datenschutz': '/datenschutz',
                              'Nutzungsbedingungen': '/agb',
                            }.entries)
                              InkWell(
                                onTap: () => Navigator.pushNamed(context, l.value),
                                child: Text(l.key, style: theme.textTheme.bodySmall),
                              ),
                          ],
                        ),
                        const VersionsZeile(),
                      ],
                    ),
                  ),
                ),
              ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
