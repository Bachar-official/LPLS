import 'dart:io';

import 'package:lpls/domain/entiy/effect/effect.dart';
import 'package:lpls/domain/entiy/effect/effect_factory.dart';

import 'package:minisound/engine_flutter.dart' as minisound;

class PadBank {
  int audioIndex;
  int midiIndex;
  List<File> midiFiles;
  List<File> audioFiles;
  late List<minisound.LoadedSound> audioPlayers;
  late List<Effect> effects;
  late minisound.Engine audioEngine;
  double volume = 0.5;

  set allVolume(double value) {
    volume = value;
    for (final sound in audioPlayers) {
      sound.volume = value;
    }
  }

  PadBank({
    required this.audioFiles,
    required this.audioIndex,
    required this.midiFiles,
    required this.midiIndex,
    required this.audioPlayers,
    required this.effects,
    required this.audioEngine,
    this.volume = 0.5,
  });

  PadBank.initial(minisound.Engine engine)
    : audioFiles = [],
      audioPlayers = [],
      audioIndex = 0,
      midiFiles = [],
      effects = [],
      midiIndex = 0,
      audioEngine = engine;

  Effect? get currentEffect => effects.isEmpty ? null : effects[midiIndex];
  bool get isEmpty => midiFiles.isEmpty && audioFiles.isEmpty;

  Future<PadBank> addFile(File file, bool isMidi) async {
    if (isMidi) {
      final newMidiFiles = List<File>.from(midiFiles);
      newMidiFiles.add(file);
      return copyWith(midiFiles: newMidiFiles);
    }
    final newAudioFiles = List<File>.from(audioFiles);
    newAudioFiles.add(file);
    return copyWith(audioFiles: newAudioFiles);
  }

  Future<PadBank> removeFile(int index, bool isMidi) async {
    if (isMidi) {
      if (index < 0 || index >= midiFiles.length) return this;
      final newMidi = List<File>.from(midiFiles)..removeAt(index);
      return await copyWith(midiFiles: newMidi, midiIndex: 0);
    }
    if (index < 0 || index >= audioFiles.length) return this;
    final newAudio = List<File>.from(audioFiles)..removeAt(index);
    return await copyWith(audioFiles: newAudio, audioIndex: 0);
  }

  Future<PadBank> reorderFiles(
    int oldIndex,
    int newIndex, {
    required bool isMidi,
  }) async {
    if (isMidi) {
      if (oldIndex < 0 ||
          oldIndex >= midiFiles.length ||
          newIndex < 0 ||
          newIndex > midiFiles.length) {
        return this;
      }

      final newMidiFiles = List<File>.from(midiFiles);
      final file = newMidiFiles.removeAt(oldIndex);
      if (newIndex > oldIndex) newIndex--;
      newMidiFiles.insert(newIndex, file);

      return await copyWith(midiFiles: newMidiFiles);
    } else {
      if (oldIndex < 0 ||
          oldIndex >= audioFiles.length ||
          newIndex < 0 ||
          newIndex > audioFiles.length) {
        return this;
      }

      final newAudioFiles = List<File>.from(audioFiles);
      final file = newAudioFiles.removeAt(oldIndex);
      if (newIndex > oldIndex) newIndex--;
      newAudioFiles.insert(newIndex, file);

      return await copyWith(audioFiles: newAudioFiles);
    }
  }

  /// Plays the current sound and moves both sound and effect to the next one.
  Future<PadBank> trigger() async {
    if (isEmpty) return this;
    if (audioPlayers.isNotEmpty) {
      audioPlayers[audioIndex].play();
    }
    return copyWith(
      audioIndex:
          audioPlayers.isEmpty ? 0 : (audioIndex + 1) % audioPlayers.length,
      midiIndex: effects.isEmpty ? 0 : (midiIndex + 1) % effects.length,
    );
  }

  Map<String, dynamic> serialize() => {
    'midiFiles': midiFiles.map((file) => file.path).toList(),
    'audioFiles': audioFiles.map((file) => file.path).toList(),
  };

  /// Releases loaded sounds. The bank must not be used afterwards.
  void dispose() {
    for (final sound in audioPlayers) {
      sound.unload();
    }
    audioPlayers = [];
  }

  Future<PadBank> copyWith({
    int? audioIndex,
    int? midiIndex,
    List<File>? midiFiles,
    List<File>? audioFiles,
  }) async {
    final updatedAudioFiles = audioFiles ?? this.audioFiles;
    final updatedMidiFiles = midiFiles ?? this.midiFiles;

    bool audioChanged = !identical(updatedAudioFiles, this.audioFiles);
    bool midiChanged = !identical(updatedMidiFiles, this.midiFiles);

    var newAudioPlayers = audioPlayers;
    var newEffects = effects;

    if (audioChanged) {
      newAudioPlayers = await _loadSounds(updatedAudioFiles);
    }

    if (midiChanged) {
      newEffects = await Future.wait(
        updatedMidiFiles.map((file) => EffectFactory.readFile(file)),
      );
    }

    // Indexes must stay valid after files were removed.
    int clamp(int index, int length) => index < length ? index : 0;

    return PadBank(
      audioIndex: clamp(audioIndex ?? this.audioIndex, newAudioPlayers.length),
      midiIndex: clamp(midiIndex ?? this.midiIndex, newEffects.length),
      midiFiles: updatedMidiFiles,
      audioFiles: updatedAudioFiles,
      audioPlayers: newAudioPlayers,
      effects: newEffects,
      audioEngine: audioEngine,
      volume: volume,
    );
  }

  /// Loads sounds for [files], reusing already loaded ones, and unloads
  /// sounds of files that are not in [files] anymore.
  Future<List<minisound.LoadedSound>> _loadSounds(List<File> files) async {
    final result = <minisound.LoadedSound>[];
    final loaded = <minisound.LoadedSound>[];
    try {
      for (final file in files) {
        final existingIndex = audioFiles.indexWhere(
          (oldFile) => oldFile.path == file.path,
        );
        if (existingIndex != -1 && existingIndex < audioPlayers.length) {
          result.add(audioPlayers[existingIndex]);
        } else {
          final sound = await audioEngine.loadSound(
            await file.readAsBytes(),
            doAddToFinalizer: false,
          );
          sound.volume = volume;
          loaded.add(sound);
          result.add(sound);
        }
      }
    } catch (_) {
      for (final sound in loaded) {
        sound.unload();
      }
      rethrow;
    }

    final kept = result.toSet();
    for (final sound in audioPlayers) {
      if (!kept.contains(sound)) sound.unload();
    }
    return result;
  }
}
