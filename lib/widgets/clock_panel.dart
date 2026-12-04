import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/ls_match_service.dart';
import '../services/team_logo_cache.dart';
import '../theme.dart';
import 'chrome.dart';

class ClockPanel extends StatelessWidget {
  const ClockPanel({
    super.key,
    required this.now,
    this.party,
    this.partyError,
    this.onPartyTap,
    this.matches = const [],
    this.matchError,
    this.aboveClock,
    this.showSeconds = true,
    this.showParty = true,
    this.showMatches = true,
  });

  final DateTime now;
  final PartySnapshot? party;
  final String? partyError;
  final VoidCallback? onPartyTap;
  final List<LsMatch> matches;
  final String? matchError;
  final Widget? aboveClock;
  final bool showSeconds;
  final bool showParty;
  final bool showMatches;

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm').format(now);
    final seconds = DateFormat('ss').format(now);
    final date = DateFormat('EEEE d MMMM', 'fr_FR').format(now);

    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showMatches) ...[
            _LsMatchesList(
              matches: matches,
              error: matchError,
            ),
            const SizedBox(height: 8),
          ],
          if (showParty)
            _PartyChip(
              party: party,
              error: partyError,
              onTap: onPartyTap,
            ),
          const Spacer(),
          if (aboveClock != null) ...[
            aboveClock!,
            const SizedBox(height: 16),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  time,
                  style: Theme.of(context).textTheme.displayLarge?.copyWith(
                        fontSize: 88,
                        letterSpacing: -3.6,
                        fontWeight: FontWeight.w200,
                        height: 0.9,
                        shadows: [
                          Shadow(
                            color: SalonTheme.sand.withValues(alpha: 0.12),
                            blurRadius: 28,
                          ),
                        ],
                      ),
                ),
                if (showSeconds)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 14),
                    child: Text(
                      seconds,
                      style: TextStyle(
                        fontFamily: SalonTheme.displayFont,
                        fontFamilyFallback: SalonTheme.fontFallbacks,
                        fontSize: 22,
                        fontWeight: FontWeight.w300,
                        color: SalonTheme.sand.withValues(alpha: 0.55),
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Hairline(horizontal: true),
          const SizedBox(height: 8),
          Text(
            date.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 2.4,
              color: SalonTheme.sandDim,
            ),
          ),
        ],
      ),
    );
  }
}

/// Liste compacte des 4 prochains matchs (plus de bouton / dialogue).
class _LsMatchesList extends StatelessWidget {
  const _LsMatchesList({
    required this.matches,
    required this.error,
  });

  final List<LsMatch> matches;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final upcoming = matches.take(4).toList();
    final hasError = error != null && upcoming.isEmpty;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: SalonTheme.radiusMd,
        border: Border.all(
          color: SalonTheme.sand.withValues(alpha: 0.16),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            SalonTheme.bgSoft.withValues(alpha: 0.45),
            SalonTheme.bg.withValues(alpha: 0.35),
          ],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.sports_soccer,
                  size: 16,
                  color: hasError ? SalonTheme.danger : SalonTheme.sand,
                ),
                const SizedBox(width: 8),
                const Text(
                  'LAUSANNE-SPORT',
                  style: TextStyle(
                    fontFamily: SalonTheme.uiFont,
                    fontFamilyFallback: SalonTheme.fontFallbacks,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.8,
                    color: SalonTheme.sandDim,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (hasError)
              const Text(
                'Matchs indisponibles',
                style: TextStyle(
                  color: SalonTheme.danger,
                  fontSize: 12,
                ),
              )
            else if (upcoming.isEmpty)
              const Text(
                'Chargement…',
                style: TextStyle(color: SalonTheme.muted, fontSize: 12),
              )
            else
              for (var i = 0; i < upcoming.length; i++) ...[
                if (i > 0) const SizedBox(height: 5),
                _LsMatchRow(match: upcoming[i], emphasize: i == 0),
              ],
          ],
        ),
      ),
    );
  }
}

class _LsMatchRow extends StatelessWidget {
  const _LsMatchRow({required this.match, this.emphasize = false});

  final LsMatch match;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final isToday = match.date.year == now.year &&
        match.date.month == now.month &&
        match.date.day == now.day;
    final accent = isToday || emphasize ? SalonTheme.sand : SalonTheme.muted;
    final comp = LsMatchService.shortCompetition(match.competition);

