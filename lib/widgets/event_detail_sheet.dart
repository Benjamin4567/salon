import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../services/travel_service.dart';
import '../theme.dart';

Future<void> showEventDetailSheet(
  BuildContext context, {
  required CalendarEvent event,
  required double homeLat,
  required double homeLon,
  String homeLabel = 'Bercher',
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Fermer',
    barrierColor: Colors.black.withValues(alpha: 0.62),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (ctx, _, __) {
      return EventDetailSheet(
        event: event,
        homeLat: homeLat,
        homeLon: homeLon,
        homeLabel: homeLabel,
      );
    },
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class EventDetailSheet extends StatefulWidget {
  const EventDetailSheet({
    super.key,
    required this.event,
    required this.homeLat,
    required this.homeLon,
    this.homeLabel = 'Bercher',
  });

  final CalendarEvent event;
  final double homeLat;
  final double homeLon;
  final String homeLabel;

  @override
  State<EventDetailSheet> createState() => _EventDetailSheetState();
}

class _EventDetailSheetState extends State<EventDetailSheet> {
  TravelPlan? _plan;
  String? _travelError;
  bool _loadingTravel = false;

  @override
  void initState() {
    super.initState();
    if (widget.event.hasLocation) {
      _loadTravel();
    }
  }

  Future<void> _loadTravel() async {
    setState(() {
      _loadingTravel = true;
      _travelError = null;
    });
    try {
      final service = TravelService(
        homeLat: widget.homeLat,
        homeLon: widget.homeLon,
        homeLabel: widget.homeLabel,
        marginMinutes: 10,
      );
      final plan = await service.planTo(
        location: widget.event.location,
        geoLat: widget.event.geoLat,
        geoLon: widget.event.geoLon,
        arriveBy: widget.event.start,
        allDay: widget.event.allDay,
      );
      if (!mounted) return;
      setState(() {
        _plan = plan;
        _travelError =
            plan == null ? 'Adresse non trouvée — réessaie ou vérifie le lieu' : null;
        _loadingTravel = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _travelError = 'Impossible de calculer le trajet pour le moment';
        _loadingTravel = false;
      });
    }
  }

  static String _statusLabel(String raw) {
    switch (raw.trim().toUpperCase()) {
      case 'CONFIRMED':
        return 'Confirmé';
      case 'TENTATIVE':
        return 'Provisoire';
      case 'CANCELLED':
        return 'Annulé';
      default:
        return raw.trim();
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final when = AgendaHelpers.scheduleLabel(e);
    final calendar = AgendaHelpers.calendarName(e);
    final size = MediaQuery.sizeOf(context);

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 980,
              maxHeight: size.height * 0.92,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xF01A2436),
                        const Color(0xE8121A28),
                        Colors.black.withValues(alpha: 0.55),
                      ],
                    ),
                    boxShadow: SalonTheme.softLift,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(
                        title: e.title,
                        calendar: calendar,
                        onClose: () => Navigator.of(context).maybePop(),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(26, 4, 26, 28),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  _Pill(
                                    icon: Icons.schedule_rounded,
                                    label: when,
                                    accent: true,
                                  ),
                                  if (e.status.trim().isNotEmpty)
                                    _Pill(
                                      icon: Icons.check_circle_outline_rounded,
                                      label: _statusLabel(e.status),
                                    ),
                                  if (e.categories.trim().isNotEmpty)
                                    _Pill(
                                      icon: Icons.label_outline_rounded,
                                      label: e.categories.trim(),
                                    ),
                                ],
                              ),
                              if (e.location.trim().isNotEmpty) ...[
                                const SizedBox(height: 18),
                                _InfoCard(
                                  icon: Icons.place_rounded,
                                  title: 'Lieu',
                                  body: e.location.trim(),
                                  tint: const Color(0xFFFF8FAB),
                                ),
                              ],
                              if (e.description.trim().isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _InfoCard(
                                  icon: Icons.notes_rounded,
                                  title: 'Détails',
                                  body: e.description.trim(),
                                  tint: SalonTheme.accent,
                                ),
                              ],
                              if (e.organizer.trim().isNotEmpty) ...[
                                const SizedBox(height: 12),
                                _InfoCard(
                                  icon: Icons.person_outline_rounded,
                                  title: 'Organisateur',
                                  body: e.organizer.trim(),
                                  tint: SalonTheme.sand,
                                ),
                              ],
                              if (e.hasLocation) ...[
                                const SizedBox(height: 22),
                                Text(
                                  'Trajet depuis ${widget.homeLabel}',
                                  style: TextStyle(
                                    fontFamily: SalonTheme.uiFont,
                                    color: Colors.white.withValues(alpha: 0.55),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (_loadingTravel)
                                  const _TravelLoading()
                                else if (_travelError != null)
                                  _TravelError(
                                    message: _travelError!,
                                    onRetry: _loadTravel,
                                  )
                                else if (_plan != null)
                                  _TravelBlock(plan: _plan!, event: e),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.calendar,
    required this.onClose,
  });

  final String title;
  final String calendar;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 20, 14, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  SalonTheme.accent.withValues(alpha: 0.35),
                  SalonTheme.accent.withValues(alpha: 0.12),
                ],
              ),
              border: Border.all(
                color: SalonTheme.accent.withValues(alpha: 0.35),
              ),
            ),
            child: const Icon(
              Icons.event_rounded,
              color: SalonTheme.accent,
              size: 26,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w500,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  calendar,
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    color: SalonTheme.sand.withValues(alpha: 0.85),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onClose,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.06),
            ),
            icon: const Icon(Icons.close_rounded),
            color: Colors.white70,
            iconSize: 26,
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final color = accent ? SalonTheme.accent : Colors.white;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: accent ? 0.16 : 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: accent ? 0.35 : 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color.withValues(alpha: 0.95)),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.95),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.tint,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: tint, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.42),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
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

