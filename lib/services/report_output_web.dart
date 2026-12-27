import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

extension type _ReportDocument(JSObject _) implements JSObject {
  external void write(String html);
  external void close();
}

Future<void> exportReport(bool pdf, String content) async {
  if (!pdf) {
    final link = web.HTMLAnchorElement()
      ..href =
          'data:text/csv;charset=utf-8;base64,${base64Encode(utf8.encode(content))}'
      ..download = 'ShiftMate-ure.csv';
    link.click();
    return;
  }
  final tab = web.window.open('', '_blank');
  if (tab == null) throw StateError('Dovoli odpiranje okna za tiskanje.');
  final document = _ReportDocument(tab.document);
  document.write(content);
  document.close();
  tab.focus();
  tab.print();
}
