import 'package:salon/services/ls_match_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parseApiJson lit les 4 prochains matchs', () {
    const sample = '''
{
  "meta": {"total": 2},
  "data": [
    {
      "id": 66,
      "status": "NOT STARTED",
      "isLiveMatch": false,
      "date": "2026-10-18 14:00:00",
      "arenaName": "Sportanlage Gründenmoos",
      "homeClub": {"id": 19, "name": "FC Winkeln St. Gallen", "shortName": "WSG"},
      "guestClub": {"id": 1, "name": "FC Lausanne-Sport", "shortName": "LS"},
      "soccerLeague": {
        "translations": [{"name": "Schweizer Cup"}]
      }
    },
    {
      "id": 52,
      "status": "LIVE",
      "isLiveMatch": true,
      "regularTimeHome": 1,
      "regularTimeGuest": 2,
      "date": "2026-10-25 16:30:00",
      "arenaName": "Stade de Tourbillon",
      "homeClub": {"id": 11, "name": "FC Sion", "shortName": "SIO"},
      "guestClub": {"id": 1, "name": "FC Lausanne-Sport", "shortName": "LS"},
      "soccerLeague": {
        "translations": [{"name": "Brack Super League"}]
      }
    }
  ]
}
''';
    final matches = LsMatchService().parseApiJson(sample);
    expect(matches.length, 2);
    expect(matches.first.awayTeam, 'FC Lausanne-Sport');
    expect(matches.first.kickoff, '14:00');
    expect(matches.first.isHome, isFalse);
    expect(matches.first.competition, 'Schweizer Cup');
    expect(matches[1].homeTeam, 'FC Sion');
    expect(matches[1].kickoff, '16:30');
    expect(matches[1].isLive, isTrue);
    expect(matches[1].homeScore, 1);
    expect(matches[1].awayScore, 2);
    expect(matches[1].scoreLabel, '1 – 2');
  });

  test('currentSeason bascule en juillet', () {
    expect(
      LsMatchService.currentSeason(DateTime(2026, 10, 15)),
      '2026/2027',
    );
    expect(
      LsMatchService.currentSeason(DateTime(2026, 6, 1)),
      '2025/2026',
    );
  });
}
