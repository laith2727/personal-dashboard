import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../models/calendar.dart';
import 'csv_download_stub.dart'
    if (dart.library.js_interop) 'csv_download_web.dart' as dl;

class CsvHelper {
  CsvHelper._();

  static String encode(List<CalendarItem> items) {
    final rows = <List<dynamic>>[
      CalendarItem.csvHeader,
      ...items.map((i) => i.toCsvRow()),
    ];
    return const ListToCsvConverter().convert(rows);
  }

  static Future<void> export(List<CalendarItem> items,
      {String filename = 'kalender.csv'}) async {
    final csv = encode(items);
    if (dl.supportsDirectDownload) {
      dl.downloadText(filename, csv);
    } else {
      await Share.shareXFiles([
        XFile.fromData(utf8.encode(csv), mimeType: 'text/csv', name: filename),
      ], fileNameOverrides: [filename]);
    }
  }

  /// Gibt null zurück, wenn der Nutzer abbricht.
  static Future<List<CalendarItem>?> pickAndImport() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );
    final bytes = res?.files.single.bytes;
    if (bytes == null) return null;
    return decode(utf8.decode(bytes, allowMalformed: true));
  }

  static List<CalendarItem> decode(String content) {
    var text = content.replaceFirst('﻿', '');
    final firstLine = text.split('\n').first;
    final delim = ';'.allMatches(firstLine).length >
            ','.allMatches(firstLine).length
        ? ';'
        : ',';
    final rows = CsvToListConverter(
      fieldDelimiter: delim,
      eol: text.contains('\r\n') ? '\r\n' : '\n',
      shouldParseNumbers: false,
    ).convert(text);
    if (rows.isEmpty) return [];
    final hasHeader = rows.first.isNotEmpty &&
        rows.first.first.toString().trim().toLowerCase() == 'id';
    return rows
        .skip(hasHeader ? 1 : 0)
        .where((r) => r.length >= 3 && r.any((c) => c.toString().trim().isNotEmpty))
        .map(CalendarItem.fromCsvRow)
        .toList();
  }
}
