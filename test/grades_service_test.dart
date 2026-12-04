import 'package:salon/services/grades_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('apiUrlFromSite appends api.php', () {
    expect(
      GradesService.apiUrlFromSite('https://dyndns.zonko.ch/apprentissage/'),
      'https://dyndns.zonko.ch/apprentissage/api.php',
    );
    expect(
      GradesService.apiUrlFromSite(
        'https://dyndns.zonko.ch/apprentissage/api.php',
      ),
      'https://dyndns.zonko.ch/apprentissage/api.php',
    );
  });

  test('computeStats mixes ECG into globale', () {
    final grades = [
      const GradeEntry(
        id: '1',
        year: 1,
        semester: 1,
        category: 'ecg',
        subject: 'Culture générale',
        note: 5.0,
        coef: 1,
      ),
    ];
    final stats = GradesService.computeStats(grades, year: 1, semester: 1);
    expect(stats.count, 1);
    expect(stats.ecgCbe, 5.0);
    expect(stats.globale, 5.0);
  });

  test('promotionVerdict is ok when globale ≥ 4.5', () {
    final annual = GradesService.computeAnnual(
      [
        const GradeEntry(
          id: '1',
          year: 1,
          semester: 1,
          category: 'info',
          subject: 'Module',
          note: 5.0,
          coef: 1,
          moduleCode: '117',
        ),
      ],
      1,
    );
    final verdict = GradesService.promotionVerdict(annual);
    expect(verdict.status, GradesStatus.ok);
  });
}
