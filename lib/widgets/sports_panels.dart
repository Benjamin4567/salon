import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models.dart';
import '../services/ls_match_service.dart';
import '../services/team_logo_cache.dart';
import '../theme.dart';
import 'chrome.dart';

const double _rowH = 28;
const double _headerH = 26;
const EdgeInsets _cardPadding = EdgeInsets.fromLTRB(14, 12, 14, 10);

/// Carte verre commune : titre + icône, contenu qui remplit la hauteur dispo.
class _SportsCard extends StatelessWidget {
  const _SportsCard({
    required this.title,
    required this.icon,
    required this.hasError,
    required this.body,
    this.onOpen,
  });

  final String title;
  final IconData icon;
  final bool hasError;
  final Widget body;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onOpen,
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: _headerH - 6,
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: hasError ? SalonTheme.danger : SalonTheme.sand,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.8,
                      color: SalonTheme.sandDim,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: body),
        ],
      ),
    );
  }
}

/// Style unique adversaire LS / hockey (même corps, même graisse).
TextStyle _opponentNameStyle({bool emphasize = false}) {
  return TextStyle(
    fontFamily: SalonTheme.uiFont,
    fontFamilyFallback: SalonTheme.fontFallbacks,
    fontSize: 12,
    fontWeight: emphasize ? FontWeight.w600 : FontWeight.w500,
    color: SalonTheme.text,
    height: 1.1,
  );
}

TextStyle _opponentCompStyle() {
  return TextStyle(
    fontFamily: SalonTheme.uiFont,
    fontFamilyFallback: SalonTheme.fontFallbacks,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    color: Colors.white.withValues(alpha: 0.4),
    height: 1.1,
  );
}

Widget _statusText(String text, {bool error = false}) {
  return Align(
    alignment: Alignment.topLeft,
    child: Text(
      text,
      style: TextStyle(
        fontFamily: SalonTheme.uiFont,
        fontFamilyFallback: SalonTheme.fontFallbacks,
        color: error ? SalonTheme.danger : SalonTheme.muted,
        fontSize: 12,
      ),
    ),
  );
}

String _shortDate(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = day.difference(today).inDays;
  if (diff == 0) return 'Auj.';
  if (diff == 1) return 'Dem.';
  return DateFormat('d MMM', 'fr_FR').format(d);
}

/// Nombre de lignes qui tiennent dans [height] (au moins 1).
int _fit(double height, int available, {int max = 99}) {
  final cap = available < max ? available : max;
  if (!height.isFinite) return cap;
  final n = (height / _rowH).floor();
  if (n < 1) return 1;
  return n > cap ? cap : n;
}

// ---------------------------------------------------------------------------
// Lausanne-Sport
// ---------------------------------------------------------------------------

class LsFixturesPanel extends StatelessWidget {
  const LsFixturesPanel({
    super.key,
    required this.matches,
    required this.error,
    this.maxRows = 6,
    this.onOpen,
    this.onLiveMatch,
  });

