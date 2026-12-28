import 'package:flutter/services.dart';

Future<void> exportReport(bool pdf, String content) async {
  await const MethodChannel('shiftmate/report')
      .invokeMethod<void>(pdf ? 'print' : 'csv', content);
}
