import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import 'chrome.dart';

class WeatherPanel extends StatelessWidget {
  const WeatherPanel({
    super.key,
    required this.weather,
    this.placeName,
    this.staleLabel,
  });

  final WeatherSnapshot? weather;
  final String? placeName;
  final String? staleLabel;

  @override
  Widget build(BuildContext context) {
    final data = weather;
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: data == null
          ? const Center(
              child: Text(
                'Météo…',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: SalonTheme.muted,
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(
                      WeatherLabels.icon(data.code),
                      color: Colors.white.withValues(alpha: 0.9),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const SectionLabel('Météo'),
                    const Spacer(),
                    if (staleLabel != null)
                      Text(
                        staleLabel!,
                        style: const TextStyle(
                          color: SalonTheme.danger,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${data.temperature.round()}°',
                      style: const TextStyle(
                        fontFamily: SalonTheme.displayFont,
                        fontSize: 32,
                        fontWeight: FontWeight.w300,
                        color: Colors.white,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            WeatherLabels.phrase(data.code),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'vent ${data.windKmh.round()} km/h'
                            '${placeName != null && placeName!.isNotEmpty ? ' · ${placeName!}' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.45),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (data.days.length > 1) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final d in data.days.skip(1).take(4))
                        _DayChip(day: d),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.day});

  final WeatherDay day;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          DateFormat('EEE', 'fr_FR').format(day.date),
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 10,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 1),
        Icon(
          WeatherLabels.icon(day.code),
          size: 14,
          color: Colors.white.withValues(alpha: 0.8),
        ),
        const SizedBox(height: 1),
        Text(
          '${day.maxTemp.round()}°',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}