  final List<LsMatch> matches;
  final String? error;
  final int maxRows;
  final VoidCallback? onOpen;
  final ValueChanged<LsMatch>? onLiveMatch;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null && matches.isEmpty;
    return _SportsCard(
      title: 'LAUSANNE-SPORT',
      icon: Icons.sports_soccer,
      hasError: hasError,
      onOpen: onOpen,
      body: hasError
          ? _statusText('Matchs indisponibles', error: true)
          : matches.isEmpty
              ? _statusText('Chargement…')
              : LayoutBuilder(
                  builder: (context, c) {
                    final count = _fit(c.maxHeight, matches.length, max: maxRows);
                    final shown = matches.take(count).toList();
                    return ClipRect(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < shown.length; i++)
                            SizedBox(
                              height: _rowH,
                              child: _LsMatchRow(
                                match: shown[i],
                                emphasize: i == 0,
                                onTap: shown[i].isLive && onLiveMatch != null
                                    ? () => onLiveMatch!(shown[i])
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class _LsMatchRow extends StatelessWidget {
  const _LsMatchRow({
    required this.match,
    this.emphasize = false,
    this.onTap,
  });

  final LsMatch match;
  final bool emphasize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent =
        match.isToday || match.isLive || emphasize ? SalonTheme.sand : SalonTheme.muted;
    final comp = LsMatchService.shortCompetition(match.competition);
    // Score dès qu’il existe (live ou terminé) — évite « Coupe 20:30 » à la place.
    final showScore = match.hasScore;

    final row = Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            LsMatchService.formatShortDate(match.date)
                .replaceFirst("Aujourd'hui", 'Auj.'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ),
        _TeamLogo(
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
        _TeamLogo(
          teamName: match.awayTeam,
          remoteUrl: match.awayLogoUrl,
          fallback: match.awayLabel,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                match.shortOpponent,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _opponentNameStyle(emphasize: emphasize),
              ),
              if (comp.isNotEmpty)
                Text(
                  comp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _opponentCompStyle(),
                ),
            ],
          ),
        ),
        SizedBox(
          width: 52,
          child: Text(
            showScore ? match.scoreLabel.replaceAll(' – ', '-') : match.kickoff,
            textAlign: TextAlign.right,
            maxLines: 1,
            style: TextStyle(
              fontFamily: SalonTheme.displayFont,
              fontSize: 13,
              fontWeight: showScore ? FontWeight.w500 : FontWeight.w400,
              color: match.isLive ? SalonTheme.on : accent,
            ),
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

class _TeamLogo extends StatefulWidget {
  const _TeamLogo({
    required this.teamName,
    required this.remoteUrl,
    required this.fallback,
  });

  final String teamName;
  final String remoteUrl;
  final String fallback;

  @override
  State<_TeamLogo> createState() => _TeamLogoState();
}

class _TeamLogoState extends State<_TeamLogo> {
  ImageProvider? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _TeamLogo oldWidget) {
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
        : widget.fallback.trim().substring(0, 1).toUpperCase();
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

// ---------------------------------------------------------------------------
// Fribourg-Gottéron
// ---------------------------------------------------------------------------

class HockeyFixturesPanel extends StatelessWidget {
  const HockeyFixturesPanel({
    super.key,
    required this.matches,
    required this.error,
    this.maxRows = 10,
    this.onOpen,
    this.onLiveMatch,
  });

  final List<HockeyMatch> matches;
  final String? error;
  final int maxRows;
  final VoidCallback? onOpen;
  final ValueChanged<HockeyMatch>? onLiveMatch;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null && matches.isEmpty;
    return _SportsCard(
      title: 'FRIBOURG-GOTTÉRON',
      icon: Icons.sports_hockey,
      hasError: hasError,
      onOpen: onOpen,
      body: hasError
          ? _statusText('Matchs indisponibles', error: true)
          : matches.isEmpty
              ? _statusText('Chargement…')
              : LayoutBuilder(
                  builder: (context, c) {
                    final count = _fit(c.maxHeight, matches.length, max: maxRows);
                    final shown = matches.take(count).toList();
                    return ClipRect(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < shown.length; i++)
                            SizedBox(
                              height: _rowH,
                              child: _HockeyRow(
                                match: shown[i],
                                emphasize: i == 0,
                                onTap: shown[i].isLive && onLiveMatch != null
                                    ? () => onLiveMatch!(shown[i])
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class _HockeyRow extends StatelessWidget {
  const _HockeyRow({
    required this.match,
    this.emphasize = false,
    this.onTap,
  });

  final HockeyMatch match;
  final bool emphasize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isToday = match.isToday;
    final accent =
        isToday || match.isLive || emphasize ? SalonTheme.sand : SalonTheme.muted;
    // Affiche le score dès qu’il existe (live / terminé) — comme LS.
    final showScore = match.hasScore && (match.isLive || match.isFinished);

    final frScore = match.isHome ? match.homeScore : match.awayScore;
    final oppScore = match.isHome ? match.awayScore : match.homeScore;
    var scoreColor = accent;
    if (match.isLive) {
      scoreColor = SalonTheme.on;
    } else if (showScore && frScore != null && oppScore != null) {
      scoreColor = frScore > oppScore ? SalonTheme.on : SalonTheme.danger;
    }
    final scoreText = showScore
        ? '$frScore–$oppScore${match.isShootout ? ' tab' : (match.isOvertime ? ' pr' : '')}'
        : match.kickoff;

    final homeLabel =
        match.homeShort.isNotEmpty ? match.homeShort : match.homeName;
    final awayLabel =
        match.awayShort.isNotEmpty ? match.awayShort : match.awayName;
    final comp = _shortHockeyCompetition(match.competition);

    final row = Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            _shortDate(match.date),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ),
        _TeamLogo(
          teamName: match.homeName,
          remoteUrl: match.homeLogoUrl,
          fallback: homeLabel,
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
        _TeamLogo(
          teamName: match.awayName,
          remoteUrl: match.awayLogoUrl,
          fallback: awayLabel,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                match.opponentName
                    .replaceFirst(RegExp(r'\s*\([A-Z]{3}\)$'), ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _opponentNameStyle(emphasize: emphasize),
              ),
              if (comp.isNotEmpty)
                Text(
                  comp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _opponentCompStyle(),
                ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        if (match.isLive)
          const Padding(
            padding: EdgeInsets.only(right: 5),
            child: Icon(Icons.circle, size: 7, color: SalonTheme.on),
          ),
        Text(
          scoreText,
          style: TextStyle(
            fontFamily: SalonTheme.displayFont,
            fontSize: 13,
            fontWeight: showScore ? FontWeight.w500 : FontWeight.w400,
            color: scoreColor,
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

String _shortHockeyCompetition(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return '';
  final lower = s.toLowerCase();
  if (lower == 'nl' || lower.contains('national')) return '';
  if (lower.startsWith('chl')) {
    // "CHL · Quarter-Finals" → "CHL"
    if (s.length <= 6) return 'CHL';
    return 'CHL';
  }
  return s.length > 10 ? '${s.substring(0, 9)}…' : s;
}

// ---------------------------------------------------------------------------
// Classements (National League + Super League)
// ---------------------------------------------------------------------------

class NlStandingsPanel extends StatelessWidget {
  const NlStandingsPanel({
    super.key,
    required this.rows,
    required this.error,
  });

  final List<NlStandingRow> rows;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null && rows.isEmpty;
    return _SportsCard(
      title: 'NATIONAL LEAGUE',
      icon: Icons.emoji_events_outlined,
      hasError: hasError,
      body: hasError
          ? _statusText('Classement indisponible', error: true)
          : rows.isEmpty
              ? _statusText('Chargement…')
              : _StandingsTable(rows: rows),
    );
  }
}

class SuperLeagueStandingsPanel extends StatelessWidget {
  const SuperLeagueStandingsPanel({
    super.key,
    required this.rows,
    required this.error,
  });

  final List<NlStandingRow> rows;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null && rows.isEmpty;
    return _SportsCard(
      title: 'SUPER LEAGUE',
      icon: Icons.sports_soccer,
      hasError: hasError,
      body: hasError
          ? _statusText('Classement indisponible', error: true)
          : rows.isEmpty
              ? _statusText('Chargement…')
              : _StandingsTable(rows: rows),
    );
  }
}

const double _standingsHeaderH = 18;
const double _standingsMaxRowH = 24;
const double _standingsMinRowH = 17;

/// Tableau de classement : toutes les lignes tiennent sans défilement quand
/// c'est possible (hauteur de ligne = espace dispo / nb lignes), sinon liste
/// défilante avec lignes compactes.
class _StandingsTable extends StatelessWidget {
  const _StandingsTable({required this.rows});

  final List<NlStandingRow> rows;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final available = c.maxHeight - _standingsHeaderH - 2;
        final ideal = rows.isEmpty || !available.isFinite
            ? _standingsMaxRowH
            : available / rows.length;
        final fits = ideal >= _standingsMinRowH;
        final rowH = fits
            ? (ideal > _standingsMaxRowH ? _standingsMaxRowH : ideal)
            : _standingsMinRowH;

        final list = ListView.builder(
          padding: EdgeInsets.zero,
          physics: fits
              ? const NeverScrollableScrollPhysics()
              : const BouncingScrollPhysics(),
          itemExtent: rowH,
          itemCount: rows.length,
          itemBuilder: (_, i) => _StandingsRow(row: rows[i], height: rowH),
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _StandingsHeader(),
            const SizedBox(height: 2),
            Expanded(child: list),
          ],
        );
      },
    );
  }
}

TextStyle _cellStyle({
  bool header = false,
  bool strong = false,
  Color? color,
  double? size,
}) =>
    TextStyle(
      fontFamily: SalonTheme.uiFont,
      fontFamilyFallback: SalonTheme.fontFallbacks,
      fontSize: size ?? (header ? 10 : 12),
      fontWeight: header || strong ? FontWeight.w600 : FontWeight.w500,
      letterSpacing: header ? 0.8 : null,
      color: color ?? (header ? SalonTheme.sandDim : SalonTheme.text),
      height: 1.1,
    );

class _StandingsHeader extends StatelessWidget {
  const _StandingsHeader();

  @override
  Widget build(BuildContext context) {
    Widget cell(String t, double w, {TextAlign align = TextAlign.right}) =>
        SizedBox(
          width: w,
          child: Text(t, textAlign: align, style: _cellStyle(header: true)),
        );
    return SizedBox(
      height: _standingsHeaderH,
      child: Row(
        children: [
          const SizedBox(width: 4),
          cell('#', 18, align: TextAlign.left),
          Expanded(
            child: Text('ÉQUIPE', style: _cellStyle(header: true)),
          ),
          cell('GP', 26),
          cell('+/−', 34),
          cell('PTS', 34),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _StandingsRow extends StatelessWidget {
  const _StandingsRow({required this.row, required this.height});

  final NlStandingRow row;
  final double height;

  /// Nom court si le nom complet est long (colonnes étroites).
  String get _label {
    final short = row.shortName.trim();
    if (row.name.length > 15 && short.isNotEmpty) return short;
    return row.name;
  }

  @override
  Widget build(BuildContext context) {
    final hl = row.isHighlight;
    final compact = height < 21;
    final size = compact ? 11.0 : 12.0;
    final color = hl ? SalonTheme.sand : SalonTheme.text;
    final gd = row.goalDiff > 0 ? '+${row.goalDiff}' : '${row.goalDiff}';
    final gdColor = row.goalDiff > 0
        ? SalonTheme.on.withValues(alpha: 0.9)
        : (row.goalDiff < 0
            ? SalonTheme.danger.withValues(alpha: 0.85)
            : SalonTheme.muted);

    Widget cell(String t, double w, TextStyle style) => SizedBox(
          width: w,
          child: Text(t, textAlign: TextAlign.right, style: style),
        );

    return Container(
      margin: EdgeInsets.symmetric(vertical: compact ? 0.5 : 1),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 5 : 7),
        color: hl ? SalonTheme.accent.withValues(alpha: 0.16) : Colors.transparent,
        border: hl
            ? Border.all(color: SalonTheme.accent.withValues(alpha: 0.35))
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            child: Text(
              '${row.rank}',
              style: _cellStyle(
                strong: hl,
                size: size,
                color: hl ? SalonTheme.sand : SalonTheme.sandDim,
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    _label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _cellStyle(strong: hl, size: size, color: color),
                  ),
                ),
                if (row.isLive)
                  const Padding(
                    padding: EdgeInsets.only(left: 5),
                    child: Icon(Icons.circle, size: 6, color: SalonTheme.on),
                  ),
              ],
            ),
          ),
          cell('${row.gamesPlayed}', 26,
              _cellStyle(size: size, color: SalonTheme.muted)),
          cell(gd, 34, _cellStyle(size: size, color: gdColor)),
          cell('${row.points}', 34,
              _cellStyle(size: size, strong: true, color: color)),
        ],
      ),
    );
  }
}

/// Coupe du monde de ski alpin.
class AlpineSkiPanel extends StatelessWidget {
  const AlpineSkiPanel({
    super.key,
    required this.races,
    required this.error,
    this.maxRows = 14,
    this.onLiveRace,
  });

  final List<AlpineSkiRace> races;
  final String? error;
  final int maxRows;
  final ValueChanged<AlpineSkiRace>? onLiveRace;

  @override
  Widget build(BuildContext context) {
    final hasError = error != null && races.isEmpty;
    return _SportsCard(
      title: 'SKI ALPIN',
      icon: Icons.downhill_skiing,
      hasError: hasError,
      body: hasError
          ? _statusText('Courses indisponibles', error: true)
          : races.isEmpty
              ? _statusText('Aucune course')
              : LayoutBuilder(
                  builder: (context, c) {
                    final count = _fit(c.maxHeight, races.length, max: maxRows);
                    final shown = races.take(count).toList();
                    return ClipRect(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < shown.length; i++)
                            SizedBox(
                              height: _rowH,
                              child: _AlpineSkiRow(
                                race: shown[i],
                                emphasize: i == 0,
                                onTap: shown[i].isLive && onLiveRace != null
                                    ? () => onLiveRace!(shown[i])
                                    : null,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class _AlpineSkiRow extends StatelessWidget {
  const _AlpineSkiRow({
    required this.race,
    this.emphasize = false,
    this.onTap,
  });

  final AlpineSkiRace race;
  final bool emphasize;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final accent = race.isToday || race.isLive || emphasize
        ? SalonTheme.sand
        : SalonTheme.muted;
    final row = Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(
            _shortDate(race.date),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontFamilyFallback: SalonTheme.fontFallbacks,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ),
        SizedBox(
          width: 36,
          child: Text(
            '${race.disciplineShort} ${race.genderShort}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: race.isLive ? SalonTheme.on : accent,
            ),
          ),
        ),
        Expanded(
          child: Text(
            race.place,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _opponentNameStyle(emphasize: emphasize || race.isLive),
          ),
        ),
        if (race.isLive)
          const Padding(
            padding: EdgeInsets.only(right: 5),
            child: Icon(Icons.circle, size: 7, color: SalonTheme.on),
          ),
        SizedBox(
          width: 108,
          child: Text(
            race.statusLabel,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: SalonTheme.displayFont,
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: race.isLive ? SalonTheme.on : accent,
            ),
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }
}

/// Page dédiée Sports — tout le contenu sportif en grand.
class SportsPage extends StatelessWidget {
  const SportsPage({
    super.key,
    required this.lsMatches,
    required this.lsError,
    required this.sslStandings,
    required this.sslError,
    required this.hockeyMatches,
    required this.hockeyError,
    required this.nlStandings,
    required this.nlError,
    this.skiRaces = const [],
    this.skiError,
    this.onLiveLs,
    this.onLiveHockey,
    this.onLiveSki,
  });

  final List<LsMatch> lsMatches;
  final String? lsError;
  final List<NlStandingRow> sslStandings;
  final String? sslError;
  final List<HockeyMatch> hockeyMatches;
  final String? hockeyError;
  final List<NlStandingRow> nlStandings;
  final String? nlError;
  final List<AlpineSkiRace> skiRaces;
  final String? skiError;
  final ValueChanged<LsMatch>? onLiveLs;
  final ValueChanged<HockeyMatch>? onLiveHockey;
  final ValueChanged<AlpineSkiRace>? onLiveSki;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 5,
                child: LsFixturesPanel(
                  matches: lsMatches,
                  error: lsError,
                  maxRows: 10,
                  onLiveMatch: onLiveLs,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                flex: 7,
                child: SuperLeagueStandingsPanel(
                  rows: sslStandings,
                  error: sslError,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 5,
                child: HockeyFixturesPanel(
                  matches: hockeyMatches,
                  error: hockeyError,
                  maxRows: 12,
                  onLiveMatch: onLiveHockey,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                flex: 7,
                child: NlStandingsPanel(
                  rows: nlStandings,
                  error: nlError,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: AlpineSkiPanel(
            races: skiRaces,
            error: skiError,
            maxRows: 16,
            onLiveRace: onLiveSki,
          ),
        ),
      ],
    );
  }
}
