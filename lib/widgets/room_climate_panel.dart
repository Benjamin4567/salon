import 'package:flutter/material.dart';

import '../theme.dart';
import 'chrome.dart';

/// Carte température / humidité salon (tendance + courbe 24 h).
class RoomClimatePanel extends StatelessWidget {
  const RoomClimatePanel({
    super.key,
    this.temp,
    this.humidity,
    this.error,
    this.updatedAt,
    this.trend = 0,
    this.sparkline = const [],
    this.dayMin,
    this.dayMax,
    this.batteryState,
    this.batteryPercent,
    this.batteryAlert,
  });

  final double? temp;
  final double? humidity;
  final String? error;
  final DateTime? updatedAt;
  final int trend; // -1 / 0 / 1
  final List<double> sparkline;
  final double? dayMin;
  final double? dayMax;
  final String? batteryState;
  final int? batteryPercent;
  final String? batteryAlert;

  bool get _stale => error != null && error!.isNotEmpty;
  bool get _lowBattery {
    if (batteryAlert != null && batteryAlert!.isNotEmpty) return true;
    final s = (batteryState ?? '').toLowerCase();
    if (s == 'low' || s.contains('low')) return true;
    return batteryPercent != null && batteryPercent! <= 20;
  }

  @override
  Widget build(BuildContext context) {
    final ago = _ago;
    final shortErr = _shortError(error);
    final showSpark = !_stale && sparkline.length >= 2;
    final hasRange = dayMin != null && dayMax != null;

    return GlassCard(
      glow: true,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      child: temp == null && error == null
          ? const Center(
              child: Text(
                'Salon…',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.muted,
                ),
              ),
            )
          : Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        (_lowBattery ? SalonTheme.danger : SalonTheme.sand)
                            .withValues(alpha: 0.2),
                        SalonTheme.sand.withValues(alpha: 0.02),
                      ],
                    ),
                    border: Border.all(
                      color: (_lowBattery
                              ? SalonTheme.danger
                              : SalonTheme.sand)
                          .withValues(alpha: 0.28),
                    ),
                  ),
                  child: Icon(
                    _lowBattery
                        ? Icons.battery_alert_rounded
                        : Icons.thermostat_rounded,
                    size: 26,
                    color: _lowBattery
                        ? SalonTheme.danger
                        : SalonTheme.sand,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: SectionLabel('Salon')),
                          if (_lowBattery)
                            Text(
                              batteryPercent != null
                                  ? 'Piles $batteryPercent%'
                                  : 'Piles faibles',
                              style: const TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.4,
                                color: SalonTheme.danger,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      if (temp != null)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${temp!.toStringAsFixed(1)}°',
                              style: const TextStyle(
                                fontFamily: SalonTheme.displayFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                fontSize: 32,
                                fontWeight: FontWeight.w300,
                                letterSpacing: -1.0,
                                color: SalonTheme.text,
                                height: 1,
                              ),
                            ),
                            if (!_stale) ...[
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Icon(
                                  trend > 0
                                      ? Icons.trending_up
                                      : (trend < 0
                                          ? Icons.trending_down
                                          : Icons.trending_flat),
                                  size: 18,
                                  color: trend > 0
                                      ? SalonTheme.danger
                                      : (trend < 0
                                          ? SalonTheme.on
                                          : SalonTheme.muted),
                                ),
                              ),
                            ],
                            if (ago != null) ...[
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  ago,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: _stale
                                        ? SalonTheme.sandDim
                                        : SalonTheme.muted,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        )
                      else
                        Text(
                          shortErr ?? '—',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: SalonTheme.uiFont,
                            fontSize: 13,
                            height: 1.2,
                            color: error != null
                                ? SalonTheme.danger
                                : SalonTheme.muted,
                          ),
                        ),
                      if (temp != null && (shortErr != null || hasRange)) ...[
                        const SizedBox(height: 2),
                        Text(
                          shortErr ??
                              'Aujourd’hui ${dayMin!.toStringAsFixed(1)}° – ${dayMax!.toStringAsFixed(1)}°',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: SalonTheme.uiFont,
                            fontSize: 11,
                            height: 1.1,
                            color: shortErr != null
                                ? SalonTheme.sandDim
                                : SalonTheme.muted,
                          ),
                        ),
                      ],
                      if (showSpark) ...[
                        const SizedBox(height: 6),
                        SizedBox(
                          height: 22,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _SparkPainter(sparkline),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (humidity != null)
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'HUMIDITÉ',
                        style: TextStyle(
                          fontFamily: SalonTheme.uiFont,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 1.6,
                          color: SalonTheme.sandDim,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${humidity!.round()}%',
                        style: const TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          fontSize: 26,
                          fontWeight: FontWeight.w300,
                          color: SalonTheme.sand,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
    );
  }

  String? get _ago {
    final t = updatedAt;
    if (t == null) return null;
    final m = DateTime.now().difference(t).inMinutes;
    if (m < 2) return 'à l’instant';
    if (m < 60) return 'il y a $m min';
    final h = m ~/ 60;
    if (h < 48) return 'il y a $h h';
    final d = h ~/ 24;
    return d == 1 ? 'il y a 1 j' : 'il y a $d j';
  }

  static String? _shortError(String? error) {
    if (error == null || error.isEmpty) return null;
    final lower = error.toLowerCase();
    if (lower.contains('endormi') || lower.contains('périm')) {
      return 'Capteur endormi — piles ou Wi‑Fi';
    }
    if (lower.contains('unable to find') ||
        lower.contains('introuvable') ||
        lower.contains('network') ||
        lower.contains('hors ligne') ||
        lower.contains('smart life')) {
      return 'Capteur hors ligne — vérifie le Wi‑Fi';
    }
    if (lower.contains('clé locale')) return 'Clé LAN manquante (réglages)';
    if (lower.contains('timeout')) return 'Timeout réseau';
    return error.length > 42 ? '${error.substring(0, 40)}…' : error;
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values);

  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minRaw = values.reduce((a, b) => a < b ? a : b);
    final maxRaw = values.reduce((a, b) => a > b ? a : b);
    final rawSpan = (maxRaw - minRaw).abs() < 0.05 ? 1.0 : (maxRaw - minRaw);
    final pad = rawSpan * 0.10;
    final minV = minRaw - pad;
    final span = rawSpan + pad * 2;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - ((values[i] - minV) / span) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..color = SalonTheme.sand.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter oldDelegate) =>
      oldDelegate.values != values;
}
