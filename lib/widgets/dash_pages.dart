import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import 'chrome.dart';

enum DashPage {
  home,
  agenda,
  weather,
  music,
  sports,
  nala,
  announce,
  services,
  printer,
}

extension DashPageX on DashPage {
  String get title => switch (this) {
        DashPage.home => 'Accueil',
        DashPage.agenda => 'Agenda',
        DashPage.weather => 'Météo',
        DashPage.music => 'Musique',
        DashPage.sports => 'Sports',
        DashPage.nala => 'Nala',
        DashPage.announce => 'Annonces',
        DashPage.services => 'Services',
        DashPage.printer => 'Imprimante 3D',
      };
}

enum _WeatherChartMode { temperature, precip, wind }

/// Page Météo — style carte Google (actuel + graphe + 8 jours).
class WeatherPage extends StatefulWidget {
  const WeatherPage({
    super.key,
    required this.config,
    this.homeSeed,
    this.homePlaceName,
  });

  final AppConfig config;
  final WeatherSnapshot? homeSeed;
  final String? homePlaceName;

  @override
  State<WeatherPage> createState() => _WeatherPageState();
}

class _WeatherPageState extends State<WeatherPage> {
  final _svc = WeatherService();
  WeatherSnapshot? _home;
  WeatherSnapshot? _lausanne;
  bool _showLausanne = false;
  bool _useFahrenheit = false;
  _WeatherChartMode _chart = _WeatherChartMode.temperature;
  String? _error;
  bool _loading = true;

  String get _homeName {
    final n = widget.homePlaceName?.trim();
    if (n != null && n.isNotEmpty) return n;
    final label = widget.config.homeLabel.trim();
    return label.isEmpty ? 'Bercher' : label;
  }

  WeatherSnapshot? get _active => _showLausanne ? _lausanne : _home;

