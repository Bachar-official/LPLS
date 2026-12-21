import 'dart:io';

import 'package:lpls/domain/entiy/effect/effect.dart';
import 'package:lpls/domain/entiy/effect/effect_factory.dart';

import 'package:minisound/player_flutter.dart' as minisound;

/// Sounds removed from pads that must never be garbage collected on Windows.
///
/// minisound_ffi (up to 3.0.0) allocates a sound with C `calloc` but frees it
/// with `package:ffi` `malloc.free`, which is `CoTaskMemFree` on Windows. When
/// the garbage collector unloads a removed sound, this corrupts the heap and
/// the app crashes. Keeping removed sounds referenced prevents the unload, at
/// the cost of keeping their memory until the app exits. Remove this once
/// minisound frees sounds with the matching allocator.
final _retiredSounds = <minisound.LoadedSound>[];

/// Stops [sound], which is no longer used by any pad.
void _retireSound(minisound.LoadedSound sound) {
  sound.stop();
  if (Platform.isWindows) _retiredSounds.add(sound);
}

class PadBank {
  int audioIndex;
  int midiIndex;
  List<File> midiFiles;
  List<File> audioFiles;
  late List<minisound.LoadedSound> audioPlayers;
  late List<Effect> effects;
  late minisound.Player audioEngine;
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

  PadBank.initial(minisound.Player engine)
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

  /// Moves a file from [oldIndex] so that it ends up at [newIndex]
  /// (`ReorderableListView.onReorderItem` semantics).
  Future<PadBank> reorderFiles(
    int oldIndex,
    int newIndex, {
    required bool isMidi,
  }) async {
    final files = isMidi ? midiFiles : audioFiles;
    if (oldIndex < 0 ||
        oldIndex >= files.length ||
        newIndex < 0 ||
        newIndex >= files.length) {
      return this;
    }

    final reordered = List<File>.from(files);
    reordered.insert(newIndex, reordered.removeAt(oldIndex));
    return isMidi
        ? copyWith(midiFiles: reordered)
        : copyWith(audioFiles: reordered);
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

  /// Stops and releases loaded sounds. The bank must not be used afterwards.
  ///
  /// Sound memory itself is freed by minisound when a sound is garbage
  /// collected (except on Windows, see [_retiredSounds]).
  void dispose() {
    audioPlayers.forEach(_retireSound);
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

  /// Loads sounds for [files], reusing already loaded ones, and stops
  /// sounds of files that are not in [files] anymore.
  Future<List<minisound.LoadedSound>> _loadSounds(List<File> files) async {
    final result = <minisound.LoadedSound>[];
    for (final file in files) {
      final existingIndex = audioFiles.indexWhere(
        (oldFile) => oldFile.path == file.path,
      );
      if (existingIndex != -1 && existingIndex < audioPlayers.length) {
        result.add(audioPlayers[existingIndex]);
      } else {
        final sound = await audioEngine.loadSound(await file.readAsBytes());
        sound.volume = volume;
        result.add(sound);
      }
    }

    // Removed sounds are freed by minisound once garbage collected
    // (except on Windows, see [_retiredSounds]).
    final kept = result.toSet();
    for (final sound in audioPlayers) {
      if (!kept.contains(sound)) _retireSound(sound);
    }
    return result;
  }
}
