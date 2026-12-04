import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'climate_history_store.dart';

class DayClimateStats {
  const DayClimateStats({
    required this.day,
    required this.min,
    required this.max,
    required this.avg,
    required this.samples,
    this.avgHumidity,
  });

  final DateTime day;
  final double min;
  final double max;
  final double avg;
  final int samples;
  final double? avgHumidity;

  Map<String, dynamic> toJson() => {
        'day': DateFormat('yyyy-MM-dd').format(day),
        'min': double.parse(min.toStringAsFixed(2)),
        'max': double.parse(max.toStringAsFixed(2)),
        'avg': double.parse(avg.toStringAsFixed(2)),
        'samples': samples,
        if (avgHumidity != null)
          'avgHumidity': double.parse(avgHumidity!.toStringAsFixed(1)),
      };
}

class HeatingWeekReport {
  const HeatingWeekReport({
    required this.generatedAt,
    required this.from,
    required this.to,
    required this.days,
    required this.overallMin,
    required this.overallMax,
    required this.overallAvg,
    required this.sampleCount,
  });

  final DateTime generatedAt;
  final DateTime from;
  final DateTime to;
  final List<DayClimateStats> days;
  final double? overallMin;
  final double? overallMax;
  final double? overallAvg;
  final int sampleCount;

  Map<String, dynamic> toJson() => {
        'generatedAt': generatedAt.toUtc().toIso8601String(),
        'from': DateFormat('yyyy-MM-dd').format(from),
        'to': DateFormat('yyyy-MM-dd').format(to),
        'sampleCount': sampleCount,
        'overallMin': overallMin == null
            ? null
            : double.parse(overallMin!.toStringAsFixed(2)),
        'overallMax': overallMax == null
            ? null
            : double.parse(overallMax!.toStringAsFixed(2)),
        'overallAvg': overallAvg == null
            ? null
            : double.parse(overallAvg!.toStringAsFixed(2)),
        'days': days.map((d) => d.toJson()).toList(),
        'pdfUrl': '/api/reports/heating/week',
      };
}

class HeatingReportService {
  HeatingReportService._();

  static const reportsDir = '/var/lib/salon/reports';
  static const _pyScript = '/opt/salon/heating_report.py';

  static const _ink = PdfColor.fromInt(0xFF0A0E16);
  static const _panel = PdfColor.fromInt(0xFF121A28);
  static const _line = PdfColor.fromInt(0xFF2A3444);
  static const _sand = PdfColor.fromInt(0xFFE4C39A);
  static const _sandDim = PdfColor.fromInt(0xFFB08962);
  static const _text = PdfColor.fromInt(0xFFF2F5FA);
  static const _muted = PdfColor.fromInt(0xFF9AA8BA);
  static const _accent = PdfColor.fromInt(0xFF6EA8FF);
  static const _ok = PdfColor.fromInt(0xFF8FCF9A);

