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
    this.compact = false,
    this.week = false,
  });

  final WeatherSnapshot? weather;
  final String? placeName;
  final String? staleLabel;

  /// Bandeau bas : une seule ligne (météo actuelle + quelques jours).
  final bool compact;

  /// Bloc sous l’agenda : actuel + prévisions 7 jours.
  final bool week;

  Widget _buildCompact(WeatherSnapshot data) {
    final place =
        placeName != null && placeName!.isNotEmpty ? ' · ${placeName!}' : '';
    return Row(
      children: [
        Icon(
          WeatherLabels.icon(data.code),
          color: Colors.white.withValues(alpha: 0.9),
          size: 22,
        ),
        const SizedBox(width: 8),
        Text(
          '${data.temperature.round()}°',
          style: const TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontSize: 28,
            fontWeight: FontWeight.w300,
            color: Colors.white,
            height: 1,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                WeatherLabels.phrase(data.code),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 12,
                ),
              ),
              Text(
                'vent ${data.windKmh.round()} km/h$place',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 10,
                ),
              ),
              if (staleLabel != null)
                Text(
                  staleLabel!,
                  style: const TextStyle(
                    color: SalonTheme.danger,
                    fontSize: 10,
                  ),
                ),
            ],
          ),
        ),
        for (final d in data.days.skip(1).take(4)) ...[
          const SizedBox(width: 10),
          _DayChip(day: d),
        ],
      ],
    );
  }

  Widget _buildWeek(WeatherSnapshot data) {
    final place = (placeName != null && placeName!.isNotEmpty)
        ? placeName!
        : (data.placeName ?? '');
    final days = data.days.take(7).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              WeatherLabels.icon(data.code),
              color: Colors.white.withValues(alpha: 0.9),
              size: 22,
            ),
            const SizedBox(width: 8),
            const SectionLabel('Météo'),
            if (place.isNotEmpty) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  place,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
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
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${data.temperature.round()}°',
              style: const TextStyle(
                fontFamily: SalonTheme.displayFont,
                fontSize: 40,
                fontWeight: FontWeight.w300,
                color: Colors.white,
                height: 1,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    WeatherLabels.phrase(data.code),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'vent ${data.windKmh.round()} km/h'
                    ' · ${data.minTemp.round()}° / ${data.maxTemp.round()}°',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Hairline(horizontal: true),
        const SizedBox(height: 10),
        // Hauteur naturelle — ne pas étirer les colonnes sur toute la carte.
        if (days.isNotEmpty)
          SizedBox(
            height: 108,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _WeekDayCell(
                      day: days[i],
                      emphasize: i == 0,
                    ),
                  ),
                ],
              ],
            ),
          ),
        const Spacer(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = weather;
    if (week) {
      return GlassCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
            : _buildWeek(data),
      );
    }
    if (compact) {
      return GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
            : _buildCompact(data),
      );
    }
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

class _WeekDayCell extends StatelessWidget {
  const _WeekDayCell({required this.day, this.emphasize = false});

  final WeatherDay day;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final label = emphasize
        ? 'Auj.'
        : DateFormat('EEE', 'fr_FR').format(day.date);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: emphasize
            ? SalonTheme.accent.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.04),
        border: emphasize
            ? Border.all(color: SalonTheme.accent.withValues(alpha: 0.3))
            : null,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: emphasize ? SalonTheme.sand : Colors.white.withValues(alpha: 0.5),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
            ),
          ),
          Icon(
            WeatherLabels.icon(day.code),
            size: 22,
            color: Colors.white.withValues(alpha: 0.88),
          ),
          Text(
            '${day.maxTemp.round()}°',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
          Text(
            '${day.minTemp.round()}°',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontSize: 11,
              height: 1.1,
            ),
          ),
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
