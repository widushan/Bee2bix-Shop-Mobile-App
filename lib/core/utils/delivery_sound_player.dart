import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DeliverySoundPlayer {
  DeliverySoundPlayer._();

  static final DeliverySoundPlayer instance = DeliverySoundPlayer._();
  static const String _prefKey = 'bee2bix_delivery_sound_enabled';

  AudioPlayer? _player;
  bool _enabled = true;
  bool _loaded = false;

  bool get isEnabled => _enabled;

  Future<void> init() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _enabled = prefs.getBool(_prefKey) ?? true;
    } catch (_) {
      _enabled = true;
    }
  }

  Future<void> setEnabled(bool value) async {
    _enabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {}
  }

  /// Plays the Bee2Bix 3-note ascending delivery chime + haptic feedback.
  Future<void> playDeliveryAlert({bool force = false}) async {
    await init();
    if (!_enabled && !force) return;

    if (!kIsWeb) {
      try {
        await HapticFeedback.heavyImpact();
      } catch (_) {}
    }

    try {
      _player ??= AudioPlayer();
      await _player!.stop();
      await _player!.setReleaseMode(ReleaseMode.stop);
      await _player!.setVolume(1.0);
      await _player!.play(AssetSource('sounds/delivery-alert.wav'));
    } catch (_) {
      try {
        await SystemSound.play(SystemSoundType.alert);
      } catch (_) {}
    }
  }
}
