import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/grades_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';
import 'chrome.dart';
import 'grades_sheet.dart';

enum DashPage {
  home,
  agenda,
  notes,
  weather,
  climate,
  music,
  lausanne,
  zigbee,
}

extension DashPageX on DashPage {
  String get title => switch (this) {
        DashPage.home => 'Accueil',
        DashPage.agenda => 'Agenda',
        DashPage.notes => 'Notes',
        DashPage.weather => 'Météo',
        DashPage.climate => 'Climat',
        DashPage.music => 'Musique',
        DashPage.lausanne => 'Lausanne-Sport',
        DashPage.zigbee => 'Zigbee',
      };
}

/// Page Notes OPEI.
class NotesPage extends StatefulWidget {
  const NotesPage({super.key, required this.loader});

  final Future<GradesSnapshot> Function() loader;

  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  late Future<GradesSnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loader();
  }

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      glow: true,
      child: FutureBuilder<GradesSnapshot>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(
              child: CircularProgressIndicator(color: SalonTheme.accent),
            );
          }
          if (snap.hasError || !snap.hasData) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Notes indisponibles',
                    style: TextStyle(color: SalonTheme.danger),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () =>
                        setState(() => _future = widget.loader()),
                    child: const Text('Réessayer'),
                  ),
                ],
              ),
            );
          }
          final data = snap.data!;
          final annual = data.annual;
          final verdict = data.verdict;
          final recent = data.recentGrades.take(10).toList();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: SectionLabel('Notes OPEI')),
                  IconButton(
                    onPressed: () =>
                        setState(() => _future = widget.loader()),
                    icon: const Icon(Icons.refresh, color: SalonTheme.muted),
                  ),
                  TextButton(
                    onPressed: () => showGradesPreview(
                      context,
                      loader: widget.loader,
                    ),
                    child: const Text('Détail'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                data.profile.name.isEmpty
                    ? 'Suivi notes'
                    : 'Salut ${data.profile.name}',
                style: const TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontSize: 28,
                  fontWeight: FontWeight.w300,
                  color: Colors.white,
                ),
              ),
              Text(
                data.profile.metaLine,
                style: const TextStyle(color: SalonTheme.muted, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _StatBox(
                    label: 'Note finale',
                    value: GradesService.formatNote(annual.globale),
                    big: true,
                  ),
                  const SizedBox(width: 10),
                  _StatBox(
                    label: 'Info',
                    value: GradesService.formatNote(annual.competencesInfo),
                  ),
                  const SizedBox(width: 10),
                  _StatBox(
                    label: 'Notes',
                    value: '${data.grades.length}',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                verdict.title,
                style: TextStyle(
                  color: switch (verdict.status) {
                    GradesStatus.ok => SalonTheme.on,
                    GradesStatus.warn => SalonTheme.amberGlow,
                    GradesStatus.bad => SalonTheme.danger,
                    GradesStatus.neutral => SalonTheme.muted,
                  },
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                verdict.message,
                style: const TextStyle(color: SalonTheme.muted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              const SectionLabel('Moyennes par matière'),
              const SizedBox(height: 8),
              SizedBox(
                height: 72,
                child: _subjectAverages(data.grades).isEmpty
                    ? const Text(
                        'Pas encore de matières.',
                        style: TextStyle(color: SalonTheme.muted),
                      )
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _subjectAverages(data.grades).length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final row = _subjectAverages(data.grades)[i];
                          return Container(
                            width: 120,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  row.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: SalonTheme.muted,
                                    fontSize: 11,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  GradesService.formatNote(row.$2),
                                  style: TextStyle(
                                    fontFamily: SalonTheme.displayFont,
                                    fontSize: 22,
                                    color: row.$2 >= 4.5
                                        ? SalonTheme.on
                                        : (row.$2 >= 4
                                            ? SalonTheme.amberGlow
                                            : SalonTheme.danger),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 14),
              const SectionLabel('Dernières notes'),
              const SizedBox(height: 8),
              Expanded(
                child: recent.isEmpty
                    ? const Text(
                        'Aucune note saisie.',
                        style: TextStyle(color: SalonTheme.muted),
                      )
                    : ListView.separated(
                        itemCount: recent.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final g = recent[i];
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        g.subject,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if ((g.date ?? '').isNotEmpty)
                                        Text(
                                          g.date!,
                                          style: const TextStyle(
                                            color: SalonTheme.muted,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Text(
                                  GradesService.formatNote(g.note),
                                  style: TextStyle(
                                    fontFamily: SalonTheme.displayFont,
                                    fontSize: 22,
                                    color: g.note >= 4.5
                                        ? SalonTheme.on
                                        : (g.note >= 4
                                            ? SalonTheme.amberGlow
                                            : SalonTheme.danger),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<(String, double)> _subjectAverages(List<GradeEntry> grades) {
    final map = <String, List<double>>{};
    for (final g in grades) {
      final key = g.subject.trim().isEmpty ? 'Autre' : g.subject.trim();
      map.putIfAbsent(key, () => []).add(g.note);
    }
    final out = map.entries
        .map(
          (e) => (
            e.key,
            e.value.reduce((a, b) => a + b) / e.value.length,
          ),
        )
        .toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));
    return out.take(8).toList();
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({
    required this.label,
    required this.value,
    this.big = false,
  });

  final String label;
  final String value;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontFamily: SalonTheme.displayFont,
                fontSize: big ? 32 : 22,
                fontWeight: FontWeight.w300,
                color: Colors.white,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: SalonTheme.muted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page Météo — Bercher + Lausanne côte à côte.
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
  WeatherSnapshot? _bercher;
  WeatherSnapshot? _lausanne;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bercher = widget.homeSeed;
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final homeName = widget.homePlaceName ??
          (widget.config.homeLabel.trim().isEmpty
              ? 'Bercher'
              : widget.config.homeLabel.trim());
      final results = await Future.wait([
        _svc.fetchPlace(
          latitude: widget.config.latitude,
          longitude: widget.config.longitude,
          timezone: widget.config.timezone,
          placeName: homeName,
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
        _bercher = results[0];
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

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Météo',
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: 26,
                    fontWeight: FontWeight.w300,
                    color: Colors.white,
                  ),
                ),
              ),
              if (_loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                IconButton(
                  onPressed: () => unawaited(_load()),
                  icon: const Icon(Icons.refresh_rounded,
                      color: SalonTheme.muted, size: 20),
                  tooltip: 'Actualiser',
                ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: const TextStyle(color: SalonTheme.danger, fontSize: 12),
              ),
            ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _CityWeatherCard(
                    weather: _bercher,
                    fallbackName: widget.homePlaceName ?? 'Bercher',
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: _CityWeatherCard(
                    weather: _lausanne,
                    fallbackName: 'Lausanne',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CityWeatherCard extends StatelessWidget {
  const _CityWeatherCard({
    required this.weather,
    required this.fallbackName,
  });

  final WeatherSnapshot? weather;
  final String fallbackName;

  Color _moodColor(int code) {
    if (code == 0) return const Color(0xFFFFB347);
    if (code <= 3) return const Color(0xFF8EB6E8);
    if (code <= 48) return const Color(0xFF7A8AA0);
    if (code <= 67 || (code >= 80 && code <= 82)) return const Color(0xFF5B8DEF);
    if (code <= 77) return const Color(0xFFB8D4E8);
    if (code <= 99) return const Color(0xFF9B7BFF);
    return SalonTheme.accent;
  }

  @override
  Widget build(BuildContext context) {
    final w = weather;
    if (w == null) {
      return Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(22),
        ),
        child: const Text('…', style: TextStyle(color: SalonTheme.muted)),
      );
    }
    final rainLabel = WeatherService.rainEndLabel(w);
    final mood = _moodColor(w.code);
    final hours = w.hours.take(8).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  mood.withValues(alpha: 0.32),
                  const Color(0xFF121A28).withValues(alpha: 0.88),
                  Colors.black.withValues(alpha: 0.4),
                ],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              borderRadius: BorderRadius.circular(22),
            ),
          ),
          Positioned(
            right: -24,
            top: -36,
            child: IgnorePointer(
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      mood.withValues(alpha: 0.4),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (w.placeName ?? fallbackName).toUpperCase(),
                        style: TextStyle(
                          fontFamily: SalonTheme.uiFont,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.8,
                          color: Colors.white.withValues(alpha: 0.68),
                        ),
                      ),
                    ),
                    Text(
                      WeatherLabels.clothingTip(w),
                      style: TextStyle(
                        color: mood,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Icon(
                      WeatherLabels.icon(w.code),
                      size: 34,
                      color: Colors.white.withValues(alpha: 0.95),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${w.temperature.round()}°',
                      style: const TextStyle(
                        fontFamily: SalonTheme.displayFont,
                        fontSize: 48,
                        fontWeight: FontWeight.w200,
                        color: Colors.white,
                        height: 0.95,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            WeatherLabels.phrase(w.code),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${w.minTemp.round()}° → ${w.maxTemp.round()}°',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (rainLabel.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: mood.withValues(alpha: 0.45)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.water_drop_rounded, size: 14, color: mood),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            rainLabel,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _WeatherStatChip(
                        icon: Icons.air_rounded,
                        label: 'Vent',
                        value: '${w.windKmh.round()} km/h',
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _WeatherStatChip(
                        icon: Icons.water_rounded,
                        label: 'Humid.',
                        value: w.humidity == null
                            ? '—'
                            : '${w.humidity!.round()}%',
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _WeatherStatChip(
                        icon: Icons.thermostat_rounded,
                        label: 'Amplitude',
                        value:
                            '${(w.maxTemp - w.minTemp).abs().round()}°',
                      ),
                    ),
                  ],
                ),
                if (hours.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'PROCHAINES HEURES',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    flex: 3,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: hours.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, i) {
                        final h = hours[i];
                        final wet = h.precipMm >= 0.1;
                        return Container(
                          width: 52,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: wet
                                  ? mood.withValues(alpha: 0.4)
                                  : Colors.white.withValues(alpha: 0.06),
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                DateFormat('HH').format(h.time),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.55),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Icon(
                                WeatherLabels.icon(h.code),
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${h.temperature.round()}°',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ] else
                  const Spacer(flex: 2),
                if (w.tomorrowCode != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          WeatherLabels.icon(w.tomorrowCode!),
                          color: Colors.white.withValues(alpha: 0.9),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Demain',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                WeatherLabels.phrase(w.tomorrowCode!),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${w.tomorrowMin?.round() ?? '—'}° / '
                          '${w.tomorrowMax?.round() ?? '—'}°',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  '7 JOURS',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 88,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: w.days.take(7).length,
                    separatorBuilder: (_, __) => const SizedBox(width: 5),
                    itemBuilder: (context, i) {
                      final d = w.days[i];
                      final isToday = i == 0;
                      return Container(
                        width: 50,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: isToday
                              ? mood.withValues(alpha: 0.22)
                              : Colors.black.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: isToday
                                ? mood.withValues(alpha: 0.5)
                                : Colors.white.withValues(alpha: 0.06),
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              DateFormat('EEE', 'fr_FR').format(d.date),
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Icon(
                              WeatherLabels.icon(d.code),
                              color: Colors.white,
                              size: 16,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${d.maxTemp.round()}°',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              '${d.minTemp.round()}°',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.45),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherStatChip extends StatelessWidget {
  const _WeatherStatChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.26),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: Colors.white.withValues(alpha: 0.5)),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.45),
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Page climat / tendance salon.
class ClimatePage extends StatefulWidget {
  const ClimatePage({
    super.key,
    required this.temp,
    required this.humidity,
    required this.sparkline,
    this.error,
    this.dayMin,
    this.dayMax,
    this.weekAvg,
    this.trend = 0,
    this.updatedAt,
    this.batteryState,
    this.batteryPercent,
    this.batteryAlert,
    this.onRefresh,
  });

  final double? temp;
  final double? humidity;
  final List<double> sparkline;
  final String? error;
  final double? dayMin;
  final double? dayMax;
  final double? weekAvg;
  final int trend;
  final DateTime? updatedAt;
  final String? batteryState;
  final int? batteryPercent;
  final String? batteryAlert;
  final Future<void> Function()? onRefresh;

  @override
  State<ClimatePage> createState() => _ClimatePageState();
}

class _ClimatePageState extends State<ClimatePage> {
  bool _refreshing = false;

  Future<void> _refresh() async {
    if (widget.onRefresh == null || _refreshing) return;
    setState(() => _refreshing = true);
    try {
      await widget.onRefresh!();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sparkMin = widget.sparkline.isEmpty
        ? null
        : widget.sparkline.reduce((a, b) => a < b ? a : b);
    final sparkMax = widget.sparkline.isEmpty
        ? null
        : widget.sparkline.reduce((a, b) => a > b ? a : b);
    final lowBattery = (widget.batteryAlert ?? '').isNotEmpty ||
        (widget.batteryPercent != null && widget.batteryPercent! <= 20);
    final trendLabel = widget.trend > 0
        ? 'En hausse'
        : (widget.trend < 0 ? 'En baisse' : 'Stable');
    final trendColor = widget.trend > 0
        ? SalonTheme.on
        : (widget.trend < 0 ? SalonTheme.accent : SalonTheme.muted);

    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Climat',
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: 26,
                    fontWeight: FontWeight.w300,
                    color: Colors.white,
                  ),
                ),
              ),
              if (widget.updatedAt != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    DateFormat('HH:mm').format(widget.updatedAt!),
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 12,
                    ),
                  ),
                ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _refreshing ? null : () => unawaited(_refresh()),
                  borderRadius: BorderRadius.circular(999),
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        colors: [
                          SalonTheme.accent.withValues(alpha: 0.85),
                          SalonTheme.accent.withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_refreshing)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          else
                            const Icon(
                              Icons.sensors_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          const SizedBox(width: 6),
                          Text(
                            _refreshing ? 'Lecture…' : 'Actualiser',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        SalonTheme.on.withValues(alpha: 0.22),
                        SalonTheme.accent.withValues(alpha: 0.12),
                        const Color(0xFF101722),
                      ],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Text(
                        widget.temp == null
                            ? '—'
                            : '${widget.temp!.toStringAsFixed(1)}°',
                        style: const TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          fontSize: 68,
                          fontWeight: FontWeight.w200,
                          color: Colors.white,
                          height: 0.95,
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Salon',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.55),
                                fontSize: 12,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.humidity == null
                                  ? 'Humidité —'
                                  : '${widget.humidity!.round()}% humidité',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  widget.trend > 0
                                      ? Icons.trending_up_rounded
                                      : (widget.trend < 0
                                          ? Icons.trending_down_rounded
                                          : Icons.trending_flat_rounded),
                                  size: 16,
                                  color: trendColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  trendLabel,
                                  style: TextStyle(
                                    color: trendColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _ClimateStatPill(
                label: 'Min 7j',
                value: widget.dayMin == null
                    ? '—'
                    : '${widget.dayMin!.toStringAsFixed(1)}°',
              ),
              const SizedBox(width: 8),
              _ClimateStatPill(
                label: 'Max 7j',
                value: widget.dayMax == null
                    ? '—'
                    : '${widget.dayMax!.toStringAsFixed(1)}°',
              ),
              const SizedBox(width: 8),
              _ClimateStatPill(
                label: 'Moyenne',
                value: widget.weekAvg == null
                    ? '—'
                    : '${widget.weekAvg!.toStringAsFixed(1)}°',
              ),
            ],
          ),
          if (lowBattery) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: SalonTheme.danger.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: SalonTheme.danger.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.battery_alert_rounded,
                    color: SalonTheme.danger,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.batteryAlert?.isNotEmpty == true
                          ? widget.batteryAlert!
                          : 'Piles faibles'
                              '${widget.batteryPercent != null ? ' (${widget.batteryPercent}%)' : ''}',
                      style: const TextStyle(
                        color: SalonTheme.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (widget.error != null && widget.error!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              widget.error!,
              style: const TextStyle(color: SalonTheme.danger, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Courbe 7 jours',
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: 16,
                    fontWeight: FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
              if (sparkMin != null && sparkMax != null)
                Text(
                  '${sparkMin.toStringAsFixed(1)}° → ${sparkMax.toStringAsFixed(1)}°',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: 0.05),
                    Colors.black.withValues(alpha: 0.28),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
              ),
              child: widget.sparkline.length < 2
                  ? const Center(
                      child: Text(
                        'Pas encore assez de mesures',
                        style: TextStyle(color: SalonTheme.muted),
                      ),
                    )
                  : CustomPaint(
                      painter: _SparkPainter(
                        widget.sparkline,
                        annotateMin: sparkMin,
                        annotateMax: sparkMax,
                      ),
                      child: const SizedBox.expand(),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClimateStatPill extends StatelessWidget {
  const _ClimateStatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.45),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(
    this.values, {
    this.annotateMin,
    this.annotateMax,
  });

  final List<double> values;
  final double? annotateMin;
  final double? annotateMax;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minRaw = values.reduce((a, b) => a < b ? a : b);
    final maxRaw = values.reduce((a, b) => a > b ? a : b);
    final rawSpan = (maxRaw - minRaw).abs() < 0.01 ? 1.0 : (maxRaw - minRaw);
    final pad = rawSpan * 0.12;
    final min = minRaw - pad;
    final range = rawSpan + pad * 2;
    double yOf(double v) =>
        size.height - ((v - min) / range) * (size.height * 0.78) - size.height * 0.12;

    // Grille
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final y = size.height * (i / 4);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final path = Path();
    final fill = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * (i / (values.length - 1));
      final y = yOf(values[i]);
      if (i == 0) {
        path.moveTo(x, y);
        fill.moveTo(x, size.height);
        fill.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fill.lineTo(x, y);
      }
    }
    fill.lineTo(size.width, size.height);
    fill.close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, 0),
          Offset(0, size.height),
          [
            SalonTheme.accent.withValues(alpha: 0.35),
            SalonTheme.accent.withValues(alpha: 0.02),
          ],
        ),
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = SalonTheme.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Point final
    final lastX = size.width;
    final lastY = yOf(values.last);
    canvas.drawCircle(
      Offset(lastX, lastY),
      5,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      Offset(lastX, lastY),
      3,
      Paint()..color = SalonTheme.accent,
    );

    void drawLabel(String text, Offset at) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(
            color: SalonTheme.muted,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, at);
    }

    if (annotateMax != null) {
      drawLabel(
        '${annotateMax!.toStringAsFixed(1)}°',
        Offset(size.width - 42, yOf(annotateMax!).clamp(0, size.height - 14)),
      );
    }
    if (annotateMin != null) {
      drawLabel(
        '${annotateMin!.toStringAsFixed(1)}°',
        Offset(4, yOf(annotateMin!).clamp(0, size.height - 14)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SparkPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.annotateMin != annotateMin ||
      oldDelegate.annotateMax != annotateMax;
}
