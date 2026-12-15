import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class SettingsStorage {
  Future<String?> read();
  Future<void> write(String value);
}

class SharedPreferencesSettingsStorage implements SettingsStorage {
  static const _key = 'english_learner_settings_v1';

  @override
  Future<String?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_key);
  }

  @override
  Future<void> write(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, value);
  }
}

class MemorySettingsStorage implements SettingsStorage {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async {
    this.value = value;
  }
}

/// 全局外观设置。setter 先通知界面实时预览，再异步写入 SharedPreferences。
class AppSettings extends ChangeNotifier {
  static final AppSettings instance =
      AppSettings._(SharedPreferencesSettingsStorage());

  final SettingsStorage _storage;
  int _buttonPalette = 0;
  bool _roundedButtons = true;
  double _buttonOpacity = 0.82;
  double _backgroundOpacity = 0.42;
  String? _customBackgroundPath;

  AppSettings._(this._storage);

  @visibleForTesting
  factory AppSettings.forTesting(SettingsStorage storage) =>
      AppSettings._(storage);

  int get buttonPalette => _buttonPalette;
  bool get roundedButtons => _roundedButtons;
  double get buttonOpacity => _buttonOpacity;
  double get backgroundOpacity => _backgroundOpacity;
  String? get customBackgroundPath => _customBackgroundPath;

  Future<void> load() async {
    try {
      final raw = await _storage.read();
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return;
      final palette = map['buttonPalette'];
      final rounded = map['roundedButtons'];
      final buttonAlpha = map['buttonOpacity'];
      final backgroundAlpha = map['backgroundOpacity'];
      final path = map['customBackgroundPath'];
      _buttonPalette =
          palette is int && palette >= 0 && palette < 6 ? palette : 0;
      _roundedButtons = rounded is bool ? rounded : true;
      _buttonOpacity = _clamp01(
        buttonAlpha is num ? buttonAlpha.toDouble() : 0.82,
      );
      _backgroundOpacity = _clamp01(
        backgroundAlpha is num ? backgroundAlpha.toDouble() : 0.42,
      );
      _customBackgroundPath =
          path is String && path.trim().isNotEmpty ? path : null;
      notifyListeners();
    } catch (_) {
      // 存储损坏时用默认外观启动，不影响词库和收藏。
    }
  }

  Future<void> setButtonPalette(int value) async {
    final next = value.clamp(0, 5).toInt();
    if (next == _buttonPalette) return;
    _buttonPalette = next;
    notifyListeners();
    await _save();
  }

  Future<void> setRoundedButtons(bool value) async {
    if (value == _roundedButtons) return;
    _roundedButtons = value;
    notifyListeners();
    await _save();
  }

  Future<void> setButtonOpacity(double value) async {
    final next = _clamp01(value);
    if (next == _buttonOpacity) return;
    _buttonOpacity = next;
    notifyListeners();
    await _save();
  }

  Future<void> setBackgroundOpacity(double value) async {
    final next = _clamp01(value);
    if (next == _backgroundOpacity) return;
    _backgroundOpacity = next;
    notifyListeners();
    await _save();
  }

  Future<void> setCustomBackground(String path) async {
    if (path == _customBackgroundPath) return;
    _customBackgroundPath = path;
    notifyListeners();
    await _save();
  }

  Future<void> restoreDefaultBackground() async {
    if (_customBackgroundPath == null) return;
    _customBackgroundPath = null;
    notifyListeners();
    await _save();
  }

  Map<String, Object?> toJson() => {
        'buttonPalette': _buttonPalette,
        'roundedButtons': _roundedButtons,
        'buttonOpacity': _buttonOpacity,
        'backgroundOpacity': _backgroundOpacity,
        'customBackgroundPath': _customBackgroundPath,
      };

  Future<void> _save() async {
    try {
      await _storage.write(jsonEncode(toJson()));
    } catch (_) {
      // 无存储权限/磁盘已满时仍允许本次会话使用当前设置。
    }
  }
}

double _clamp01(num value) => value.toDouble().clamp(0.0, 1.0).toDouble();
