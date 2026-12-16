// CSV and PDF exports for the supervisor (decisions D20, D25) and the caregiver's
// referral slip (D29), in the app's chosen language. Never photos, never the
// caregiver's phone number. Child names, isibo and location go in only when the supervisor
// turns on "Include names". The files go to the app's temporary folder and the Android
// share sheet; the app sends nothing itself.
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

String screeningsCsv(List<Screening> items, {bool names = false}) {
  final header = [
    'id',
    'created_at',
    'child_code',
    if (names) ...['child_name', 'isibo', 'location'],
    'age_months',
    'sex',
    'village',
    'health_centre',
    'risk_signs',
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
        if (names) ...[s.childName, s.isibo, s.location],
        s.ageMonths,
        s.sex,
        s.village,
        s.healthCentre,
        s.risks.join(' '),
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

Future<void> shareCsv(List<Screening> items, {bool names = false}) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/hemosight-screenings-${_stamp(DateTime.now())}.csv');
  await f.writeAsString('\uFEFF${screeningsCsv(items, names: names)}'); // BOM: Excel opens it as UTF-8
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(f.path, mimeType: 'text/csv')],
      subject: 'HemoSight screenings',
    ),
  );
}

String _pct(double? v) => v == null ? '-' : '${(v * 100).round()}%';

/// Translates a string key into the report's language (see AppState.t).
typedef Tr = String Function(String key, {Map<String, Object>? args});

// PDF colours: the app's design tokens (lib/core/theme/tokens.dart).
final _ink = PdfColor.fromInt(0xFF0B1B3F);
final _brand = PdfColor.fromInt(0xFF2346E0);
final _deep = PdfColor.fromInt(0xFF0D2785);
final _soft = PdfColor.fromInt(0xFFE9EDFC);
final _bg = PdfColor.fromInt(0xFFF5F6FA);
final _line = PdfColor.fromInt(0xFFE3E7EF);
final _grey = PdfColor.fromInt(0xFF545F78);
final _muted = PdfColor.fromInt(0xFF8A93A8);
final _refer = PdfColor.fromInt(0xFFC62839);
final _referBg = PdfColor.fromInt(0xFFFDECEE);
const _onDark = PdfColor(1, 1, 1, 0.82);

Future<pw.ThemeData> _pdfTheme() async => pw.ThemeData.withFont(
      base: pw.Font.ttf(await rootBundle.load('assets/fonts/Manrope-Regular.ttf')),
      bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Manrope-Bold.ttf')),
    );

Future<pw.MemoryImage> _logo() async => pw.MemoryImage((await rootBundle.load('assets/brand/symbol_white.png')).buffer.asUint8List());

/// Deep-blue band with the logo, "HemoSight", and a title block on the right.
pw.Widget _banner(pw.MemoryImage logo, String title, String sub) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: pw.BoxDecoration(color: _deep, borderRadius: pw.BorderRadius.circular(12)),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.Image(logo, width: 26),
        pw.SizedBox(width: 8),
        pw.Text('HemoSight', style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
        pw.Spacer(),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          pw.Text(title, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
          if (sub.isNotEmpty) pw.Text(sub, style: const pw.TextStyle(fontSize: 8.5, color: _onDark)),
        ]),
      ]),
    );

Future<File> _save(pw.Document doc, String name) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/$name');
  await f.writeAsBytes(await doc.save());
  return f;
}

