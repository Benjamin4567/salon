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
    this.onOpen,
  });

  final WeatherSnapshot? weather;
  final String? placeName;
  final String? staleLabel;

  /// Bandeau bas : une seule ligne (météo actuelle + quelques jours).
  final bool compact;

  /// Bloc sous l’agenda : actuel + prévisions 7 jours.
  final bool week;

  /// Clic → page Météo.
  final VoidCallback? onOpen;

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
    // Aujourd’hui en hero ; les jours suivants en liste (style Météo-France).
    // Accueil : uniquement les 4 prochains jours (évite une 5ᵉ ligne coupée).
    final upcoming = data.days.length > 1
        ? data.days.skip(1).take(4).toList()
        : const <WeatherDay>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // —— Jour actuel (grand) ——
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const SectionLabel('Météo'),
                  if (place.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        place.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: SalonTheme.uiFont,
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ],
                  if (staleLabel != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      staleLabel!,
                      style: const TextStyle(
                        color: SalonTheme.danger,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ],
              ),
              const Spacer(flex: 1),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    WeatherLabels.icon(data.code),
                    color: Colors.white.withValues(alpha: 0.95),
                    size: 56,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${data.temperature.round()}°',
                          style: const TextStyle(
                            fontFamily: SalonTheme.displayFont,
                            fontSize: 48,
                            fontWeight: FontWeight.w300,
                            color: Colors.white,
                            height: 0.95,
                            letterSpacing: -1.5,
                          ),
                        ),
                        const SizedBox(height: 2),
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
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.air_rounded,
                              size: 14,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${data.windKmh.round()} km/h',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              '  ·  ${data.minTemp.round()}° / ${data.maxTemp.round()}°',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(flex: 1),
            ],
          ),
        ),
        const Hairline(horizontal: true),
        // —— Autres jours (liste) ——
        Expanded(
          flex: 6,
          child: upcoming.isEmpty
              ? const SizedBox.shrink()
              : ListView.separated(
                  padding: const EdgeInsets.only(top: 6),
                  physics: const BouncingScrollPhysics(),
                  itemCount: upcoming.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    thickness: 1,
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                  itemBuilder: (context, i) {
                    return _ForecastRow(day: upcoming[i], alt: i.isOdd);
                  },
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = weather;
    if (week) {
      return GlassCard(
        onTap: onOpen,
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
        onTap: onOpen,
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
      onTap: onOpen,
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

class _ForecastRow extends StatelessWidget {
  const _ForecastRow({required this.day, this.alt = false});

  final WeatherDay day;
  final bool alt;

  @override
  Widget build(BuildContext context) {
    final label = DateFormat('EEEE', 'fr_FR').format(day.date);
    final cap = label.isEmpty
        ? label
        : '${label[0].toUpperCase()}${label.substring(1)}';

    return ColoredBox(
      color: alt
          ? Colors.white.withValues(alpha: 0.04)
          : Colors.transparent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                cap,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              WeatherLabels.icon(day.code),
              size: 22,
              color: Colors.white.withValues(alpha: 0.9),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 44,
              child: Text(
                '${day.maxTemp.round()}°',
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(
              width: 36,
              child: Text(
                '${day.minTemp.round()}°',
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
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