    return Row(
      children: [
        SizedBox(
          width: 44,
          child: Text(
            LsMatchService.formatShortDate(match.date),
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ),
        _MiniTeamLogo(
          teamName: match.homeTeam,
          remoteUrl: match.homeLogoUrl,
          fallback: match.homeLabel,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Text(
            '–',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.35),
              fontSize: 10,
            ),
          ),
        ),
        _MiniTeamLogo(
          teamName: match.awayTeam,
          remoteUrl: match.awayLogoUrl,
          fallback: match.awayLabel,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            match.shortOpponent,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontSize: emphasize ? 13 : 12,
              fontWeight: emphasize ? FontWeight.w600 : FontWeight.w500,
              color: SalonTheme.text,
            ),
          ),
        ),
        if (comp.isNotEmpty) ...[
          Text(
            comp,
            style: const TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontSize: 10,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.4,
              color: SalonTheme.sandDim,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Text(
          match.kickoff,
          style: TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: accent,
          ),
        ),
      ],
    );
  }
}

class _MiniTeamLogo extends StatefulWidget {
  const _MiniTeamLogo({
    required this.teamName,
    required this.remoteUrl,
    required this.fallback,
  });

  final String teamName;
  final String remoteUrl;
  final String fallback;

  @override
  State<_MiniTeamLogo> createState() => _MiniTeamLogoState();
}

class _MiniTeamLogoState extends State<_MiniTeamLogo> {
  ImageProvider? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _MiniTeamLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.teamName != widget.teamName ||
        oldWidget.remoteUrl != widget.remoteUrl) {
      _load();
    }
  }

  Future<void> _load() async {
    final provider = await TeamLogoCache.resolve(
      teamName: widget.teamName,
      remoteUrl: widget.remoteUrl,
    );
    if (!mounted) return;
    setState(() => _image = provider);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 20,
      height: 20,
      child: _image != null
          ? Image(
              image: _image!,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              errorBuilder: (_, __, ___) => _fallback(),
            )
          : _fallback(),
    );
  }

  Widget _fallback() {
    final label = widget.fallback.trim().isEmpty
        ? '?'
        : widget.fallback.substring(0, 1).toUpperCase();
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: 0.1),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 9),
      ),
    );
  }
}

class _PartyChip extends StatelessWidget {
  const _PartyChip({
    required this.party,
    required this.error,
    required this.onTap,
  });

  final PartySnapshot? party;
  final String? error;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final title = party?.partyName ?? 'Fête';
    final count = party?.guestCount;
    final label = error != null
        ? 'Invités indisponibles'
        : (count == null ? 'Chargement invités…' : '$count invités');

    return Material(
      color: SalonTheme.bg.withValues(alpha: 0.4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: SalonTheme.line.withValues(alpha: 0.55),
          width: 0.8,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.celebration_outlined,
                color: error != null ? SalonTheme.danger : SalonTheme.sand,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SalonTheme.text,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      label,
                      style: TextStyle(
                        color: error != null
                            ? SalonTheme.danger
                            : SalonTheme.muted,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: SalonTheme.muted),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showPartyDetailsDialog(
  BuildContext context, {
  required PartySnapshot? party,
  String? error,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: const Color(0xFF151922),
        title: Text(
          party?.partyName ?? 'Fête',
          style: const TextStyle(color: SalonTheme.text),
        ),
        content: SizedBox(
          width: 420,
          child: party == null
              ? Text(
                  error ?? 'Pas encore de données.',
                  style: const TextStyle(color: SalonTheme.muted),
                )
              : SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        party.partyName,
                        style: const TextStyle(
                          color: SalonTheme.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        [
                          if (party.partyDate != null)
                            DateFormat('EEEE d MMMM yyyy', 'fr_FR')
                                .format(party.partyDate!),
                          '${party.guestCount} participants',
                          if (party.blacklist.isNotEmpty)
                            '${party.blacklistCount} blacklist',
                        ].join(' · '),
                        style: const TextStyle(color: SalonTheme.muted),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Participants',
                        style: TextStyle(
                          color: SalonTheme.sand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final g in party.guests)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '${g.firstName} ${g.lastName}'.trim(),
                            style: const TextStyle(color: SalonTheme.text),
                          ),
                        ),
                      if (party.blacklist.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Blacklist',
                          style: TextStyle(
                            color: SalonTheme.danger,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final g in party.blacklist)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              '${g.firstName} ${g.lastName}'.trim(),
                              style: const TextStyle(color: SalonTheme.muted),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Fermer'),
          ),
        ],
      );
    },
  );
}