class _TravelLoading extends StatelessWidget {
  const _TravelLoading();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              color: SalonTheme.accent,
              strokeWidth: 2.5,
            ),
          ),
          SizedBox(height: 12),
          Text(
            'Calcul du trajet…',
            style: TextStyle(color: SalonTheme.muted, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

class _TravelError extends StatelessWidget {
  const _TravelError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: SalonTheme.danger.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SalonTheme.danger.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          const Icon(Icons.wrong_location_outlined, color: SalonTheme.danger),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text('Réessayer'),
          ),
        ],
      ),
    );
  }
}

class _TravelBlock extends StatelessWidget {
  const _TravelBlock({required this.plan, required this.event});

  final TravelPlan plan;
  final CalendarEvent event;

  @override
  Widget build(BuildContext context) {
    final leave = plan.leaveAt;
    final leaveLabel =
        leave == null ? null : DateFormat('HH:mm').format(leave);
    final arriveLabel = DateFormat('HH:mm').format(event.start);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AspectRatio(
            aspectRatio: 900 / 320,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  plan.mapUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: Colors.white.withValues(alpha: 0.06),
                    alignment: Alignment.center,
                    child: const Text(
                      'Carte indisponible',
                      style: TextStyle(color: SalonTheme.muted),
                    ),
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      color: Colors.white.withValues(alpha: 0.04),
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator(
                        color: SalonTheme.accent,
                        strokeWidth: 2,
                      ),
                    );
                  },
                ),
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      plan.nearHome
                          ? 'À proximité de ${plan.homeLabel}'
                          : '${plan.homeLabel} → destination',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Stat(label: 'Trajet', value: plan.durationLabel),
                  _Stat(label: 'Distance', value: plan.distanceLabel),
                  _Stat(label: 'Marge', value: '+${plan.marginMinutes} min'),
                ],
              ),
              if (leaveLabel != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        SalonTheme.accent.withValues(alpha: 0.22),
                        SalonTheme.accent.withValues(alpha: 0.08),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: SalonTheme.accent.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.directions_car_filled_rounded,
                        color: SalonTheme.accent,
                        size: 28,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Partir à $leaveLabel',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              plan.nearHome
                                  ? 'Sur place · marge ${plan.marginMinutes} min avant $arriveLabel'
                                  : 'Pour arriver à $arriveLabel (trajet + ${plan.marginMinutes} min)',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.65),
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (event.allDay)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Journée entière — pas d’heure de départ fixe.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.45),
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4),
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
