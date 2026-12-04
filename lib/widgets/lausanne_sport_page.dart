import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../models.dart';
import '../services/ls_match_service.dart';
import '../services/team_logo_cache.dart';
import '../theme.dart';
import 'chrome.dart';

/// Page Lausanne-Sport native (API officielle) — sans capture web externe.
class LausanneSportPage extends StatefulWidget {
  const LausanneSportPage({
    super.key,
    this.seedMatches = const [],
  });

  final List<LsMatch> seedMatches;

  @override
  State<LausanneSportPage> createState() => _LausanneSportPageState();
}

class _LausanneSportPageState extends State<LausanneSportPage> {
  final _ls = LsMatchService();
  List<LsMatch> _upcoming = const [];
  List<LsMatch> _recent = const [];
  LsMatch? _today;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _upcoming = widget.seedMatches;
    unawaited(_reload());
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final upcoming = await _ls.fetch();
      final today = await _ls.fetchTodayMatch();
      final season = await _fetchSeason();
      final now = DateTime.now();
      final recent = season
          .where((m) => m.date.isBefore(now) && (m.isFinished || m.hasScore))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      if (!mounted) return;
      setState(() {
        _upcoming = upcoming.isNotEmpty ? upcoming : widget.seedMatches;
        _today = today;
        _recent = recent.take(6).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
        if (_upcoming.isEmpty) _upcoming = widget.seedMatches;
      });
    }
  }

  Future<List<LsMatch>> _fetchSeason() async {
    final uri = Uri.parse(LsMatchService.apiBase).replace(queryParameters: {
      'filter[soccerClubId]': LsMatchService.clubId,
      'filter[leagueWide]': 'true',
      'filter[season.name][]': LsMatchService.currentSeason(),
      'isDetailed': '1',
      'page[number]': '0',
      'page[size]': '40',
      'sort': '-date',
    });
    final res = await http
        .get(
          uri,
          headers: const {
            'User-Agent': 'SalonKiosk/1.0 (+local; Lausanne-Sport fixtures)',
            'Accept': 'application/vnd.api+json',
            'Accept-Language': 'fr-CH,fr;q=0.9',
          },
        )
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) return const [];
    return _ls.parseApiJson(res.body, upcomingOnly: false);
  }

  @override
  Widget build(BuildContext context) {
    final next = _today ?? (_upcoming.isNotEmpty ? _upcoming.first : null);

    return GlassCard(
      glow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4C39A).withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.sports_soccer_rounded,
                    color: Color(0xFFE4C39A),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FC Lausanne-Sport',
                        style: TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          fontSize: 20,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'Calendrier & scores · données officielles',
                        style: TextStyle(color: SalonTheme.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: _loading ? null : _reload,
                  icon: const Icon(Icons.refresh_rounded, color: Color(0xFFE4C39A)),
                  tooltip: 'Actualiser',
                ),
              ],
            ),
          ),
          if (_loading && next == null)
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(color: Color(0xFFE4C39A)),
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                children: [
                  if (_error != null && next == null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'Erreur : $_error',
                        style: const TextStyle(color: Color(0xFFE08A78), fontSize: 13),
                      ),
                    ),
                  if (next != null) ...[
                    const _SectionLabel('Prochain / aujourd’hui'),
                    const SizedBox(height: 8),
                    _HeroMatchCard(match: next),
                    const SizedBox(height: 16),
                  ],
                  const _SectionLabel('À venir'),
                  const SizedBox(height: 8),
                  if (_upcoming.isEmpty)
                    Text(
                      'Aucun match à venir pour le moment.',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.55)),
                    )
                  else
                    ..._upcoming.take(8).map(
                          (m) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _MatchTile(match: m),
                          ),
                        ),
                  if (_recent.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const _SectionLabel('Résultats récents'),
                    const SizedBox(height: 8),
                    ..._recent.map(
                      (m) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _MatchTile(match: m, showScore: true),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.45),
        fontSize: 11,
        letterSpacing: 1.1,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _HeroMatchCard extends StatelessWidget {
  const _HeroMatchCard({required this.match});
  final LsMatch match;

  @override
  Widget build(BuildContext context) {
    final live = match.isLive;
    final when = LsMatchService.formatChipDate(match.date);
    final comp = LsMatchService.shortCompetition(match.competition);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            const Color(0xFFE4C39A).withValues(alpha: 0.18),
            Colors.white.withValues(alpha: 0.04),
          ],
        ),
        border: Border.all(
          color: live
              ? const Color(0xFF8FCF9A).withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (live)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF8FCF9A).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(
                      color: Color(0xFF8FCF9A),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Text(
                  '$when · ${match.kickoff}',
                  style: const TextStyle(color: SalonTheme.muted, fontSize: 13),
                ),
              const Spacer(),
              Text(
                comp,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _TeamBlock(
                  name: match.homeLabel,
                  logo: match.homeLogoUrl,
                  team: match.homeTeam,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  match.hasScore ? '${match.homeScore} – ${match.awayScore}' : 'VS',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                    fontFamily: SalonTheme.displayFont,
                  ),
                ),
              ),
              Expanded(
                child: _TeamBlock(
                  name: match.awayLabel,
                  logo: match.awayLogoUrl,
                  team: match.awayTeam,
                ),
              ),
            ],
          ),
          if (match.venue.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              match.venue,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.45), fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.match, this.showScore = false});
  final LsMatch match;
  final bool showScore;

  @override
  Widget build(BuildContext context) {
    final when = LsMatchService.formatShortDate(match.date);
    final score =
        match.hasScore ? '${match.homeScore}–${match.awayScore}' : match.kickoff;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            child: Text(
              when,
              style: const TextStyle(color: SalonTheme.muted, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              '${match.homeLabel}  –  ${match.awayLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Text(
            showScore || match.hasScore ? score : match.kickoff,
            style: TextStyle(
              color: match.isLive ? const Color(0xFF8FCF9A) : const Color(0xFFE4C39A),
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamBlock extends StatelessWidget {
  const _TeamBlock({
    required this.name,
    required this.logo,
    required this.team,
  });

  final String name;
  final String logo;
  final String team;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: FutureBuilder<ImageProvider?>(
            future: TeamLogoCache.resolve(teamName: team, remoteUrl: logo),
            builder: (context, snap) {
              final provider = snap.data;
              if (provider != null) {
                return Image(image: provider, fit: BoxFit.contain);
              }
              if (logo.isNotEmpty) {
                return Image.network(
                  logo,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => _fallback(),
                );
              }
              return _fallback();
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _fallback() =>
      Icon(Icons.shield_outlined, color: Colors.white.withValues(alpha: 0.35));
}
