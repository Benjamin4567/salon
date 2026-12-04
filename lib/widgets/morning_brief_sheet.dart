import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/brief_store.dart';
import '../services/ls_match_service.dart';
import '../services/weather_service.dart';
import '../theme.dart';

/// Popup résumé du matin (réveil blackout / repos).
class MorningBriefSheet extends StatefulWidget {
  const MorningBriefSheet({
    super.key,
    required this.brief,
    required this.homeLabel,
    required this.onClose,
    this.now,
    this.weather,
    this.roomTemp,
    this.roomHumidity,
    this.todayEvents = const [],
    this.nextMatch,
  });

  final MorningBrief brief;
  final String homeLabel;
  final VoidCallback onClose;
  final DateTime? now;
  final WeatherSnapshot? weather;
  final double? roomTemp;
  final double? roomHumidity;
  final List<CalendarEvent> todayEvents;
  final LsMatch? nextMatch;

  @override
  State<MorningBriefSheet> createState() => _MorningBriefSheetState();
}

class _MorningBriefSheetState extends State<MorningBriefSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _enter;

  MorningBrief get brief => widget.brief;

  @override
  void initState() {
    super.initState();
    _enter = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    )..forward();
  }

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _enter,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_enter.value);
        return Material(
          color: Color.fromRGBO(0, 0, 0, 0.55 * t),
          child: SizedBox.expand(
            child: Center(
              child: Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * 28),
                  child: Transform.scale(
                    scale: 0.96 + 0.04 * t,
                    child: _sheet(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _sheet() {
    final size = MediaQuery.sizeOf(context);
    final maxW = (size.width * 0.92).clamp(640.0, 1100.0);
    final maxH = (size.height * 0.9).clamp(420.0, 760.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: SalonTheme.sand.withValues(alpha: 0.22),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 48,
              offset: const Offset(0, 22),
            ),
            BoxShadow(
              color: SalonTheme.sand.withValues(alpha: 0.06),
              blurRadius: 60,
            ),
          ],
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF221E18),
              Color(0xFF14110E),
              Color(0xFF0C0A08),
            ],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              Positioned(
                top: -40,
                left: -20,
                right: -20,
                height: 180,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, -0.2),
                        radius: 0.9,
                        colors: [
                          SalonTheme.sand.withValues(alpha: 0.14),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),
                    const SizedBox(height: 14),
                    Expanded(child: _body()),
                    const SizedBox(height: 12),
                    _cta(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'BRIEF DU MATIN',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.sand.withValues(alpha: 0.7),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                DateFormat('EEEE d MMMM', 'fr_FR')
                    .format(widget.now ?? DateTime.now()),
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                brief.contextLabel,
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.text,
                  fontSize: 28,
                  fontWeight: FontWeight.w300,
                  letterSpacing: -0.6,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
        _ContextChip(contextKey: brief.context),
        const SizedBox(width: 4),
        IconButton(
          onPressed: widget.onClose,
          visualDensity: VisualDensity.compact,
          icon: Icon(
            Icons.close_rounded,
            color: SalonTheme.muted.withValues(alpha: 0.9),
          ),
        ),
      ],
    );
  }

  Widget _body() {
    final now = widget.now ?? DateTime.now();
    final events = widget.todayEvents;
    final w = widget.weather;
    final clothing = WeatherLabels.clothingTip(w);
    final leaveIn = _leaveCountdown(brief.leaveAt, now);

    final left = <Widget>[
      if (brief.leaveAt != null)
        _LeaveHero(
          leaveAt: brief.leaveAt!,
          homeLabel: widget.homeLabel,
          travelMinutes: brief.travelMinutes,
          traffic: brief.traffic,
          marginMinutes: brief.marginMinutes,
          countdown: leaveIn,
          compact: true,
        )
      else if (brief.context != 'off')
        const _InfoBanner(
          icon: Icons.hourglass_top_rounded,
          text: 'Heure de départ : en attente du trajet (n8n / OSRM)',
        ),
      if (brief.leaveAt != null ||
          brief.startAt != null ||
          (brief.destination?.trim().isNotEmpty ?? false)) ...[
        const SizedBox(height: 12),
        _Timeline(
          startAt: brief.startAt,
          leaveAt: brief.leaveAt,
          destination: brief.destination,
          homeLabel: widget.homeLabel,
        ),
      ],
      if (widget.nextMatch != null) ...[
        const SizedBox(height: 12),
        _MatchStrip(match: widget.nextMatch!),
      ],
      if (brief.note != null && brief.note!.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          brief.note!,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: SalonTheme.uiFont,
            fontFamilyFallback: SalonTheme.fontFallbacks,
            color: SalonTheme.muted,
            fontSize: 12,
            height: 1.35,
          ),
        ),
      ],
    ];

    final right = <Widget>[
      if (w != null)
        _WeatherCard(weather: w, clothingTip: clothing)
      else if (brief.weatherLabel != null || brief.weatherTemp != null)
        _WeatherStrip(
          label: brief.weatherLabel,
          temp: brief.weatherTemp,
        ),
      if (widget.roomTemp != null) ...[
        const SizedBox(height: 10),
        _RoomStrip(
          temp: widget.roomTemp!,
          humidity: widget.roomHumidity,
        ),
      ],
      if (brief.emails.isNotEmpty) ...[
        const SizedBox(height: 12),
        const _SectionLabel('Mails école'),
        const SizedBox(height: 8),
        for (final mail in brief.emails.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _MailTile(mail: mail),
          ),
      ],
      if (events.isNotEmpty) ...[
        const SizedBox(height: 10),
        _SectionLabel('Aujourd’hui · ${events.length}'),
        const SizedBox(height: 8),
        for (final e in events.take(4))
          _EventRow(event: e, now: now),
      ] else if (brief.agenda.isNotEmpty) ...[
        const SizedBox(height: 10),
        const _SectionLabel('Aujourd’hui'),
        const SizedBox(height: 8),
        for (var i = 0; i < brief.agenda.take(4).length; i++)
          _AgendaRow(index: i + 1, text: brief.agenda[i]),
      ],
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 11,
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: left,
            ),
          ),
        ),
        const SizedBox(width: 18),
        Container(
          width: 1,
          margin: const EdgeInsets.symmetric(vertical: 4),
          color: SalonTheme.sand.withValues(alpha: 0.14),
        ),
        const SizedBox(width: 18),
        Expanded(
          flex: 12,
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: right,
            ),
          ),
        ),
      ],
    );
  }

  static String? _leaveCountdown(String? leaveAt, DateTime now) {
    if (leaveAt == null || leaveAt.trim().isEmpty) return null;
    final parts = leaveAt.split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0].trim());
    final m = int.tryParse(parts[1].trim());
    if (h == null || m == null) return null;
    var leave = DateTime(now.year, now.month, now.day, h, m);
    if (leave.isBefore(now.subtract(const Duration(minutes: 2)))) {
      return 'déjà passé';
    }
    final diff = leave.difference(now);
    if (diff.inMinutes < 1) return 'maintenant';
    if (diff.inMinutes < 60) return 'dans ${diff.inMinutes} min';
    final hours = diff.inHours;
    final mins = diff.inMinutes % 60;
    if (mins == 0) return 'dans ${hours}h';
    return 'dans ${hours}h ${mins.toString().padLeft(2, '0')}';
  }

  Widget _cta() {
    return SizedBox(
      height: 54,
      child: FilledButton(
        onPressed: widget.onClose,
        style: FilledButton.styleFrom(
          backgroundColor: SalonTheme.sand,
          foregroundColor: SalonTheme.bg,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        child: Text(
          'C’est noté',
          style: TextStyle(
            fontFamily: SalonTheme.uiFont,
            fontFamilyFallback: SalonTheme.fontFallbacks,
            fontWeight: FontWeight.w700,
            fontSize: 16,
            letterSpacing: 0.2,
          ),
        ),
      ),
    );
  }
}