  @override
  void initState() {
    super.initState();
    _home = widget.homeSeed;
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _svc.fetchPlace(
          latitude: widget.config.latitude,
          longitude: widget.config.longitude,
          timezone: widget.config.timezone,
          placeName: _homeName,
        ),
        _svc.fetchPlace(
          latitude: WeatherService.lausanneLat,
          longitude: WeatherService.lausanneLon,
          timezone: widget.config.timezone,
          placeName: 'Lausanne',
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _home = results[0];
        _lausanne = results[1];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  double _displayTemp(double celsius) =>
      _useFahrenheit ? celsius * 9 / 5 + 32 : celsius;

  String _tempLabel(double celsius, {bool unit = false}) {
    final v = _displayTemp(celsius).round();
    if (!unit) return '$v';
    return _useFahrenheit ? '$v°F' : '$v°';
  }

  /// Points graphe : 1 point / 3 h sur ~24 h.
  List<WeatherHour> _chartHours(WeatherSnapshot w) {
    final raw = w.hours;
    if (raw.isEmpty) return const [];
    final sampled = <WeatherHour>[];
    for (var i = 0; i < raw.length; i += 3) {
      sampled.add(raw[i]);
      if (sampled.length >= 8) break;
    }
    if (sampled.length < 4 && raw.length >= 4) {
      return raw.take(8).toList();
    }
    return sampled;
  }

  @override
  Widget build(BuildContext context) {
    final w = _active;
    final now = DateTime.now();
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _CityChip(
                label: _homeName,
                selected: !_showLausanne,
                onTap: () => setState(() => _showLausanne = false),
              ),
              const SizedBox(width: 8),
              _CityChip(
                label: 'Lausanne',
                selected: _showLausanne,
                onTap: () => setState(() => _showLausanne = true),
              ),
              const Spacer(),
              if (_loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  onPressed: () => unawaited(_load()),
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: SalonTheme.muted,
                    size: 20,
                  ),
                  tooltip: 'Actualiser',
                ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _error!,
                style: const TextStyle(color: SalonTheme.danger, fontSize: 12),
              ),
            ),
          const SizedBox(height: 8),
          if (w == null)
            const Expanded(
              child: Center(
                child: Text('Météo…', style: TextStyle(color: SalonTheme.muted)),
              ),
            )
          else ...[
            _GoogleWeatherHeader(
              weather: w,
              now: now,
              useFahrenheit: _useFahrenheit,
              tempLabel: _tempLabel(w.temperature),
              onToggleUnit: () =>
                  setState(() => _useFahrenheit = !_useFahrenheit),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final mode in _WeatherChartMode.values) ...[
                  if (mode != _WeatherChartMode.values.first)
                    const SizedBox(width: 18),
                  _ChartTab(
                    label: switch (mode) {
                      _WeatherChartMode.temperature => 'Température',
                      _WeatherChartMode.precip => 'Précipitations',
                      _WeatherChartMode.wind => 'Vent',
                    },
                    selected: _chart == mode,
                    onTap: () => setState(() => _chart = mode),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _WeatherHourChart(
                hours: _chartHours(w),
                mode: _chart,
                useFahrenheit: _useFahrenheit,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 96,
              child: Row(
                children: [
                  for (var i = 0; i < w.days.take(8).length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _GoogleDayCell(
                        day: w.days[i],
                        emphasize: i == 0,
                        maxLabel: _tempLabel(w.days[i].maxTemp, unit: true),
                        minLabel: _tempLabel(w.days[i].minTemp, unit: true)
                            .replaceAll(RegExp(r'[°CF]'), ''),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CityChip extends StatelessWidget {
  const _CityChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? Colors.white.withValues(alpha: 0.14)
          : Colors.white.withValues(alpha: 0.05),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : Colors.white.withValues(alpha: 0.55),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _GoogleWeatherHeader extends StatelessWidget {
  const _GoogleWeatherHeader({
    required this.weather,
    required this.now,
    required this.useFahrenheit,
    required this.tempLabel,
    required this.onToggleUnit,
  });

  final WeatherSnapshot weather;
  final DateTime now;
  final bool useFahrenheit;
  final String tempLabel;
  final VoidCallback onToggleUnit;

  @override
  Widget build(BuildContext context) {
    final precip = weather.precipProb?.round() ??
        (weather.hours.isNotEmpty ? weather.hours.first.precipProb.round() : 0);
    final when = DateFormat("EEEE HH:mm", 'fr_FR').format(now);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          WeatherLabels.icon(weather.code),
          size: 56,
          color: Colors.white.withValues(alpha: 0.95),
        ),
        const SizedBox(width: 10),
        Text(
          tempLabel,
          style: const TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontSize: 64,
            fontWeight: FontWeight.w300,
            color: Colors.white,
            height: 0.95,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: useFahrenheit ? onToggleUnit : null,
                    child: Text(
                      '°C',
                      style: TextStyle(
                        color: useFahrenheit
                            ? Colors.white.withValues(alpha: 0.4)
                            : const Color(0xFFF5D76E),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Text(
                    ' | ',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.35),
                      fontSize: 14,
                    ),
                  ),
                  GestureDetector(
                    onTap: useFahrenheit ? null : onToggleUnit,
                    child: Text(
                      '°F',
                      style: TextStyle(
                        color: useFahrenheit
                            ? const Color(0xFFF5D76E)
                            : Colors.white.withValues(alpha: 0.4),
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _StatLine(label: 'Précipitations', value: '$precip%'),
              _StatLine(
                label: 'Humidité',
                value: weather.humidity == null
                    ? '—'
                    : '${weather.humidity!.round()}%',
              ),
              _StatLine(
                label: 'Vent',
                value: '${weather.windKmh.round()} km/h',
              ),
            ],
          ),
        ),
        const Spacer(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Text(
              'Météo',
              style: TextStyle(
                fontFamily: SalonTheme.displayFont,
                fontSize: 28,
                fontWeight: FontWeight.w400,
                color: Colors.white,
              ),
            ),
            Text(
              when,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.55),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              WeatherLabels.phrase(weather.code),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            if ((weather.placeName ?? '').isNotEmpty)
              Text(
                weather.placeName!,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label : ',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 12,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.85),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChartTab extends StatelessWidget {
  const _ChartTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: selected
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.45),
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            height: 2,
            width: label.length * 7.2,
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFF5D76E)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherHourChart extends StatelessWidget {
  const _WeatherHourChart({
    required this.hours,
    required this.mode,
    required this.useFahrenheit,
  });

  final List<WeatherHour> hours;
  final _WeatherChartMode mode;
  final bool useFahrenheit;

  double _value(WeatherHour h) {
    switch (mode) {
      case _WeatherChartMode.temperature:
        final t = h.temperature;
        return useFahrenheit ? t * 9 / 5 + 32 : t;
      case _WeatherChartMode.precip:
        return h.precipProb;
      case _WeatherChartMode.wind:
        return h.windKmh;
    }
  }

  String _label(double v) {
    switch (mode) {
      case _WeatherChartMode.temperature:
        return '${v.round()}';
      case _WeatherChartMode.precip:
        return '${v.round()}%';
      case _WeatherChartMode.wind:
        return '${v.round()}';
    }
  }

  Color get _lineColor => switch (mode) {
        _WeatherChartMode.temperature => const Color(0xFFF5D76E),
        _WeatherChartMode.precip => const Color(0xFF6EA8FF),
        _WeatherChartMode.wind => const Color(0xFF8FCF9A),
      };

  @override
  Widget build(BuildContext context) {
    if (hours.isEmpty) {
      return const Center(
        child: Text('Pas de données horaires',
            style: TextStyle(color: SalonTheme.muted)),
      );
    }
    final values = hours.map(_value).toList();
    return Column(
      children: [
        Expanded(
          child: CustomPaint(
            painter: _HourChartPainter(
              values: values,
              labels: values.map(_label).toList(),
              color: _lineColor,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final h in hours)
              Expanded(
                child: Text(
                  DateFormat('HH:mm').format(h.time),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HourChartPainter extends CustomPainter {
  _HourChartPainter({
    required this.values,
    required this.labels,
    required this.color,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final topPad = 22.0;
    final bottomPad = 6.0;
    final chartH = size.height - topPad - bottomPad;
    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final span = (maxV - minV).abs() < 0.5 ? 1.0 : (maxV - minV);
    final pad = span * 0.25;
    final lo = minV - pad;
    final hi = maxV + pad;
    final range = hi - lo;

    Offset pt(int i) {
      final x = values.length == 1
          ? size.width / 2
          : i * size.width / (values.length - 1);
      final y = topPad + chartH * (1 - ((values[i] - lo) / range));
      return Offset(x, y);
    }

    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }

    final fill = Path.from(path)
      ..lineTo(pt(values.length - 1).dx, size.height - bottomPad)
      ..lineTo(pt(0).dx, size.height - bottomPad)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.35),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final textPainter = TextPainter(textDirection: ui.TextDirection.ltr);
    for (var i = 0; i < values.length; i++) {
      final p = pt(i);
      canvas.drawCircle(p, 3.2, Paint()..color = color);
      textPainter.text = TextSpan(
        text: labels[i],
        style: TextStyle(
          color: Colors.white.withValues(alpha: 0.85),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(p.dx - textPainter.width / 2, p.dy - textPainter.height - 6),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HourChartPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.labels != labels ||
      oldDelegate.color != color;
}

class _GoogleDayCell extends StatelessWidget {
  const _GoogleDayCell({
    required this.day,
    required this.emphasize,
    required this.maxLabel,
    required this.minLabel,
  });

  final WeatherDay day;
  final bool emphasize;
  final String maxLabel;
  final String minLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      decoration: BoxDecoration(
        color: emphasize
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            DateFormat('EEE', 'fr_FR').format(day.date),
            style: TextStyle(
              color: Colors.white.withValues(alpha: emphasize ? 0.9 : 0.5),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Icon(
            WeatherLabels.icon(day.code),
            size: 22,
            color: Colors.white.withValues(alpha: 0.9),
          ),
          const SizedBox(height: 4),
          Text(
            maxLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            minLabel.contains('°') ? minLabel : '$minLabel°',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
