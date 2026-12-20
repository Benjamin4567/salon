import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// Popup course de ski alpin (statut + tête de classement si dispo).
class AlpineSkiOverlay extends StatelessWidget {
  const AlpineSkiOverlay({
    super.key,
    required this.race,
    required this.onClose,
    this.demo = false,
  });

  final AlpineSkiRace race;
  final VoidCallback onClose;
  final bool demo;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.62),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onClose,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720, maxHeight: 560),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: GestureDetector(
                  onTap: () {},
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xF2141A22),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 14, 8, 12),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: race.isLive
                                          ? const Color(0xE0C62828)
                                          : Colors.white.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      race.isLive ? 'LIVE' : 'SKI',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      demo
                                          ? 'Coupe du monde · aperçu portail'
                                          : 'Coupe du monde · ski alpin',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: SalonTheme.sandDim,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: onClose,
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                              child: Column(
                                children: [
                                  Text(
                                    race.place,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: SalonTheme.text,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${race.disciplineLabel} · ${race.genderShort == 'F' ? 'Femmes' : 'Hommes'}',
                                    style: const TextStyle(
                                      color: SalonTheme.sand,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    race.statusLabel,
                                    style: TextStyle(
                                      color: race.isLive
                                          ? SalonTheme.on
                                          : SalonTheme.muted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1, color: Color(0x22FFFFFF)),
                            Expanded(child: _body()),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Text(
                                'Source : FIS',
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  color: SalonTheme.muted,
                                  fontSize: 11,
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
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (race.results.isEmpty) {
      return Center(
        child: Text(
          race.isLive
              ? 'Course en cours — le classement s’affiche dès qu’il est publié.'
              : 'Pas encore de classement.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: SalonTheme.muted, fontSize: 14),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      itemCount: race.results.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (_, i) {
        final r = race.results[i];
        final swiss = r.nation.toUpperCase() == 'SUI';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: swiss
                ? SalonTheme.on.withValues(alpha: 0.12)
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '${r.rank}',
                  style: TextStyle(
                    color: swiss ? SalonTheme.on : SalonTheme.sand,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  r.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: SalonTheme.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                r.nation,
                style: const TextStyle(color: SalonTheme.muted, fontSize: 12),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 72,
                child: Text(
                  r.gap.isNotEmpty ? r.gap : r.time,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: SalonTheme.text,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
