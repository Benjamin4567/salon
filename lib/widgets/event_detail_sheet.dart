import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../services/travel_service.dart';
import '../theme.dart';
import 'osm_mini_map.dart';

/// Fiche événement — même style Dialog que Maison / Roomba, 1 écran sans scroll.
Future<void> showEventDetailSheet(
  BuildContext context, {
  required CalendarEvent event,
  required double homeLat,
  required double homeLon,
  String homeLabel = 'Bercher',
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      return Dialog(
        backgroundColor: const Color(0xFF151922),
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SizedBox(
          width: size.width * 0.94,
          height: size.height * 0.88,
          child: _EventDetailBody(
            event: event,
            homeLat: homeLat,
            homeLon: homeLon,
            homeLabel: homeLabel,
          ),
        ),
      );
    },
  );
}

class _EventDetailBody extends StatefulWidget {
  const _EventDetailBody({
    required this.event,
    required this.homeLat,
    required this.homeLon,
    required this.homeLabel,
  });

  final CalendarEvent event;
  final double homeLat;
  final double homeLon;
  final String homeLabel;

  @override
  State<_EventDetailBody> createState() => _EventDetailBodyState();
}

class _EventDetailBodyState extends State<_EventDetailBody> {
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
            ? 'Adresse non trouvée'
            : null;
        _loadingTravel = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _travelError = 'Trajet indisponible';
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
    final leave = _plan?.leaveAt;
    final leaveLabel =
        leave == null ? null : DateFormat('HH:mm').format(leave);
    final arriveLabel = DateFormat('HH:mm').format(e.start);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(
            children: [
              const Icon(
                Icons.event_rounded,
                color: SalonTheme.sand,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SalonTheme.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      calendar,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SalonTheme.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.close, color: SalonTheme.muted),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: SalonTheme.line),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Gauche — infos
                Expanded(
                  flex: 11,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionTitle('Quand'),
                      _InfoCard(
                        children: [
                          _RowTile(
                            icon: Icons.schedule_rounded,
                            label: 'Horaire',
                            value: when,
                          ),
                          if (e.status.trim().isNotEmpty)
                            _RowTile(
                              icon: Icons.check_circle_outline_rounded,
                              label: 'Statut',
                              value: _statusLabel(e.status),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (e.location.trim().isNotEmpty) ...[
                        const _SectionTitle('Lieu'),
                        _InfoCard(
                          children: [
                            _RowTile(
                              icon: Icons.place_rounded,
                              label: 'Adresse',
                              value: e.location.trim(),
                              maxLines: 2,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (e.description.trim().isNotEmpty) ...[
                        const _SectionTitle('Détails'),
                        Expanded(
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: SalonTheme.lineSoft),
                            ),
                            child: Text(
                              e.description.trim(),
                              maxLines: 8,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: SalonTheme.text,
                                fontSize: 14,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ),
                      ] else
                        const Spacer(),
                      if (leaveLabel != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                          decoration: BoxDecoration(
                            color: SalonTheme.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: SalonTheme.accent.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.directions_car_filled_rounded,
                                color: SalonTheme.accent,
                                size: 26,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Partir à $leaveLabel',
                                      style: const TextStyle(
                                        color: SalonTheme.text,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      _plan?.nearHome == true
                                          ? 'Sur place · marge ${_plan!.marginMinutes} min avant $arriveLabel'
                                          : 'Pour arriver à $arriveLabel (trajet + ${_plan?.marginMinutes ?? 10} min)',
                                      style: const TextStyle(
                                        color: SalonTheme.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                // Droite — carte + trajet
                Expanded(
                  flex: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionTitle('Trajet'),
                      Expanded(
                        child: _buildMapSide(),
                      ),
                      const SizedBox(height: 10),
                      _InfoCard(
                        children: [
                          Row(
                            children: [
                              _Stat(
                                label: 'Durée',
                                value: _plan?.durationLabel ?? '—',
                              ),
                              _Stat(
                                label: 'Distance',
                                value: _plan?.distanceLabel ?? '—',
                              ),
                              _Stat(
                                label: 'Marge',
                                value: '+${_plan?.marginMinutes ?? 10} min',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMapSide() {
    if (!widget.event.hasLocation) {
      return const _MapPlaceholder(text: 'Pas d’adresse');
    }
    if (_loadingTravel) {
      return const _MapPlaceholder(
        text: 'Calcul du trajet…',
        loading: true,
      );
    }
    if (_travelError != null) {
      return _MapPlaceholder(
        text: _travelError!,
        actionLabel: 'Réessayer',
        onAction: _loadTravel,
      );
    }
    final plan = _plan;
    if (plan == null) {
      return const _MapPlaceholder(text: 'Carte indisponible');
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: OsmMiniMap(
        latA: plan.homeLat,
        lonA: plan.homeLon,
        latB: plan.destination.lat,
        lonB: plan.destination.lon,
        route: plan.routePoints,
        labelA: plan.homeLabel,
        labelB: 'Destination',
        borderRadius: 14,
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: SalonTheme.sand,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SalonTheme.lineSoft),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({
    required this.icon,
    required this.label,
    required this.value,
    this.maxLines = 1,
  });

  final IconData icon;
  final String label;
  final String value;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: SalonTheme.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: SalonTheme.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                value,
                maxLines: maxLines,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SalonTheme.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.25,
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
            style: const TextStyle(
              color: SalonTheme.muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: SalonTheme.text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPlaceholder extends StatelessWidget {
  const _MapPlaceholder({
    required this.text,
    this.loading = false,
    this.actionLabel,
    this.onAction,
  });

  final String text;
  final bool loading;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SalonTheme.lineSoft),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: SalonTheme.accent,
              ),
            )
          else
            Icon(
              Icons.map_outlined,
              size: 36,
              color: Colors.white.withValues(alpha: 0.25),
            ),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: SalonTheme.muted, fontSize: 14),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
