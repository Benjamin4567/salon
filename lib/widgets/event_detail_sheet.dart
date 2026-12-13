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
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 220),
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
            begin: const Offset(0, 0.04),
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
        _travelError = plan == null
            ? 'Lieu introuvable sur la carte'
            : null;
        _loadingTravel = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _travelError = 'Impossible de calculer le trajet';
        _loadingTravel = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    final when = AgendaHelpers.scheduleLabel(e);
    final calendar = AgendaHelpers.calendarName(e);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920, maxHeight: 860),
          child: Material(
            color: const Color(0xEE121A28),
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: SalonTheme.displayFont,
                            fontFamilyFallback: SalonTheme.fontFallbacks,
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w500,
                            height: 1.15,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded),
                        color: Colors.white70,
                        iconSize: 28,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _MetaChip(
                          icon: Icons.calendar_month_rounded,
                          label: calendar,
                        ),
                        const SizedBox(height: 10),
                        _MetaChip(
                          icon: Icons.schedule_rounded,
                          label: when,
                        ),
                        if (e.location.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _MetaChip(
                            icon: Icons.place_rounded,
                            label: e.location.trim(),
                          ),
                        ],
                        if (e.status.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _MetaChip(
                            icon: Icons.flag_outlined,
                            label: e.status.trim(),
                          ),
                        ],
                        if (e.organizer.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _MetaChip(
                            icon: Icons.person_outline_rounded,
                            label: e.organizer.trim(),
                          ),
                        ],
                        if (e.categories.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _MetaChip(
                            icon: Icons.label_outline_rounded,
                            label: e.categories.trim(),
                          ),
                        ],
                        if (e.url.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _MetaChip(
                            icon: Icons.link_rounded,
                            label: e.url.trim(),
                          ),
                        ],
                        if (e.description.trim().isNotEmpty) ...[
                          const SizedBox(height: 18),
                          const Text(
                            'Détails',
                            style: TextStyle(
                              color: SalonTheme.sand,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            e.description.trim(),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 15,
                              height: 1.4,
                            ),
                          ),
                        ],
                        if (e.hasLocation) ...[
                          const SizedBox(height: 22),
                          Text(
                            'Trajet depuis ${widget.homeLabel}',
                            style: const TextStyle(
                              color: SalonTheme.sand,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (_loadingTravel)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: SalonTheme.accent,
                                ),
                              ),
                            )
                          else if (_travelError != null)
                            Text(
                              _travelError!,
                              style: const TextStyle(color: SalonTheme.danger),
                            )
                          else if (_plan != null)
                            _TravelBlock(plan: _plan!, event: e),
                        ],
                        if (e.uid.trim().isNotEmpty) ...[
                          const SizedBox(height: 18),
                          Text(
                            'UID · ${e.uid}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.28),
                              fontSize: 11,
                            ),
                          ),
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
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: SalonTheme.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              height: 1.25,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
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
    final leaveLabel = leave == null
        ? null
        : DateFormat('HH:mm').format(leave);
    final leaveDay = leave == null
        ? null
        : DateFormat('EEE d MMM', 'fr_FR').format(leave);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: AspectRatio(
            aspectRatio: 800 / 360,
            child: Image.network(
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
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${plan.homeLabel} → destination',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _Stat(label: 'Trajet', value: plan.durationLabel),
                  const SizedBox(width: 18),
                  _Stat(label: 'Distance', value: plan.distanceLabel),
                  const SizedBox(width: 18),
                  _Stat(label: 'Marge', value: '+${plan.marginMinutes} min'),
                ],
              ),
              if (leaveLabel != null) ...[
                const SizedBox(height: 14),
                Text(
                  'Partir à $leaveLabel',
                  style: const TextStyle(
                    color: SalonTheme.accent,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (leaveDay != null)
                  Text(
                    leaveDay,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 13,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Heure de départ recommandée (trajet + ${plan.marginMinutes} min) pour arriver à ${DateFormat('HH:mm').format(event.start)}.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.45),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ] else if (event.allDay)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Événement journée entière — pas d’heure de départ fixe.',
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
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
