import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/roomba_status.dart';
import '../theme.dart';

/// Fiche détail aspirateur (capteurs HA + activité).
Future<void> showRoombaDetailSheet(
  BuildContext context, {
  required RoombaStatus status,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.86,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          return _RoombaDetailBody(
            status: status,
            scrollController: scrollController,
          );
        },
      );
    },
  );
}

class _RoombaDetailBody extends StatelessWidget {
  const _RoombaDetailBody({
    required this.status,
    required this.scrollController,
  });

  final RoombaStatus status;
  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final bat = status.batteryPercent;
    return Material(
      color: const Color(0xFF151922),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 48,
            height: 5,
            decoration: BoxDecoration(
              color: SalonTheme.line,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
            child: Row(
              children: [
                const Icon(
                  Icons.cleaning_services_rounded,
                  color: SalonTheme.sand,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.name,
                        style: const TextStyle(
                          color: SalonTheme.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        status.stateLabel,
                        style: const TextStyle(
                          color: SalonTheme.muted,
                          fontSize: 14,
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
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                const _SectionTitle('Contrôles'),
                _InfoCard(
                  children: [
                    _RowTile(
                      icon: Icons.smart_toy_outlined,
                      label: 'Roomba',
                      value: status.stateLabel,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _SectionTitle('Capteurs'),
                _InfoCard(
                  children: [
                    _RowTile(
                      icon: Icons.delete_outline,
                      label: 'Bac plein',
                      value: status.binFull ? 'Oui' : 'Désactivé',
                      valueColor: status.binFull
                          ? SalonTheme.danger
                          : const Color(0xFF7DCEA0),
                    ),
                    _RowTile(
                      icon: Icons.battery_charging_full,
                      label: 'En charge',
                      value: status.charging ? 'En charge' : 'Pas en charge',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _SectionTitle('Diagnostic'),
                _InfoCard(
                  children: [
                    _RowTile(
                      icon: Icons.battery_std_rounded,
                      label: 'Batterie',
                      value: bat == null ? '—' : '$bat %',
                    ),
                    _RowTile(
                      icon: Icons.autorenew,
                      label: 'Cycles de la batterie',
                      value: _fmtInt(status.batteryCycles),
                    ),
                    _RowTile(
                      icon: Icons.timer_outlined,
                      label: 'Durée moyenne d’une mission',
                      value: status.avgMissionMin == null
                          ? '—'
                          : '${status.avgMissionMin} min',
                    ),
                    _RowTile(
                      icon: Icons.cancel_outlined,
                      label: 'Missions annulées',
                      value: _fmtMissions(status.missionsCancelled),
                    ),
                    _RowTile(
                      icon: Icons.error_outline,
                      label: 'Missions échouées',
                      value: _fmtMissions(status.missionsFailed),
                    ),
                    _RowTile(
                      icon: Icons.check_circle_outline,
                      label: 'Missions réussies',
                      value: _fmtMissions(status.missionsSuccessful),
                    ),
                    _RowTile(
                      icon: Icons.water_drop_outlined,
                      label: 'Niveau du réservoir',
                      value: _fmtPercentOrUnknown(status.tankLevel),
                    ),
                    _RowTile(
                      icon: Icons.water_drop,
                      label: 'Niveau du réservoir de la station',
                      value: _fmtPercentOrUnknown(status.dockTankLevel),
                    ),
                    _RowTile(
                      icon: Icons.tag,
                      label: 'Nombre total de missions',
                      value: _fmtMissions(status.missionsTotal),
                    ),
                    _RowTile(
                      icon: Icons.schedule,
                      label: 'Temps total de nettoyage',
                      value: status.totalCleaningHours == null
                          ? '—'
                          : '${_trimNum(status.totalCleaningHours!)} h',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _SectionTitle('Activité'),
                _InfoCard(
                  children: status.activity.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Aucune activité récente',
                              style: TextStyle(
                                color: SalonTheme.muted,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ]
                      : [
                          for (final a in status.activity)
                            _ActivityTile(activity: a),
                        ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _fmtInt(int? v) => v == null ? '—' : '$v';

  static String _fmtMissions(int? v) =>
      v == null ? '—' : '$v Mission${v == 1 ? '' : 's'}';

  static String _fmtPercentOrUnknown(int? v) =>
      v == null ? 'Inconnu' : '$v %';

  static String _trimNum(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2),
      child: Text(
        text,
        style: const TextStyle(
          color: SalonTheme.sandDim,
          fontSize: 13,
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
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        color: const Color(0xFF1B202B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SalonTheme.line),
      ),
      child: Column(children: children),
    );
  }
}

class _RowTile extends StatelessWidget {
  const _RowTile({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: SalonTheme.sand, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: SalonTheme.text,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? SalonTheme.muted,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.activity});
  final RoombaActivity activity;

  @override
  Widget build(BuildContext context) {
    final time = activity.at == null
        ? '—'
        : DateFormat('HH:mm:ss', 'fr_FR').format(activity.at!);
    final day = activity.at == null
        ? ''
        : DateFormat('EEE d MMM', 'fr_FR').format(activity.at!);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              time,
              style: const TextStyle(
                color: SalonTheme.sandDim,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${activity.name} — ${activity.label}',
                  style: const TextStyle(
                    color: SalonTheme.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (day.isNotEmpty)
                  Text(
                    day,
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
    );
  }
}
