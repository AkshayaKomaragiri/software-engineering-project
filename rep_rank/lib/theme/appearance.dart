import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class AppearanceStore {
  Future<String?> read();
  Future<void> write(String mode);
}

class SharedPreferencesAppearanceStore implements AppearanceStore {
  static const _key = 'rep_rank.theme_mode';
  final _preferences = SharedPreferencesAsync();

  @override
  Future<String?> read() => _preferences.getString(_key);

  @override
  Future<void> write(String mode) => _preferences.setString(_key, mode);
}

class AppearanceController extends ChangeNotifier {
  AppearanceController({this._mode = ThemeMode.system, this._store});

  final AppearanceStore? _store;
  ThemeMode _mode;
  bool _saving = false;
  bool _disposed = false;
  String? _error;

  ThemeMode get mode => _mode;
  bool get saving => _saving;
  String? get error => _error;

  static Future<AppearanceController> restore(AppearanceStore store) async {
    final controller = AppearanceController(store: store);
    try {
      controller._mode = switch (await store.read()) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
    } catch (_) {
      controller._error = 'Your appearance preference could not be loaded. Choose it again to save it.';
    }
    return controller;
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_saving || _disposed || (mode == _mode && _error == null)) return;
    _mode = mode;
    _saving = true;
    _error = null;
    notifyListeners();
    try {
      await _store?.write(mode.name);
    } catch (_) {
      _error = 'Appearance changed for this session but could not be saved. Choose it again to retry.';
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class AppearanceScope extends InheritedNotifier<AppearanceController> {
  const AppearanceScope({
    super.key,
    required AppearanceController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppearanceController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.notifier;

  static AppearanceController of(BuildContext context) => maybeOf(context)!;
}
