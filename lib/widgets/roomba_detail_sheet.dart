import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/roomba_status.dart';
import '../theme.dart';

/// Fiche détail aspirateur — paysage, infos à gauche / activité à droite.
Future<void> showRoombaDetailSheet(
  BuildContext context, {
  required RoombaStatus status,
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
          child: _RoombaDetailBody(status: status),
        ),
      );
    },
  );
}

class _RoombaDetailBody extends StatelessWidget {
  const _RoombaDetailBody({required this.status});

  final RoombaStatus status;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(
            children: [
              const Icon(
                Icons.cleaning_services_rounded,
                color: SalonTheme.sand,
                size: 22,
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
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      status.stateLabel,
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
                Expanded(
                  flex: 11,
                  child: _LeftColumn(status: status),
                ),
                const SizedBox(width: 14),
                Expanded(
                  flex: 9,
                  child: _ActivityColumn(activity: status.activity),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LeftColumn extends StatelessWidget {
  const _LeftColumn({required this.status});
  final RoombaStatus status;

  @override
  Widget build(BuildContext context) {
    final bat = status.batteryPercent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
        const SizedBox(height: 10),
        const _SectionTitle('Capteurs'),
        _InfoCard(
          children: [
            _RowTile(
              icon: Icons.delete_outline,
              label: 'Bac plein',
              value: status.binFull ? 'Oui' : 'Désactivé',
              valueColor:
                  status.binFull ? SalonTheme.danger : const Color(0xFF7DCEA0),
            ),
            _RowTile(
              icon: Icons.battery_charging_full,
              label: 'En charge',
              value: status.charging ? 'En charge' : 'Pas en charge',
            ),
          ],
        ),
        const SizedBox(height: 10),
        const _SectionTitle('Diagnostic'),
        Expanded(
          child: _InfoCard(
            scrollable: true,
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
        ),
      ],
    );
  }

  static String _fmtInt(int? v) => v == null ? '—' : '$v';
  static String _fmtMissions(int? v) =>
      v == null ? '—' : '$v Mission${v == 1 ? '' : 's'}';
  static String _fmtPercentOrUnknown(int? v) => v == null ? 'Inconnu' : '$v %';
  static String _trimNum(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);
}

class _ActivityColumn extends StatelessWidget {
  const _ActivityColumn({required this.activity});
  final List<RoombaActivity> activity;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle('Activité'),
        Expanded(
          child: _InfoCard(
            scrollable: true,
            children: activity.isEmpty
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
                : [for (final a in activity) _ActivityTile(activity: a)],
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6, left: 2),
      child: Text(
        text,
        style: const TextStyle(
          color: SalonTheme.sandDim,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.children,
    this.scrollable = false,
  });
  final List<Widget> children;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final body = scrollable
        ? ListView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            children: children,
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          );
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1B202B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: SalonTheme.line),
      ),
      child: body,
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
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, color: SalonTheme.sand, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: SalonTheme.text,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor ?? SalonTheme.muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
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
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 68,
            child: Text(
              time,
              style: const TextStyle(
                color: SalonTheme.sandDim,
                fontSize: 12,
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
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (day.isNotEmpty)
                  Text(
                    day,
                    style: const TextStyle(
                      color: SalonTheme.muted,
                      fontSize: 11,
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
