import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/swiss_national_service.dart';
import '../theme.dart';

enum LiveTickerKind { ls, hockey, swiss }

/// Popup live : score + ticker réel (buts / cartons / pénalités).
class LiveMatchTickerOverlay extends StatelessWidget {
  const LiveMatchTickerOverlay({
    super.key,
    required this.kind,
    required this.onClose,
    this.ls,
    this.hockey,
    this.swiss,
    this.hockeyEvents = const [],
    this.loading = false,
    this.error,
    this.demo = false,
  });

  final LiveTickerKind kind;
  final VoidCallback onClose;
  final LsMatch? ls;
  final HockeyMatch? hockey;
  final SwissNationalLiveMatch? swiss;
  final List<HockeyTickerEvent> hockeyEvents;
  final bool loading;
  final String? error;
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
              constraints: const BoxConstraints(maxWidth: 920, maxHeight: 620),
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
                            _Header(
                              kind: kind,
                              ls: ls,
                              hockey: hockey,
                              swiss: swiss,
                              demo: demo,
                              onClose: onClose,
                            ),
                            const Divider(height: 1, color: Color(0x22FFFFFF)),
                            Expanded(child: _body()),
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
    if (loading && _eventsEmpty) {
      return const Center(
        child: Text(
          'Chargement du ticker…',
          style: TextStyle(color: SalonTheme.muted, fontSize: 15),
        ),
      );
    }
    if ((error ?? '').trim().isNotEmpty && _eventsEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: SalonTheme.danger, fontSize: 14),
          ),
        ),
      );
    }
    final rows = _rows();
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            kind == LiveTickerKind.swiss
                ? 'Score et chrono en direct. Le détail des actions n’est pas fourni pour ce match.'
                : 'Pas encore d’action — le ticker se met à jour en direct.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: SalonTheme.muted, fontSize: 14),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) => rows[i],
    );
  }

  bool get _eventsEmpty {
    switch (kind) {
      case LiveTickerKind.ls:
        final m = ls;
        if (m == null) return true;
        return m.goalEvents.isEmpty &&
            m.cardEvents.isEmpty &&
            m.substitutionEvents.isEmpty;
      case LiveTickerKind.hockey:
        return hockeyEvents.isEmpty;
      case LiveTickerKind.swiss:
        return true;
    }
  }

  List<Widget> _rows() {
    switch (kind) {
      case LiveTickerKind.ls:
        return _lsRows(ls);
      case LiveTickerKind.hockey:
        return [
          for (final e in hockeyEvents.reversed)
            _TickerRow(
              clock: e.clockLabel,
              badge: e.kindLabel,
              accent: e.kind == 'goal'
                  ? SalonTheme.on
                  : (e.kind == 'foul' ? SalonTheme.danger : SalonTheme.sand),
              title: e.playerName,
              subtitle: [
                e.isHome
                    ? (hockey?.homeShort.isNotEmpty == true
                        ? hockey!.homeShort
                        : hockey?.homeName ?? '')
                    : (hockey?.awayShort.isNotEmpty == true
                        ? hockey!.awayShort
                        : hockey?.awayName ?? ''),
                if (e.assistName.isNotEmpty) 'passe ${e.assistName}',
                if (e.scoreLabel.isNotEmpty) e.scoreLabel,
              ].where((s) => s.trim().isNotEmpty).join(' · '),
            ),
        ];
      case LiveTickerKind.swiss:
        return const [];
    }
  }

  List<Widget> _lsRows(LsMatch? m) {
    if (m == null) return const [];
    final items = <_LsTickerItem>[];
    for (final g in m.goalEvents) {
      items.add(
        _LsTickerItem(
          sort: _lsMinuteSort(g.minute),
          row: _TickerRow(
            clock: g.minute.isEmpty ? '—' : "${g.minute}'",
            badge: g.kindLabel,
            accent: SalonTheme.on,
            title: g.scorerName,
            subtitle: [
              g.teamName,
              if (g.assistName.isNotEmpty) 'passe ${g.assistName}',
              if (g.scoreLabel.isNotEmpty) g.scoreLabel,
            ].where((s) => s.trim().isNotEmpty).join(' · '),
          ),
        ),
      );
    }
    for (final c in m.cardEvents) {
      if (c.isCancelled) continue;
      items.add(
        _LsTickerItem(
          sort: _lsMinuteSort(c.minute),
          row: _TickerRow(
            clock: c.minute.isEmpty ? '—' : "${c.minute}'",
            badge: c.kindLabel,
            accent: c.isRed ? SalonTheme.danger : const Color(0xFFE8C84A),
            title: c.playerName,
            subtitle: [
              c.teamName,
              if (c.reason.isNotEmpty) c.reason,
            ].where((s) => s.trim().isNotEmpty).join(' · '),
          ),
        ),
      );
    }
    for (final s in m.substitutionEvents) {
      items.add(
        _LsTickerItem(
          sort: _lsMinuteSort(s.minute),
          row: _TickerRow(
            clock: s.minute.isEmpty ? '—' : "${s.minute}'",
            badge: 'CHANGEMENT',
            accent: SalonTheme.sand,
            title: s.playerOn.isEmpty ? s.playerOff : '${s.playerOn} ← ${s.playerOff}',
            subtitle: s.teamName,
          ),
        ),
      );
    }
    items.sort((a, b) => b.sort.compareTo(a.sort));
    return [for (final i in items) i.row];
  }
}

