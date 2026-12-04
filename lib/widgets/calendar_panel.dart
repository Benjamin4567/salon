import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/agenda_helpers.dart';
import '../theme.dart';
import 'chrome.dart';

class CalendarPanel extends StatelessWidget {
  const CalendarPanel({
    super.key,
    required this.events,
    required this.now,
    this.usingDemo = false,
    this.staleLabel,
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final String? staleLabel;

  @override
  Widget build(BuildContext context) {
    final next = AgendaHelpers.nextEvent(events, now);
    final soon = next != null && AgendaHelpers.isSoon(next, now);

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SectionLabel('Aujourd’hui'),
              const Spacer(),
              if (staleLabel != null)
                Text(
                  staleLabel!,
                  style: const TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: SalonTheme.danger,
                    fontSize: 11,
                  ),
                )
              else if (usingDemo)
                const Text(
                  ':8080',
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    color: SalonTheme.sandDim,
                    fontSize: 12,
                    letterSpacing: 0.8,
                  ),
                ),
            ],
          ),
          if (next != null) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: soon
                      ? [
                          const Color(0x886EA8FF),
                          const Color(0x443A6BB5),
                        ]
                      : [
                          const Color(0x446EA8FF),
                          const Color(0x221E3A5F),
                        ],
                ),
                borderRadius: SalonTheme.radiusMd,
                border: Border.all(
                  color: const Color(0xFF6EA8FF).withValues(alpha: soon ? 0.55 : 0.28),
                  width: soon ? 1.2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AgendaHelpers.countdownLabel(next, now).toUpperCase(),
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: soon
                          ? const Color(0xFFE8F1FF)
                          : const Color(0xFFB3D0FF),
                      fontWeight: FontWeight.w700,
                      fontSize: soon ? 18 : 15,
                      letterSpacing: 1.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    next.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: SalonTheme.displayFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: Colors.white,
                      fontWeight: FontWeight.w400,
                      fontSize: soon ? 26 : 22,
                      height: 1.15,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          const SectionLabel('Agenda'),
          const SizedBox(height: 10),
          Expanded(
            child: Builder(
              builder: (context) {
                // Le prochain RDV est déjà dans le hero — pas de doublon en liste.
                final list = next == null
                    ? events
                    : events
                        .where((e) =>
                            !(identical(e, next) ||
                                (e.title == next.title &&
                                    e.start == next.start &&
                                    e.label == next.label)))
                        .toList();
                if (events.isEmpty) {
                  return const Center(
                    child: Text(
                      'Ajoute tes agendas (famille / perso) sur :8080',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: SalonTheme.muted),
                    ),
                  );
                }
                if (list.isEmpty) {
                  return const Center(
                    child: Text(
                      'Rien d’autre de prévu',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: SalonTheme.muted),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 6),
                  clipBehavior: Clip.hardEdge,
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final event = list[index];
                    return _EventRow(event: event, now: now);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.now});

  final CalendarEvent event;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final sameDay = event.start.year == now.year &&
        event.start.month == now.month &&
        event.start.day == now.day;
    final when = event.allDay
        ? 'Journée'
        : DateFormat('HH:mm').format(event.start);
    final day = sameDay
        ? 'aujourd’hui'
        : DateFormat('EEE d MMM', 'fr_FR').format(event.start);
    final tag = _labelStyle(event.label);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                when,
                style: const TextStyle(
                  color: SalonTheme.accent,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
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
        Container(
          width: 1,
          height: 42,
          margin: const EdgeInsets.only(right: 14, top: 2),
          color: SalonTheme.line,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: tag.bg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tag.text,
                  style: TextStyle(
                    color: tag.fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                event.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static ({String text, Color bg, Color fg}) _labelStyle(String label) {
    switch (label.toLowerCase()) {
      case 'famille':
        return (
          text: 'famille',
          bg: const Color(0xFF2E4A28),
          fg: SalonTheme.tagFamille,
        );
      case 'travail':
        return (
          text: 'travail',
          bg: const Color(0xFF2A3140),
          fg: const Color(0xFF9BB0D0),
        );
      case 'perso':
      default:
        return (
          text: label.isEmpty ? 'perso' : label,
          bg: const Color(0xFF3A3228),
          fg: SalonTheme.sand,
        );
    }
  }
}
