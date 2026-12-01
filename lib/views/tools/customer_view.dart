import 'package:flutter/material.dart';
import 'package:personal_dashboard/models/customer.dart';
import 'package:personal_dashboard/services/supabase_service.dart';

class CustomerView extends StatefulWidget {
  const CustomerView({super.key});

  @override
  State<CustomerView> createState() => _CustomerViewState();
}

class _CustomerViewState extends State<CustomerView> {
  List<Customer> _customers = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final liste = await SupabaseService.getCustomers();
      if (!mounted) return;
      liste.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      setState(() => _customers = liste);
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
    );
  }

  List<Customer> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _customers;
    return _customers
        .where((c) => [c.name, c.unternehmen, c.instagramHandle]
            .whereType<String>()
            .any((s) => s.toLowerCase().contains(q)))
        .toList();
  }

  Future<void> _openForm([Customer? customer]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _CustomerForm(customer: customer),
    );
    if (saved == true) _load();
  }

  Future<void> _confirmDelete(Customer c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kunde löschen?'),
        content: Text('„${c.name}“ wird dauerhaft entfernt.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Löschen'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await SupabaseService.deleteCustomer(c.id);
      if (!mounted) return;
      setState(() => _customers.removeWhere((x) => x.id == c.id));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kunde gelöscht')),
      );
    } catch (e) {
      _showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kunden')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Neu'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Name, Unternehmen oder Instagram suchen',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(child: _body(scheme)),
        ],
      ),
    );
  }

  Widget _body(ColorScheme scheme) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final list = _filtered;
    return RefreshIndicator(
      onRefresh: _load,
      child: list.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(32),
              children: [
                Text(
                  _customers.isEmpty
                      ? 'Noch keine Kunden. Tippen Sie auf „Neu“, um den ersten anzulegen.'
                      : 'Keine Treffer für „$_query“.',
                  textAlign: TextAlign.center,
                ),
              ],
            )
          : GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 420,
                mainAxisExtent: 120,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: list.length,
              itemBuilder: (context, i) => _tile(list[i], scheme),
            ),
    );
  }

  Widget _tile(Customer c, ColorScheme scheme) {
    final handle = c.instagramHandle?.replaceFirst('@', '');
    final details = [
      c.unternehmen,
      if (handle != null && handle.isNotEmpty) '@$handle',
      c.email,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        onTap: () => _openForm(c),
        leading: CircleAvatar(
          child: Text(c.name.isEmpty ? '?' : c.name[0].toUpperCase()),
        ),
        title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: details.isEmpty
            ? null
            : Text(details, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          tooltip: 'Löschen',
          icon: Icon(Icons.delete_outline, color: scheme.error),
          onPressed: () => _confirmDelete(c),
        ),
      ),
    );
  }
}

String? _opt(TextEditingController c) {
  final t = c.text.trim();
  return t.isEmpty ? null : t;
}

class _CustomerForm extends StatefulWidget {
  const _CustomerForm({this.customer});

  final Customer? customer;

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.customer?.name ?? '');
  late final _company =
      TextEditingController(text: widget.customer?.unternehmen ?? '');
  late final _instagram = TextEditingController(
      text: widget.customer?.instagramHandle?.replaceFirst('@', '') ?? '');
  late final _email = TextEditingController(text: widget.customer?.email ?? '');
  late final _phone = TextEditingController(text: widget.customer?.telefon ?? '');
  late final _notes = TextEditingController(text: widget.customer?.notizen ?? '');
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _company, _instagram, _email, _phone, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final base = widget.customer;
    final customer = Customer(
      id: base?.id ?? '',
      userId: base?.userId ?? SupabaseService.currentUser?.id ?? '',
      name: _name.text.trim(),
      unternehmen: _opt(_company),
      instagramHandle: _opt(_instagram)?.replaceFirst('@', ''),
      email: _opt(_email),
      telefon: _opt(_phone),
      notizen: _opt(_notes),
      createdAt: base?.createdAt ?? DateTime.now(),
    );
    try {
      await SupabaseService.saveCustomer(customer);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler: ${e.toString().replaceFirst('Exception: ', '')}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.customer == null ? 'Neuer Kunde' : 'Kunde bearbeiten',
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name *'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Name ist erforderlich' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _company,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Unternehmen'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _instagram,
                decoration: const InputDecoration(
                  labelText: 'Instagram',
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'E-Mail'),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isNotEmpty && !t.contains('@')) {
                    return 'Ungültige E-Mail-Adresse';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telefon'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'Notizen'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Speichern'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
