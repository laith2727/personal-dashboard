import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import 'csv_download_stub.dart'
    if (dart.library.js_interop) 'csv_download_web.dart' as dl;

class FileExport {
  FileExport._();

  /// Speichert eine Textdatei: im Browser als Download, in der App über den „Speichern unter“-Dialog.
  /// Gibt false zurück, wenn der Nutzer abbricht.
  static Future<bool> text(String filename, String content) async {
    if (dl.supportsDirectDownload) {
      dl.downloadText(filename, content);
      return true;
    }
    final pfad = await FilePicker.platform.saveFile(fileName: filename, bytes: utf8.encode(content));
    return pfad != null;
  }
}
