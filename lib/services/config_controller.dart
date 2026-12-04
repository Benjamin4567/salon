import 'package:flutter/foundation.dart';

import '../models.dart';
import 'config_store.dart';

class ConfigController extends ChangeNotifier {
  ConfigController(this._config);

  AppConfig _config;
  AppConfig get config => _config;

  Future<void> replace(AppConfig next) async {
    await ConfigStore.save(next);
    _config = next;
    notifyListeners();
  }

  Future<void> reloadFromDisk() async {
    _config = await ConfigStore.load();
    notifyListeners();
  }
}