class _ContextChip extends StatelessWidget {
  const _ContextChip({required this.contextKey});

  final String contextKey;

  @override
  Widget build(BuildContext context) {
    final (icon, label) = switch (contextKey) {
      'ecole' => (Icons.school_outlined, 'École'),
      'travail' => (Icons.work_outline_rounded, 'Travail'),
      _ => (Icons.weekend_outlined, 'Libre'),
    };
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SalonTheme.sand.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.22),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: SalonTheme.sand),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              color: SalonTheme.sand,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaveHero extends StatelessWidget {
  const _LeaveHero({
    required this.leaveAt,
    required this.homeLabel,
    required this.travelMinutes,
    required this.traffic,
    required this.marginMinutes,
    this.countdown,
    this.compact = false,
  });

  final String leaveAt;
  final String homeLabel;
  final int? travelMinutes;
  final String? traffic;
  final int marginMinutes;
  final String? countdown;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final meta = <String>[];
    if (travelMinutes != null) meta.add('$travelMinutes min');
    if (traffic != null) meta.add(_trafficLabel(traffic!));
    if (travelMinutes != null) meta.add('+$marginMinutes min marge');

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 18 : 22,
        compact ? 14 : 20,
        compact ? 18 : 22,
        compact ? 14 : 20,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.28),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            SalonTheme.sand.withValues(alpha: 0.16),
            const Color(0xFF1A1612).withValues(alpha: 0.9),
            const Color(0xFF100E0C),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: SalonTheme.sand.withValues(alpha: 0.08),
            blurRadius: 28,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'PARS DE ${homeLabel.toUpperCase()}',
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: SalonTheme.sand.withValues(alpha: 0.75),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.2,
                  ),
                ),
              ),
              if (countdown != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    color: SalonTheme.sand.withValues(alpha: 0.14),
                    border: Border.all(
                      color: SalonTheme.sand.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Text(
                    countdown!.toUpperCase(),
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: SalonTheme.sand,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                leaveAt,
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.sand,
                  fontSize: compact ? 48 : 64,
                  fontWeight: FontWeight.w200,
                  letterSpacing: -2.2,
                  height: 0.95,
                  shadows: [
                    Shadow(
                      color: SalonTheme.sand.withValues(alpha: 0.25),
                      blurRadius: 24,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Padding(
                padding: EdgeInsets.only(bottom: compact ? 8 : 12),
                child: Icon(
                  Icons.directions_car_filled_rounded,
                  size: compact ? 24 : 28,
                  color: SalonTheme.sand.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              meta.join('  ·  '),
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontFamilyFallback: SalonTheme.fontFallbacks,
                color: SalonTheme.text.withValues(alpha: 0.72),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _trafficLabel(String raw) {
    switch (raw.toLowerCase()) {
      case 'osm':
        return 'OSM';
      case 'estimation':
        return 'estimé';
      default:
        return raw;
    }
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.startAt,
    required this.leaveAt,
    required this.destination,
    required this.homeLabel,
  });

  final String? startAt;
  final String? leaveAt;
  final String? destination;
  final String homeLabel;

  @override
  Widget build(BuildContext context) {
    final steps = <_TimelineStep>[];
    if (leaveAt != null) {
      steps.add(
        _TimelineStep(
          icon: Icons.home_outlined,
          title: homeLabel,
          subtitle: 'Départ $leaveAt',
          accent: true,
        ),
      );
    }
    if (destination != null && destination!.trim().isNotEmpty) {
      steps.add(
        _TimelineStep(
          icon: Icons.place_outlined,
          title: destination!.trim(),
          subtitle: startAt != null ? 'Arrivée cible · commence à $startAt' : null,
        ),
      );
    } else if (startAt != null) {
      steps.add(
        _TimelineStep(
          icon: Icons.schedule_rounded,
          title: 'Commence à $startAt',
        ),
      );
    }

    if (steps.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 18, 16),
      decoration: BoxDecoration(
        color: SalonTheme.bgSoft.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            _TimelineRow(step: steps[i], isLast: i == steps.length - 1),
          ],
        ],
      ),
    );
  }
}

class _TimelineStep {
  const _TimelineStep({
    required this.icon,
    required this.title,
    this.subtitle,
    this.accent = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool accent;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.step, required this.isLast});

  final _TimelineStep step;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = step.accent ? SalonTheme.sand : SalonTheme.sandDim;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.14),
                    border: Border.all(color: color.withValues(alpha: 0.45)),
                  ),
                  child: Icon(step.icon, size: 15, color: color),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            SalonTheme.sand.withValues(alpha: 0.35),
                            SalonTheme.sand.withValues(alpha: 0.08),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: step.accent
                          ? SalonTheme.sand
                          : SalonTheme.text,
                      fontSize: 15,
                      fontWeight:
                          step.accent ? FontWeight.w600 : FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                  if (step.subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      step.subtitle!,
                      style: TextStyle(
                        fontFamily: SalonTheme.uiFont,
                        fontFamilyFallback: SalonTheme.fontFallbacks,
                        color: SalonTheme.muted,
                        fontSize: 13,
                        height: 1.3,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherStrip extends StatelessWidget {
  const _WeatherStrip({required this.label, required this.temp});

  final String? label;
  final double? temp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.14),
        ),
        gradient: LinearGradient(
          colors: [
            const Color(0xFF1E2A32).withValues(alpha: 0.45),
            SalonTheme.bgElevated.withValues(alpha: 0.5),
          ],
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.wb_cloudy_outlined,
            size: 22,
            color: SalonTheme.sand.withValues(alpha: 0.85),
          ),
          const SizedBox(width: 12),
          if (temp != null)
            Text(
              '${temp!.round()}°',
              style: TextStyle(
                fontFamily: SalonTheme.displayFont,
                fontFamilyFallback: SalonTheme.fontFallbacks,
                color: SalonTheme.text,
                fontSize: 28,
                fontWeight: FontWeight.w300,
                height: 1,
              ),
            ),
          if (temp != null && label != null) const SizedBox(width: 12),
          if (label != null)
            Expanded(
              child: Text(
                label!,
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.muted,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _WeatherCard extends StatelessWidget {
  const _WeatherCard({required this.weather, required this.clothingTip});

  final WeatherSnapshot weather;
  final String clothingTip;

  @override
  Widget build(BuildContext context) {
    final w = weather;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.16),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1E2A32).withValues(alpha: 0.5),
            SalonTheme.bgElevated.withValues(alpha: 0.55),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.wb_cloudy_outlined,
                size: 22,
                color: SalonTheme.sand.withValues(alpha: 0.85),
              ),
              const SizedBox(width: 10),
              Text(
                '${w.temperature.round()}°',
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.text,
                  fontSize: 34,
                  fontWeight: FontWeight.w300,
                  height: 1,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      WeatherLabels.phrase(w.code),
                      style: TextStyle(
                        fontFamily: SalonTheme.uiFont,
                        fontFamilyFallback: SalonTheme.fontFallbacks,
                        color: SalonTheme.text,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${w.minTemp.round()}° / ${w.maxTemp.round()}°  ·  vent ${w.windKmh.round()} km/h',
                      style: TextStyle(
                        fontFamily: SalonTheme.uiFont,
                        fontFamilyFallback: SalonTheme.fontFallbacks,
                        color: SalonTheme.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: SalonTheme.sand.withValues(alpha: 0.1),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.checkroom_outlined,
                  size: 16,
                  color: SalonTheme.sand.withValues(alpha: 0.85),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    clothingTip,
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: SalonTheme.sand,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (w.tomorrowMax != null && w.tomorrowMin != null) ...[
            const SizedBox(height: 10),
            Text(
              'Demain  ${w.tomorrowMin!.round()}° / ${w.tomorrowMax!.round()}°'
              '${w.tomorrowCode != null ? '  ·  ${WeatherLabels.phrase(w.tomorrowCode!)}' : ''}',
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontFamilyFallback: SalonTheme.fontFallbacks,
                color: SalonTheme.sandDim,
                fontSize: 12,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoomStrip extends StatelessWidget {
  const _RoomStrip({required this.temp, this.humidity});

  final double temp;
  final double? humidity;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.12),
        ),
        color: SalonTheme.bgSoft.withValues(alpha: 0.35),
      ),
      child: Row(
        children: [
          Icon(
            Icons.thermostat_rounded,
            size: 18,
            color: SalonTheme.sand.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 10),
          Text(
            'Salon  ${temp.toStringAsFixed(1)}°',
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              color: SalonTheme.text,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (humidity != null) ...[
            const SizedBox(width: 10),
            Text(
              '·  ${humidity!.round()}% hum.',
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontFamilyFallback: SalonTheme.fontFallbacks,
                color: SalonTheme.muted,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MatchStrip extends StatelessWidget {
  const _MatchStrip({required this.match});

  final LsMatch match;

  @override
  Widget build(BuildContext context) {
    final when = LsMatchService.formatChipDate(match.date);
    final time = DateFormat('HH:mm').format(match.date);
    final comp = LsMatchService.shortCompetition(match.competition);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.16),
        ),
        color: SalonTheme.bgElevated.withValues(alpha: 0.55),
      ),
      child: Row(
        children: [
          Icon(
            Icons.sports_soccer_rounded,
            size: 18,
            color: SalonTheme.sand.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LS vs ${match.shortOpponent}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: SalonTheme.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$when · $time${comp.isNotEmpty ? ' · $comp' : ''}',
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: SalonTheme.muted,
                    fontSize: 12,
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

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.event,
    required this.now,
  });

  final CalendarEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final time = event.allDay
        ? 'Journée'
        : DateFormat('HH:mm').format(event.start);
    final past = !event.allDay && event.start.isBefore(now);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: past ? 0.45 : 1,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 52,
              child: Text(
                time,
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.sand.withValues(alpha: 0.75),
                  fontSize: 15,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: SalonTheme.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.3,
                    ),
                  ),
                  if (event.calendarName.isNotEmpty ||
                      event.label.isNotEmpty)
                    Text(
                      event.calendarName.isNotEmpty
                          ? event.calendarName
                          : event.label,
                      style: TextStyle(
                        fontFamily: SalonTheme.uiFont,
                        fontFamilyFallback: SalonTheme.fontFallbacks,
                        color: SalonTheme.sandDim,
                        fontSize: 11,
                        letterSpacing: 0.4,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontFamily: SalonTheme.uiFont,
        fontFamilyFallback: SalonTheme.fontFallbacks,
        color: SalonTheme.sandDim,
        fontSize: 11,
        letterSpacing: 2.2,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _MailTile extends StatelessWidget {
  const _MailTile({required this.mail});

  final BriefEmail mail;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: SalonTheme.bgElevated.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: SalonTheme.sand.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.mail_outline_rounded,
              size: 17,
              color: SalonTheme.sand,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mail.title,
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: SalonTheme.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                if (mail.from != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    mail.from!,
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: SalonTheme.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AgendaRow extends StatelessWidget {
  const _AgendaRow({required this.index, required this.text});

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            index.toString().padLeft(2, '0'),
            style: TextStyle(
              fontFamily: SalonTheme.displayFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              color: SalonTheme.sand.withValues(alpha: 0.55),
              fontSize: 15,
              fontWeight: FontWeight.w300,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontFamilyFallback: SalonTheme.fontFallbacks,
                color: SalonTheme.text,
                fontSize: 14,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SalonTheme.bgSoft.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: SalonTheme.sandDim),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontFamilyFallback: SalonTheme.fontFallbacks,
                color: SalonTheme.muted,
                fontSize: 14,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
