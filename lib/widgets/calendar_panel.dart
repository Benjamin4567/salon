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
    this.errors = const [],
  });

  final List<CalendarEvent> events;
  final DateTime now;
  final bool usingDemo;
  final String? staleLabel;

  /// Erreurs iCal lisibles (pas de TimeoutException brut).
  final List<String> errors;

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
          if (errors.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...errors.take(3).map(
              (msg) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: SalonTheme.surfaceDanger,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: SalonTheme.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.event_busy_rounded,
                        color: SalonTheme.danger,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          msg,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SalonTheme.danger,
                            fontSize: 12,
                            height: 1.3,
                            fontFamily: SalonTheme.uiFont,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
                                    e.calendarName == next.calendarName)))
                        .toList();
                if (events.isEmpty) {
                  return Center(
                    child: Text(
                      errors.isNotEmpty
                          ? 'Aucun événement (agendas en erreur)'
                          : 'Ajoute tes agendas sur :8080',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: SalonTheme.muted),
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
    final calendar = AgendaHelpers.calendarName(event);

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
              Text(
                calendar,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SalonTheme.sandDim,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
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
}
