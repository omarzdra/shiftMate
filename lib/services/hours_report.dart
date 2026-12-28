import 'dart:convert';

import '../models/domain.dart';
import '../widgets/common.dart';
import 'report_output_native.dart'
    if (dart.library.js_interop) 'report_output_web.dart'
    as output;

class HoursReport {
  HoursReport(Workspace workspace, Iterable<WorkLog> selected)
    : business = workspace.businessName {
    final names = {
      for (final member in workspace.members) member.id: member.name,
    };
    for (final log in selected.where(
      (l) =>
          l.businessId == workspace.businessId &&
          l.status == LogStatus.approved,
    )) {
      rows.add([
        names[log.memberId] ?? 'Zaposleni',
        '${dateLabel(log.start)} ${timeLabel(log.start)}',
        '${dateLabel(log.end)} ${timeLabel(log.end)}',
        '${log.breakMinutes}',
        log.hours.toStringAsFixed(2),
        log.hourlyRate.toStringAsFixed(2),
        log.pay.toStringAsFixed(2),
      ]);
      hours += log.hours;
      pay += log.pay;
    }
  }
  final String business;
  static const columns = [
    'Zaposleni',
    'Začetek',
    'Konec',
    'Odmor (min)',
    'Ure',
    'EUR/h',
    'Znesek (EUR)',
  ];
  final rows = <List<String>>[];
  double hours = 0, pay = 0;
  List<String> get total => [
    'Skupaj',
    '',
    '',
    '',
    hours.toStringAsFixed(2),
    '',
    pay.toStringAsFixed(2),
  ];

  String get csv {
    String cell(String value) {
      final safe = RegExp(r'^\s*[=+@-]').hasMatch(value) ? "'$value" : value;
      return '"${safe.replaceAll('"', '""')}"';
    }

    return '\uFEFF${[columns, ...rows, total].map((r) => r.map(cell).join(';')).join('\r\n')}\r\n';
  }

  String get html {
    const escape = HtmlEscape();
    String line(List<String> cells, String tag) =>
        '<tr>${cells.map((v) => "<$tag>${escape.convert(v)}</$tag>").join()}</tr>';
    return '''<!doctype html><html lang="sl"><meta charset="utf-8"><title>Potrjene delovne ure</title>
<style>@page{size:A4 landscape;margin:12mm}body{font:12px sans-serif;color:#17233b}table{width:100%;border-collapse:collapse}
th,td{text-align:left;padding:7px;border-bottom:1px solid #ccc}th{background:#edf1f8}tr{break-inside:avoid}h1{font-size:22px}</style>
<h1>Potrjene delovne ure</h1><p>${escape.convert(business)}</p><table><thead>${line(columns, 'th')}</thead>
<tbody>${rows.map((r) => line(r, 'td')).join()}${line(total, 'th')}</tbody></table><p>Informativni obračun.</p></html>''';
  }

  Future<void> export(bool pdf) => output.exportReport(pdf, pdf ? html : csv);
}