class _LsTickerItem {
  const _LsTickerItem({required this.sort, required this.row});
  final int sort;
  final Widget row;
}

int _lsMinuteSort(String minute) {
  final m = RegExp(r'(\d+)').firstMatch(minute);
  if (m == null) return 0;
  final base = int.tryParse(m.group(1)!) ?? 0;
  final extra = RegExp(r'\+(\d+)').firstMatch(minute);
  final add = extra == null ? 0 : (int.tryParse(extra.group(1)!) ?? 0);
  return base * 10 + add;
}

class _Header extends StatelessWidget {
  const _Header({
    required this.kind,
    required this.onClose,
    required this.demo,
    this.ls,
    this.hockey,
    this.swiss,
  });

  final LiveTickerKind kind;
  final VoidCallback onClose;
  final bool demo;
  final LsMatch? ls;
  final HockeyMatch? hockey;
  final SwissNationalLiveMatch? swiss;

  @override
  Widget build(BuildContext context) {
    final home = switch (kind) {
      LiveTickerKind.ls => ls?.homeLabel ?? 'DOM',
      LiveTickerKind.hockey =>
        (hockey?.homeShort.isNotEmpty == true)
            ? hockey!.homeShort
            : (hockey?.homeName ?? 'DOM'),
      LiveTickerKind.swiss => swiss?.homeShort ?? 'SUI',
    };
    final away = switch (kind) {
      LiveTickerKind.ls => ls?.awayLabel ?? 'EXT',
      LiveTickerKind.hockey =>
        (hockey?.awayShort.isNotEmpty == true)
            ? hockey!.awayShort
            : (hockey?.awayName ?? 'EXT'),
      LiveTickerKind.swiss => swiss?.awayShort ?? 'ADV',
    };
    final score = switch (kind) {
      LiveTickerKind.ls => ls?.hasScore == true ? ls!.scoreLabel : '–',
      LiveTickerKind.hockey =>
        hockey?.hasScore == true ? hockey!.scoreLabel : '–',
      LiveTickerKind.swiss => swiss?.scoreLabel ?? '–',
    };
    final clock = switch (kind) {
      LiveTickerKind.ls => ls?.liveClockLabel ?? '',
      LiveTickerKind.hockey => [
          hockey?.livePeriodLabel ?? '',
          hockey?.liveClockLabel ?? '',
        ].where((s) => s.trim().isNotEmpty).join(' · '),
      LiveTickerKind.swiss => swiss?.clockLabel ?? '',
    };
    final comp = switch (kind) {
      LiveTickerKind.ls => ls?.competition ?? 'Lausanne-Sport',
      LiveTickerKind.hockey => hockey?.competition.isNotEmpty == true
          ? hockey!.competition
          : 'National League',
      LiveTickerKind.swiss => swiss?.competition ?? 'Suisse',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xE0C62828),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'LIVE',
                  style: TextStyle(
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
                  demo ? '$comp · aperçu portail' : comp,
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
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  home,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: SalonTheme.text,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  score,
                  style: const TextStyle(
                    color: SalonTheme.on,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  away,
                  style: const TextStyle(
                    color: SalonTheme.text,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (clock.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              clock,
              style: const TextStyle(
                color: SalonTheme.sand,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TickerRow extends StatelessWidget {
  const _TickerRow({
    required this.clock,
    required this.badge,
    required this.accent,
    required this.title,
    required this.subtitle,
  });

  final String clock;
  final String badge;
  final Color accent;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              clock,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              badge,
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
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
                if (subtitle.trim().isNotEmpty)
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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

/// Données démo portail — LS en direct.
LsMatch demoLiveLsMatch() {
  final now = DateTime.now();
  return LsMatch(
    id: 'demo-ls-live',
    competition: 'Super League',
    date: now,
    kickoff:
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
    venue: 'La Tuilière',
    homeTeam: 'FC Lausanne-Sport',
    awayTeam: 'FC Sion',
    status: 'LIVE',
    homeScore: 2,
    awayScore: 1,
    isLive: true,
    homeShort: 'LS',
    awayShort: 'SIO',
    officialClock: "67'",
    goalEvents: const [
      LsGoalEvent(
        id: 'g1',
        minute: '12',
        scorerName: 'F. Mollet',
        teamName: 'FC Lausanne-Sport',
        isHomeClub: true,
        homeScore: 1,
        awayScore: 0,
      ),
      LsGoalEvent(
        id: 'g2',
        minute: '34',
        scorerName: 'A. Grgic',
        teamName: 'FC Sion',
        isHomeClub: false,
        homeScore: 1,
        awayScore: 1,
      ),
      LsGoalEvent(
        id: 'g3',
        minute: '61',
        scorerName: 'N. Kukuruzovic',
        teamName: 'FC Lausanne-Sport',
        isHomeClub: true,
        assistName: 'F. Mollet',
        homeScore: 2,
        awayScore: 1,
      ),
    ],
    cardEvents: const [
      LsCardEvent(
        id: 'c1',
        minute: '28',
        type: 'YC',
        playerName: 'B. Ligue',
        teamName: 'FC Sion',
        isHomeClub: false,
      ),
      LsCardEvent(
        id: 'c2',
        minute: '55',
        type: 'YC',
        playerName: 'M. Poaty',
        teamName: 'FC Lausanne-Sport',
        isHomeClub: true,
      ),
    ],
    substitutionEvents: const [
      LsSubEvent(
        id: 's1',
        minute: '70',
        playerOn: 'B. Lekoueiry',
        playerOff: 'F. Mollet',
        teamName: 'FC Lausanne-Sport',
        isHomeClub: true,
      ),
    ],
  );
}

HockeyMatch demoLiveHockeyMatch() {
  final now = DateTime.now();
  return HockeyMatch(
    id: 'demo-fri-live',
    date: now,
    homeName: 'Fribourg-Gottéron',
    awayName: 'HC Davos',
    homeShort: 'FRI',
    awayShort: 'HCD',
    status: 'live',
    homeScore: 3,
    awayScore: 2,
    competition: 'NL',
    officialPeriod: 'P3',
    officialClock: "8' restant",
    gameTimeMinutes: 52,
  );
}

List<HockeyTickerEvent> demoLiveHockeyTicker() => const [
      HockeyTickerEvent(
        kind: 'goal',
        timeSec: 412,
        playerName: 'Christoph Bertschy',
        isHome: true,
        period: 1,
        assistName: 'Wallmark',
        homeScore: 1,
        awayScore: 0,
      ),
      HockeyTickerEvent(
        kind: 'foul',
        timeSec: 980,
        playerName: 'Jan Dorthe',
        isHome: true,
        period: 2,
        foulMinutes: 2,
        homeScore: 1,
        awayScore: 1,
      ),
      HockeyTickerEvent(
        kind: 'goal',
        timeSec: 1544,
        playerName: 'Killian Mottet',
        isHome: false,
        period: 2,
        homeScore: 1,
        awayScore: 2,
      ),
      HockeyTickerEvent(
        kind: 'goal',
        timeSec: 2210,
        playerName: 'Nathan Marchon',
        isHome: true,
        period: 3,
        homeScore: 2,
        awayScore: 2,
      ),
      HockeyTickerEvent(
        kind: 'goal',
        timeSec: 2688,
        playerName: 'Marcus Sörensen',
        isHome: true,
        period: 3,
        assistName: 'Bertschy',
        homeScore: 3,
        awayScore: 2,
      ),
    ];
