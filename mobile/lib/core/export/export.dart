// CSV and PDF exports for the supervisor (decision D20). No names, no photos. The files
// go to the app's temporary folder and the Android share sheet; the app sends nothing itself.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import '../data/stats.dart';

String _stamp(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}-${d.hour.toString().padLeft(2, '0')}${d.minute.toString().padLeft(2, '0')}';

String _iso(DateTime d) => d.toIso8601String().substring(0, 19);

String _csvCell(Object? v) {
  final s = v?.toString() ?? '';
  return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
}

String screeningsCsv(List<Screening> items) {
  const header = [
    'id',
    'created_at',
    'child_code',
    'age_months',
    'sex',
    'village',
    'label',
    'probability',
    'threshold',
    'model_version',
    'retakes',
    'referral_status',
    'hb_g_dl',
    'outcome_at',
  ];
  final b = StringBuffer()..writeln(header.join(','));
  for (final s in items.reversed) {
    b.writeln(
      [
        s.id,
        _iso(s.createdAt),
        s.childCode,
        s.ageMonths,
        s.sex,
        s.village,
        s.label,
        s.probability.toStringAsFixed(4),
        s.threshold.toStringAsFixed(4),
        s.modelVersion,
        s.retakes,
        s.referralStatus,
        s.hb?.toStringAsFixed(1),
        s.outcomeAt == null ? null : _iso(s.outcomeAt!),
      ].map(_csvCell).join(','),
    );
  }
  return b.toString();
}

Future<void> shareCsv(List<Screening> items) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/hemosight-screenings-${_stamp(DateTime.now())}.csv');
  await f.writeAsString(screeningsCsv(items));
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(f.path, mimeType: 'text/csv')],
      subject: 'HemoSight screenings',
    ),
  );
}

String _pct(double? v) => v == null ? '-' : '${(v * 100).round()}%';

Future<void> sharePdf({required Stats stats, required String periodLabel, required String area, required String model, required double threshold}) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/Manrope-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Manrope-Bold.ttf'));
  final ink = PdfColor.fromInt(0xFF0B1B3F), brand = PdfColor.fromInt(0xFF2448E6), grey = PdfColor.fromInt(0xFF5A6478);
  final now = DateTime.now();
  final doc = pw.Document(
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );

  pw.Widget kpi(String label, String value) => pw.Expanded(
    child: pw.Container(
      margin: const pw.EdgeInsets.all(4),
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColor.fromInt(0xFFE3E8F2)),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: ink),
          ),
          pw.Text(label, style: pw.TextStyle(fontSize: 9, color: grey)),
        ],
      ),
    ),
  );

  pw.Widget table(String title, Map<String, GroupStat> g) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(height: 12),
      pw.Text(
        title,
        style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: ink),
      ),
      pw.SizedBox(height: 4),
      pw.TableHelper.fromTextArray(
        headers: ['Group', 'Screened', 'Referred', 'Referral rate'],
        data: [
          for (final e in g.entries) [e.key, '${e.value.screened}', '${e.value.referred}', _pct(e.value.rate)],
        ],
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
        headerDecoration: pw.BoxDecoration(color: ink),
        cellStyle: const pw.TextStyle(fontSize: 9),
        cellAlignments: {1: pw.Alignment.centerRight, 2: pw.Alignment.centerRight, 3: pw.Alignment.centerRight},
      ),
    ],
  );

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (_) => [
        pw.Row(
          children: [
            pw.Text(
              'HemoSight',
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: brand),
            ),
            pw.Spacer(),
            pw.Text('Supervisor report', style: pw.TextStyle(fontSize: 12, color: grey)),
          ],
        ),
        pw.Text('$area  ·  $periodLabel  ·  generated ${_iso(now).replaceAll('T', ' ')}', style: pw.TextStyle(fontSize: 9, color: grey)),
        pw.SizedBox(height: 12),
        pw.Row(
          children: [
            kpi('Screened', '${stats.screened}'),
            kpi('Referred', '${stats.referred}'),
            kpi('Referral rate', _pct(stats.referralRate)),
            kpi('Follow-up done', _pct(stats.followUpCompletion)),
          ],
        ),
        pw.Row(
          children: [
            kpi('Confirmed by blood test (Hb < 11)', '${_pct(stats.ppv)} of ${stats.testedReferred}'),
            kpi('Mean Hb of tested', stats.meanHb == null ? '-' : '${stats.meanHb!.toStringAsFixed(1)} g/dL'),
            kpi('Photo retakes', _pct(stats.retakeRate)),
            kpi('Overdue follow-ups', '${stats.overdue}'),
          ],
        ),
        table('By age group (months)', stats.byAge),
        table('By sex', stats.bySex),
        table('By village', stats.byVillage),
        pw.SizedBox(height: 16),
        pw.Text(
          'Model: $model, referral threshold ${threshold.toStringAsFixed(3)}. Screening aid only; a blood test confirms anemia. '
          'Confirmed share counts referred children with an Hb result; children not referred are not tested, so missed cases are not counted. '
          'This report contains no names and no photos.',
          style: pw.TextStyle(fontSize: 8, color: grey),
        ),
      ],
    ),
  );
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/hemosight-report-${_stamp(now)}.pdf');
  await f.writeAsBytes(await doc.save());
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(f.path, mimeType: 'application/pdf')],
      subject: 'HemoSight supervisor report',
    ),
  );
}
