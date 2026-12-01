import 'package:flutter/material.dart';

import '../services/supabase_service.dart';

/// Wird nach dem Klick auf den Link in der E-Mail zum Zurücksetzen angezeigt.
class NeuesPasswortView extends StatefulWidget {
  const NeuesPasswortView({super.key, required this.onFertig});

  final VoidCallback onFertig;

  @override
  State<NeuesPasswortView> createState() => _NeuesPasswortViewState();
}

class _NeuesPasswortViewState extends State<NeuesPasswortView> {
  final _formKey = GlobalKey<FormState>();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _loading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _speichern() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await SupabaseService.setNewPassword(_pw.text);
      if (!mounted) return;
      widget.onFertig();
      Navigator.of(context).pushNamedAndRemoveUntil('/dashboard', (_) => false);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ihr neues Passwort ist gespeichert.')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Neues Passwort festlegen',
                            style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _pw,
                          obscureText: _obscure,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: InputDecoration(
                            labelText: 'Neues Passwort',
                            helperText: 'Mindestens 8 Zeichen',
                            suffixIcon: IconButton(
                              tooltip: _obscure ? 'Passwort anzeigen' : 'Passwort verbergen',
                              icon: Icon(_obscure
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined),
                              onPressed: () => setState(() => _obscure = !_obscure),
                            ),
                          ),
                          validator: (v) =>
                              (v ?? '').length < 8 ? 'Mindestens 8 Zeichen' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _pw2,
                          obscureText: _obscure,
                          onFieldSubmitted: (_) => _speichern(),
                          decoration: const InputDecoration(labelText: 'Passwort wiederholen'),
                          validator: (v) => v != _pw.text ? 'Die Passwörter stimmen nicht überein' : null,
                        ),
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: _loading ? null : _speichern,
                          child: _loading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Passwort speichern'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