  static Future<HeatingWeekReport> buildSummary({
    Duration lookback = const Duration(days: 7),
  }) async {
    final store = ClimateHistoryStore();
    await store.reloadFromDisk();
    final now = DateTime.now();
    final fromDay = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: lookback.inDays - 1));
    final samples = store.samplesSince(lookback);

    final byDay = <String, List<ClimateSample>>{};
    for (final s in samples) {
      final key = DateFormat('yyyy-MM-dd').format(s.at);
      byDay.putIfAbsent(key, () => []).add(s);
    }

    final days = <DayClimateStats>[];
    for (var i = 0; i < lookback.inDays; i++) {
      final day = fromDay.add(Duration(days: i));
      final key = DateFormat('yyyy-MM-dd').format(day);
      final list = byDay[key] ?? const <ClimateSample>[];
      if (list.isEmpty) {
        days.add(DayClimateStats(
          day: day, min: 0, max: 0, avg: 0, samples: 0,
        ));
        continue;
      }
      var minT = list.first.temp;
      var maxT = list.first.temp;
      var sum = 0.0;
      var humSum = 0.0;
      var humN = 0;
      for (final s in list) {
        minT = math.min(minT, s.temp);
        maxT = math.max(maxT, s.temp);
        sum += s.temp;
        if (s.humidity != null) {
          humSum += s.humidity!;
          humN++;
        }
      }
      days.add(DayClimateStats(
        day: day,
        min: minT,
        max: maxT,
        avg: sum / list.length,
        samples: list.length,
        avgHumidity: humN == 0 ? null : humSum / humN,
      ));
    }

    final withData = days.where((d) => d.samples > 0).toList();
    double? oMin;
    double? oMax;
    double? oAvg;
    if (withData.isNotEmpty) {
      oMin = withData.map((d) => d.min).reduce(math.min);
      oMax = withData.map((d) => d.max).reduce(math.max);
      oAvg = withData.map((d) => d.avg).reduce((a, b) => a + b) /
          withData.length;
    }

    return HeatingWeekReport(
      generatedAt: now,
      from: fromDay,
      to: DateTime(now.year, now.month, now.day),
      days: days,
      overallMin: oMin,
      overallMax: oMax,
      overallAvg: oAvg,
      sampleCount: samples.length,
    );
  }

  static Future<Map<String, dynamic>> _payloadForPython(
    HeatingWeekReport summary,
  ) async {
    final store = ClimateHistoryStore();
    await store.reloadFromDisk();
    final last24 = store.samplesSince(const Duration(hours: 24));
    return {
      ...summary.toJson(),
      'hours24': [
        for (final s in last24)
          {
            'at': s.at.toIso8601String(),
            'temp': s.temp,
            if (s.humidity != null) 'humidity': s.humidity,
          },
      ],
    };
  }

  /// Préfère matplotlib sur le Pi ; sinon PDF Dart.
  static Future<Uint8List> buildPdfBytes({
    Duration lookback = const Duration(days: 7),
  }) async {
    final summary = await buildSummary(lookback: lookback);
    final py = await _tryPythonPdf(summary);
    if (py != null) return py;
    return _buildDartPdf(summary);
  }

  static Future<Uint8List?> _tryPythonPdf(HeatingWeekReport summary) async {
    try {
      final script = File(_pyScript);
      if (!await script.exists()) return null;
      final dir = Directory(reportsDir);
      if (!await dir.exists()) await dir.create(recursive: true);
      final payload = await _payloadForPython(summary);
      final jsonPath = File('$reportsDir/heating-payload.json');
      await jsonPath.writeAsString(jsonEncode(payload), flush: true);
      final outPath = '$reportsDir/heating-week-matplotlib.pdf';
      final r = await Process.run(
        'python3',
        [script.path, '--history', jsonPath.path, '--out', outPath],
        workingDirectory: '/opt/salon',
      );
      if (r.exitCode != 0) {
        stderr.writeln('heating_report.py: ${r.stderr}');
        return null;
      }
      final out = File(outPath);
      if (!await out.exists()) return null;
      return await out.readAsBytes();
    } catch (e) {
      stderr.writeln('heating_report.py fallback: $e');
      return null;
    }
  }

  static String _temp(double? v) =>
      v == null ? '—' : '${v.toStringAsFixed(1)} °C';

  static Future<Uint8List> _buildDartPdf(HeatingWeekReport summary) async {
    final store = ClimateHistoryStore();
    await store.reloadFromDisk();
    final last24 = store.samplesSince(const Duration(hours: 24));

    final doc = pw.Document(
      title: 'Rapport chauffage — Salon',
      author: 'Salon Benjamin',
    );
    final dfDay = DateFormat('EEEE d MMMM', 'fr_FR');
    final dfShort = DateFormat('d MMM', 'fr_FR');
    final dfStamp = DateFormat("d MMMM yyyy 'à' HH:mm", 'fr_FR');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(36, 36, 36, 40),
        header: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 16),
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.8)),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('SALON',
                        style: pw.TextStyle(
                            color: _sand,
                            fontSize: 10,
                            letterSpacing: 3,
                            fontWeight: pw.FontWeight.bold)),
                    pw.Text('Rapport chauffage',
                        style: pw.TextStyle(
                            color: _ink,
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ),
              pw.Text(
                '${dfShort.format(summary.from)} → ${dfShort.format(summary.to)}',
                style: const pw.TextStyle(color: _sandDim, fontSize: 10),
              ),
            ],
          ),
        ),
        footer: (context) => pw.Text(
          'Généré le ${dfStamp.format(summary.generatedAt)} · Sonde salon · p. ${context.pageNumber}/${context.pagesCount}',
          style: const pw.TextStyle(color: _muted, fontSize: 8),
        ),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: _ink,
              borderRadius: pw.BorderRadius.circular(14),
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Text(
                    'Température de la salon — 7 jours + courbe 24 h',
                    style: pw.TextStyle(
                        color: _text,
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold),
                  ),
                ),
                pw.Text(
                  summary.overallAvg == null
                      ? '—'
                      : '${summary.overallAvg!.toStringAsFixed(1)} °C moy.',
                  style: pw.TextStyle(
                      color: _sand,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Row(children: [
            pw.Expanded(child: _kpi('Minimum', _temp(summary.overallMin), _accent)),
            pw.SizedBox(width: 8),
            pw.Expanded(child: _kpi('Maximum', _temp(summary.overallMax), _sand)),
            pw.SizedBox(width: 8),
            pw.Expanded(child: _kpi('Moyenne', _temp(summary.overallAvg), _ok)),
            pw.SizedBox(width: 8),
            pw.Expanded(
                child: _kpi('Mesures', '${summary.sampleCount}', _sandDim)),
          ]),
          pw.SizedBox(height: 18),
          pw.Text('Profil horaire 24 h (moyenne par heure)',
              style: pw.TextStyle(
                  fontSize: 12, fontWeight: pw.FontWeight.bold, color: _ink)),
          pw.SizedBox(height: 8),
          _hourlyBars(last24),
          pw.SizedBox(height: 6),
          pw.Text(
            'Pour la courbe complète avec heures précises, matplotlib est utilisé '
            'sur le Pi (install-heating-report.sh).',
            style: const pw.TextStyle(color: _muted, fontSize: 8),
          ),
          pw.SizedBox(height: 18),
          pw.Text('Détail par jour',
              style: pw.TextStyle(
                  fontSize: 12, fontWeight: pw.FontWeight.bold, color: _ink)),
          pw.SizedBox(height: 8),
          ...summary.days.map((d) => _dayRow(d, dfDay)),
        ],
      ),
    );
    return Uint8List.fromList(await doc.save());
  }

  static pw.Widget _hourlyBars(List<ClimateSample> samples) {
    if (samples.length < 2) {
      return pw.Container(
        height: 120,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          color: _ink,
          borderRadius: pw.BorderRadius.circular(12),
        ),
        child: pw.Text('Pas assez de mesures',
            style: const pw.TextStyle(color: _muted, fontSize: 10)),
      );
    }
    final buckets = <int, List<double>>{};
    for (final s in samples) {
      buckets.putIfAbsent(s.at.hour, () => []).add(s.temp);
    }
    final hours = List<int>.generate(24, (i) => i);
    final avgs = [
      for (final h in hours)
        buckets[h] == null || buckets[h]!.isEmpty
            ? null
            : buckets[h]!.reduce((a, b) => a + b) / buckets[h]!.length,
    ];
    final present = avgs.whereType<double>().toList();
    if (present.isEmpty) {
      return pw.SizedBox(height: 40);
    }
    var minT = present.reduce(math.min);
    var maxT = present.reduce(math.max);
    final pad = math.max(0.3, (maxT - minT) * 0.2);
    minT -= pad;
    maxT += pad;
    final span = maxT - minT;

    return pw.Container(
      height: 140,
      padding: const pw.EdgeInsets.fromLTRB(10, 12, 10, 8),
      decoration: pw.BoxDecoration(
        color: _ink,
        borderRadius: pw.BorderRadius.circular(12),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < 24; i++) ...[
            if (i > 0) pw.SizedBox(width: 2),
            pw.Expanded(
              child: pw.Column(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Container(
                    height: avgs[i] == null
                        ? 4
                        : (8 + ((avgs[i]! - minT) / span) * 90),
                    decoration: pw.BoxDecoration(
                      color: avgs[i] == null ? _line : _sand,
                      borderRadius: pw.BorderRadius.circular(3),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    i % 3 == 0 ? i.toString().padLeft(2, '0') : '',
                    style: const pw.TextStyle(color: _muted, fontSize: 6),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _kpi(String label, String value, PdfColor accent) {
    return pw.Container(
      padding: const pw.EdgeInsets.fromLTRB(10, 10, 10, 12),
      decoration: pw.BoxDecoration(
        color: _panel,
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: _line),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 16,
            height: 2.5,
            color: accent,
          ),
          pw.SizedBox(height: 8),
          pw.Text(label.toUpperCase(),
              style: pw.TextStyle(
                  color: _muted,
                  fontSize: 7,
                  letterSpacing: 0.8,
                  fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 3),
          pw.Text(value,
              style: pw.TextStyle(
                  color: _text, fontSize: 14, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  static pw.Widget _dayRow(DayClimateStats d, DateFormat df) {
    final empty = d.samples == 0;
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: pw.BoxDecoration(
        borderRadius: pw.BorderRadius.circular(10),
        border: pw.Border.all(color: const PdfColor.fromInt(0xFFE6E1D8)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            flex: 3,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(df.format(d.day),
                    style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink)),
                pw.Text(empty ? 'Aucune mesure' : '${d.samples} mesures',
                    style: const pw.TextStyle(color: _muted, fontSize: 8)),
              ],
            ),
          ),
          _stat('Min', empty ? '—' : '${d.min.toStringAsFixed(1)}°'),
          _stat('Max', empty ? '—' : '${d.max.toStringAsFixed(1)}°'),
          _stat('Moy.', empty ? '—' : '${d.avg.toStringAsFixed(1)}°'),
          _stat('Hum.',
              d.avgHumidity == null ? '—' : '${d.avgHumidity!.round()} %'),
        ],
      ),
    );
  }

  static pw.Widget _stat(String label, String value) {
    return pw.SizedBox(
      width: 54,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(label, style: const pw.TextStyle(color: _muted, fontSize: 7)),
          pw.Text(value,
              style: pw.TextStyle(
                  color: _ink, fontSize: 10, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  static Future<File> writeCachedPdf() async {
    final bytes = await buildPdfBytes();
    final dir = Directory(reportsDir);
    if (!await dir.exists()) await dir.create(recursive: true);
    final name =
        'heating-week-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf';
    final file = File('$reportsDir/$name');
    await file.writeAsBytes(bytes, flush: true);
    final latest = File('$reportsDir/heating-week-latest.pdf');
    await latest.writeAsBytes(bytes, flush: true);
    return latest;
  }
}
