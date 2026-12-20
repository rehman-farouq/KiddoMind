import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppAudio {
  AppAudio._();
  static final AppAudio instance = AppAudio._();

  static const String _kLanguage = 'tts_language';
  static const String defaultLanguage = 'en-US';

  final FlutterTts _tts = FlutterTts();
  final AudioPlayer _player = AudioPlayer();

  bool _initialized = false;
  String _language = defaultLanguage;

  /// Language currently set on the TTS engine (may differ from [_language]
  /// while an Urdu lesson is speaking).
  String? _engineLanguage;
  double? _rate;
  double? _pitch;
  final Map<String, bool> _availability = {};

  String get language => _language;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_kLanguage) ?? defaultLanguage;
      await _applyLanguage(saved).timeout(const Duration(seconds: 3));
      await _tts.setVolume(1.0);
    } catch (e) {
      debugPrint('AppAudio.init failed: $e');
    }
  }

  Future<String> setLanguage(String code) async {
    await _applyLanguage(code);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kLanguage, _language);
    } catch (_) {}
    return _language;
  }

  Future<void> _applyLanguage(String code) async {
    try {
      final available = await _tts.isLanguageAvailable(code);
      final ok = available == true || available == 1;
      _language = ok ? code : defaultLanguage;
      await _tts.setLanguage(_language);
      _engineLanguage = _language;
    } catch (e) {
      _language = defaultLanguage;
      debugPrint('AppAudio language error: $e');
    }
  }

  Future<void> _ensureEngineLanguage(String code) async {
    if (_engineLanguage == code) return;
    await _tts.setLanguage(code);
    _engineLanguage = code;
  }

  Future<void> _applyVoice(double rate, double pitch) async {
    if (_rate != rate) {
      _rate = rate;
      await _tts.setSpeechRate(rate);
    }
    if (_pitch != pitch) {
      _pitch = pitch;
      await _tts.setPitch(pitch);
    }
  }

  Future<void> speak(
    String text, {
    double rate = 0.5,
    double pitch = 1.2,
  }) async {
    if (text.trim().isEmpty) return;
    try {
      await _ensureEngineLanguage(_language);
      await _applyVoice(rate, pitch);
      await _tts.speak(text);
    } catch (e) {
      debugPrint('AppAudio.speak failed: $e');
    }
  }

  /// Whether the phone's text-to-speech engine has a voice for [code].
  Future<bool> isLanguageAvailable(String code) async {
    final cached = _availability[code];
    if (cached != null) return cached;
    try {
      final available = await _tts.isLanguageAvailable(code);
      final ok = available == true || available == 1;
      _availability[code] = ok;
      return ok;
    } catch (_) {
      return false;
    }
  }

  /// Speaks [text] in another language (e.g. 'ur-PK') without changing the
  /// language the parent chose. Returns false if the voice is not installed.
  Future<bool> speakIn(
    String text,
    String code, {
    double rate = 0.4,
    double pitch = 1.0,
  }) async {
    if (text.trim().isEmpty) return false;
    try {
      if (!await isLanguageAvailable(code)) return false;
      await _ensureEngineLanguage(code);
      await _applyVoice(rate, pitch);
      await _tts.speak(text);
      return true;
    } catch (e) {
      debugPrint('AppAudio.speakIn failed: $e');
      return false;
    }
  }

  Future<void> playAsset(String asset) async {
    try {
      await _player.stop();
      await _player.setAsset(asset);
      unawaited(_player.play());
    } catch (e) {
      debugPrint('AppAudio.playAsset failed ($asset): $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
      await _player.stop();
    } catch (_) {}
  }
}
