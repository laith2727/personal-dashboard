import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class _Link {
  const _Link(this.name, this.url, this.icon);

  final String name;
  final String url;
  final IconData icon;
}

class LinksView extends StatelessWidget {
  const LinksView({super.key});

  static const _links = [
    _Link('Google Drive', 'https://drive.google.com', Icons.add_to_drive),
    _Link('Mega', 'https://mega.nz', Icons.cloud_outlined),
    _Link('Proton Drive', 'https://drive.proton.me', Icons.shield_outlined),
    _Link('pCloud', 'https://my.pcloud.com', Icons.cloud_queue),
    _Link('Nextcloud', 'https://nextcloud.com', Icons.dns_outlined),
    _Link('Strato', 'https://www.strato.de/apps/CustomerService', Icons.account_balance_outlined),
    _Link('Webmail', 'https://webmail.strato.de', Icons.mail_outline),
    _Link('Gmail', 'https://mail.google.com', Icons.email_outlined),
    _Link('Outlook', 'https://outlook.live.com', Icons.mark_email_unread_outlined),
    _Link('Instagram', 'https://www.instagram.com', Icons.camera_alt_outlined),
    _Link('YouTube Studio', 'https://studio.youtube.com', Icons.play_circle_outline),
    _Link('Notion', 'https://www.notion.so', Icons.note_alt_outlined),
  ];

  Future<void> _open(BuildContext context, _Link link) async {
    final messenger = ScaffoldMessenger.of(context);
    final fehler = SnackBar(content: Text('${link.name} konnte nicht geöffnet werden.'));
    try {
      final ok = await launchUrl(
        Uri.parse(link.url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok) messenger.showSnackBar(fehler);
    } catch (_) {
      messenger.showSnackBar(fehler);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Links')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              mainAxisExtent: 120,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _links.length,
            itemBuilder: (context, i) {
              final link = _links[i];
              return Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _open(context, link),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(link.icon, size: 32, color: scheme.primary),
                        const SizedBox(height: 8),
                        Text(
                          link.name,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
