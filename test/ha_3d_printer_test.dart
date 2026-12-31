import 'package:flutter_test/flutter_test.dart';
import 'package:salon/services/ha_3d_printer.dart';

void main() {
  test('parse le snapshot Prusa MK4', () {
    final snap = Ha3dPrinterSnapshot.fromJson({
      'ok': true,
      'name': 'Prusa MK4',
      'state': 'printing',
      'stateLabel': 'Impression',
      'printerOk': true,
      'printing': true,
      'progress': 42.5,
      'filename': 'piece.bgcode',
      'material': 'PLA',
      'nozzle': '215.0 °C',
      'bed': '60.0 °C',
      'previewOk': false,
      'buttons': [
        {
          'id': 'button.prusa_mk4_mettre_en_pause_la_tache',
          'name': 'Mettre en pause la tâche',
          'available': true,
        },
      ],
      'entities': [
        {
          'id': 'sensor.prusa_mk4',
          'domain': 'sensor',
          'name': 'Prusa MK4',
          'state': 'printing',
          'display': 'Impression',
          'disabled': false,
        },
      ],
    });
    expect(snap.hasData, isTrue);
    expect(snap.stateLabel, 'Impression');
    expect(snap.progress, 42.5);
    expect(snap.buttons, hasLength(1));
    expect(snap.entities.single.display, 'Impression');
  });
}
