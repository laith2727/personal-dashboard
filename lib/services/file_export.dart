import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import 'csv_download_stub.dart'
    if (dart.library.js_interop) 'csv_download_web.dart' as dl;

class FileExport {
  FileExport._();

  static Future<void> text(String filename, String content,
      {String mime = 'application/json'}) async {
    if (dl.supportsDirectDownload) {
      dl.downloadText(filename, content);
    } else {
      await Share.shareXFiles([
        XFile.fromData(utf8.encode(content), mimeType: mime, name: filename),
      ], fileNameOverrides: [filename]);
    }
  }
}