/// Builds the supervisor report PDF in the language of [tr].
Future<pw.Document> buildReportPdf({
  required Stats stats,
  required String periodLabel,
  required String area,
  required String model,
  required double threshold,
  required Tr tr,
  required String Function(DateTime) date,
  bool names = false,
}) async {
  final logo = await _logo();
  final now = DateTime.now();
  final doc = pw.Document(theme: await _pdfTheme(), title: 'HemoSight ${tr('rep_title')}', author: 'HemoSight');

  pw.Widget section(String title) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
        child: pw.Row(children: [
          pw.Container(width: 3, height: 12, color: _brand),
          pw.SizedBox(width: 6),
          pw.Text(title, style: pw.TextStyle(fontSize: 11.5, fontWeight: pw.FontWeight.bold, color: _ink)),
        ]),
      );

  pw.Widget kpi(String label, String value, {String? sub, bool alert = false}) => pw.Expanded(
        child: pw.Container(
          height: 80,
          margin: const pw.EdgeInsets.all(3),
          padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 8),
          decoration: pw.BoxDecoration(color: alert ? _referBg : _bg, borderRadius: pw.BorderRadius.circular(10)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(value, style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold, color: alert ? _refer : _ink)),
            pw.SizedBox(height: 2),
            pw.Text(label, style: pw.TextStyle(fontSize: 8.5, color: _grey)),
            if (sub != null) pw.Text(sub, style: pw.TextStyle(fontSize: 7.5, color: _muted)),
          ]),
        ),
      );

  pw.Widget cell(String t, {bool head = false, bool right = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: pw.Text(t,
            textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(fontSize: 9, fontWeight: head ? pw.FontWeight.bold : pw.FontWeight.normal, color: head ? _brand : _ink)),
      );

  // Referral rate as a number and a small bar.
  pw.Widget rateCell(double? r) {
    final n = ((r ?? 0) * 100).round().clamp(0, 100);
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: pw.Row(children: [
        pw.SizedBox(width: 30, child: pw.Text(_pct(r), style: pw.TextStyle(fontSize: 9, color: _ink))),
        pw.Expanded(
          child: pw.Container(
            height: 6,
            decoration: pw.BoxDecoration(color: _line, borderRadius: pw.BorderRadius.circular(3)),
            child: n == 0
                ? null
                : pw.Row(children: [
                    pw.Expanded(
                      flex: n,
                      child: pw.Container(decoration: pw.BoxDecoration(color: _brand, borderRadius: pw.BorderRadius.circular(3))),
                    ),
                    if (n < 100) pw.Expanded(flex: 100 - n, child: pw.SizedBox()),
                  ]),
          ),
        ),
      ]),
    );
  }

  pw.Widget groupTable(String title, Map<String, GroupStat> g) {
    if (g.isEmpty) return pw.SizedBox();
    final rows = g.entries.toList();
    // Inseparable: a heading never sits alone at the bottom of a page.
    return pw.Inseparable(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      section(title),
      pw.Table(
        columnWidths: const {0: pw.FlexColumnWidth(3), 1: pw.FixedColumnWidth(84), 2: pw.FixedColumnWidth(84), 3: pw.FlexColumnWidth(3)},
        border: pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: 0.6)),
        children: [
          pw.TableRow(decoration: pw.BoxDecoration(color: _soft), children: [
            cell(tr('rep_group'), head: true),
            cell(tr('screened'), head: true, right: true),
            cell(tr('referred'), head: true, right: true),
            cell(tr('rep_rate'), head: true),
          ]),
          for (final (i, e) in rows.indexed)
            pw.TableRow(decoration: pw.BoxDecoration(color: i.isOdd ? _bg : PdfColors.white), children: [
              cell(e.key),
              cell('${e.value.screened}', right: true),
              cell('${e.value.referred}', right: true),
              rateCell(e.value.rate),
            ]),
        ],
      ),
    ]));
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 28),
      footer: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _line, width: 0.6))),
        child: pw.Row(children: [
          pw.Expanded(
            child: pw.Text(tr(names ? 'rep_foot_names' : 'rep_foot_nonames'),
                style: pw.TextStyle(fontSize: 7.5, color: names ? _refer : _muted)),
          ),
          pw.Text(tr('rep_page', args: {'n': ctx.pageNumber, 's': ctx.pagesCount}), style: pw.TextStyle(fontSize: 7.5, color: _muted)),
        ]),
      ),
      build: (_) => [
        _banner(logo, tr('rep_title'), [area, periodLabel].where((e) => e.isNotEmpty).join('  ·  ')),
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6, left: 4),
          child: pw.Text(tr('rep_generated', args: {'d': '${date(now)} ${_iso(now).substring(11, 16)}'}), style: pw.TextStyle(fontSize: 8, color: _muted)),
        ),
        section(tr('rep_summary')),
        pw.Row(children: [
          kpi(tr('screened'), '${stats.screened}'),
          kpi(tr('referred'), '${stats.referred}'),
          kpi(tr('rep_rate'), _pct(stats.referralRate)),
          kpi(tr('rep_fu_done'), _pct(stats.followUpCompletion)),
        ]),
        pw.Row(children: [
          kpi(tr('rep_confirmed'), _pct(stats.ppv), sub: tr('rep_confirmed_of', args: {'n': stats.testedReferred})),
          kpi(tr('rep_mean_hb'), stats.meanHb == null ? '-' : '${stats.meanHb!.toStringAsFixed(1)} g/dL'),
          kpi(tr('rep_retakes'), _pct(stats.retakeRate)),
          kpi(tr('rep_overdue'), '${stats.overdue}', alert: stats.overdue > 0),
        ]),
        groupTable(tr('rep_by_age'), stats.byAge),
        groupTable(tr('rep_by_sex'), {for (final e in stats.bySex.entries) tr(e.key == 'F' ? 'girl' : 'boy'): e.value}),
        groupTable(tr('rep_by_village'), stats.byVillage),
        groupTable(tr('rep_by_centre'), {for (final e in stats.byCentre.entries) e.key == '-' ? tr('rep_not_recorded') : e.key: e.value}),
        groupTable(tr('rep_signs'), {for (final e in stats.byRisk.entries) tr('r_${e.key}'): e.value}),
        if (names && stats.toFollow.isNotEmpty) ...[
          section(tr('rep_to_follow', args: {'n': stats.toFollow.length})),
          pw.Table(
            border: pw.TableBorder(horizontalInside: pw.BorderSide(color: _line, width: 0.6)),
            columnWidths: const {0: pw.FlexColumnWidth(3), 1: pw.FlexColumnWidth(1.4), 2: pw.FlexColumnWidth(3), 3: pw.FlexColumnWidth(2.6), 4: pw.FlexColumnWidth(2), 5: pw.FlexColumnWidth(2.2)},
            children: [
              pw.TableRow(decoration: pw.BoxDecoration(color: _soft), children: [
                cell(tr('slip_child'), head: true),
                cell(tr('age'), head: true),
                cell(tr('rep_place'), head: true),
                cell(tr('health_centre'), head: true),
                cell(tr('referred'), head: true),
                cell(tr('slip_go_before'), head: true),
              ]),
              for (final (i, s) in stats.toFollow.indexed)
                pw.TableRow(decoration: pw.BoxDecoration(color: i.isOdd ? _bg : PdfColors.white), children: [
                  cell(s.displayName ?? '-'),
                  cell('${s.ageMonths} · ${s.sex}'),
                  cell([s.village, if (s.isibo?.isNotEmpty ?? false) s.isibo!].join(' / ')),
                  cell(s.healthCentre ?? '-'),
                  cell(date(s.createdAt)),
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: pw.Text(date(s.dueBy) + (s.overdue(now) ? ' (${tr('rep_late')})' : ''),
                        style: pw.TextStyle(fontSize: 9, color: s.overdue(now) ? _refer : _ink, fontWeight: s.overdue(now) ? pw.FontWeight.bold : null)),
                  ),
                ]),
            ],
          ),
        ],
        pw.SizedBox(height: 16),
        pw.Text(tr('rep_foot_model', args: {'s': model, 'n': threshold.toStringAsFixed(3)}), style: pw.TextStyle(fontSize: 8, color: _grey)),
      ],
    ),
  );
  return doc;
}

