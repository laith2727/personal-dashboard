import 'dart:js_interop';

import 'package:web/web.dart' as web;

const bool supportsDirectDownload = true;

void downloadText(String filename, String content) {
  final blob = web.Blob(
    [('﻿$content').toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final a = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  a.click();
  web.URL.revokeObjectURL(url);
}
