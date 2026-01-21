import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';
import 'package:flutter/material.dart';

class SoundManager {
  static final SoundManager _instance = SoundManager._internal();
  factory SoundManager() => _instance;

  bool _isInitialized = false;

  SoundManager._internal();

  Future<void> initialize() async {
    debugPrint('🎵 SFX: Initializing SoundManager...');
    // No need to pre-initialize with audioplayers
    _isInitialized = true;
    debugPrint('🎵 SFX: initialized successfully');
  }

  Future<void> playButtonClick() async {
    debugPrint('🎵 SFX: playButtonClick called at ${DateTime.now()}');

    // Try audio/sound first - this is what the user wants
    try {
      debugPrint('🎵 SFX: Trying audio file first...');
      AudioPlayer player = AudioPlayer();
      await player.play(AssetSource('sounds/clickers.wav'));
      debugPrint('🎵 SFX: audio played successfully');

      // Clean up the player after the sound finishes
      Future.delayed(const Duration(seconds: 1), () {
        player.dispose();
      });
      return; // Success - don't try other methods
    } catch (e, st) {
      debugPrint('🎵 SFX: audio error: $e');
      debugPrint('🎵 SFX: audio stack: $st');
    }

    // Try system sound as secondary option
    try {
      debugPrint('🎵 SFX: Trying system sound...');
      await SystemSound.play(SystemSoundType.click);
      debugPrint('🎵 SFX: system sound played successfully');
    } catch (e, st) {
      debugPrint('🎵 SFX: system sound error: $e');
    }

    // Always add vibration feedback for tactile response
    try {
      debugPrint('🎵 SFX: Adding vibration feedback...');
      await Vibration.vibrate(duration: 30);
      debugPrint('🎵 SFX: vibration completed');
    } catch (e, st) {
      debugPrint('🎵 SFX: vibration error: $e');
    }
  }

  void dispose() {
    _isInitialized = false;
  }
}