Future<void> sharePdf({
  required Stats stats,
  required String periodLabel,
  required String area,
  required String model,
  required double threshold,
  required Tr tr,
  required String Function(DateTime) date,
  bool names = false,
}) async {
  final doc = await buildReportPdf(
      stats: stats, periodLabel: periodLabel, area: area, model: model, threshold: threshold, tr: tr, date: date, names: names);
  final f = await _save(doc, 'hemosight-report-${_stamp(DateTime.now())}.pdf');
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/pdf')], subject: 'HemoSight ${tr('rep_title')}'));
}

/// One A5 page for the caregiver to take to the health centre, in the language of [tr].
/// Holds the child's name and code, dates, health centre and what to do. Never the
/// photo or the caregiver's phone number.
Future<pw.Document> buildReferralSlipPdf(Screening s, {required Tr tr, required String Function(DateTime) date}) async {
  final logo = await _logo();
  final doc = pw.Document(theme: await _pdfTheme(), title: 'HemoSight ${tr('slip_title')}', author: 'HemoSight');

  pw.Widget field(String label, String value, {bool alert = false}) => pw.Container(
        padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 10),
        decoration: pw.BoxDecoration(color: alert ? _referBg : _bg, borderRadius: pw.BorderRadius.circular(10)),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(label.toUpperCase(), style: pw.TextStyle(fontSize: 7.5, color: alert ? _refer : _grey, letterSpacing: 0.6)),
          pw.SizedBox(height: 3),
          pw.Text(value, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: alert ? _refer : _ink)),
        ]),
      );

  final hasName = s.childName?.isNotEmpty ?? false;
  final details = [
    tr('months_long', args: {'n': s.ageMonths}),
    tr(s.sex == 'F' ? 'girl' : 'boy'),
    s.village,
    if (s.isibo?.isNotEmpty ?? false) s.isibo!,
  ].join('  ·  ');

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(24),
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        _banner(logo, tr('slip_title'), date(s.createdAt)),
        pw.SizedBox(height: 18),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: pw.BoxDecoration(color: _referBg, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Text(tr('slip_reason_text'), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: _refer)),
        ),
        pw.SizedBox(height: 10),
        pw.Text(hasName ? s.childName! : (s.childCode ?? tr('slip_no_code')),
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: _ink)),
        if (hasName && (s.childCode?.isNotEmpty ?? false))
          pw.Text('${tr('slip_code')}: ${s.childCode}', style: pw.TextStyle(fontSize: 11, color: _grey, letterSpacing: 0.5)),
        pw.SizedBox(height: 4),
        pw.Text(details, style: pw.TextStyle(fontSize: 9.5, color: _grey)),
        pw.SizedBox(height: 16),
        pw.Row(children: [
          pw.Expanded(child: field(tr('slip_screened_on'), date(s.createdAt))),
          pw.SizedBox(width: 8),
          pw.Expanded(child: field(tr('slip_go_before'), date(s.dueBy), alert: true)),
        ]),
        if (s.healthCentre?.isNotEmpty ?? false) ...[
          pw.SizedBox(height: 8),
          pw.SizedBox(width: double.infinity, child: field(tr('health_centre'), s.healthCentre!)),
        ],
        pw.SizedBox(height: 16),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(10)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(tr('slip_body'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: _deep, lineSpacing: 2)),
            pw.SizedBox(height: 6),
            pw.Text(tr('slip_bring'), style: pw.TextStyle(fontSize: 10, color: _ink)),
          ]),
        ),
        pw.Spacer(),
        pw.Divider(color: _line, thickness: 0.6),
        pw.Text('${tr('note_screening')} ${tr('slip_no_photo')}', style: pw.TextStyle(fontSize: 8, color: _muted)),
      ]),
    ),
  );
  return doc;
}

Future<void> shareReferralSlip(Screening s, {required Tr tr, required String Function(DateTime) date}) async {
  final doc = await buildReferralSlipPdf(s, tr: tr, date: date);
  final who = (s.childCode?.isNotEmpty ?? false) ? s.childCode!.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '') : 'child';
  final f = await _save(doc, 'hemosight-referral-$who-${_stamp(s.createdAt)}.pdf');
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/pdf')], subject: 'HemoSight ${tr('slip_title')}'));
}
