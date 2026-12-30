import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

/// Error thrown by the native audio core.
class AudioCoreException implements Exception {
  final String message;
  final int code;

  const AudioCoreException(this.message, this.code);

  @override
  String toString() => 'AudioCoreException($code): $message';
}

/// Decoder handle backed by `native/audio_core.c` (miniaudio).
///
/// Always decodes to mono signed 16-bit PCM at the source sample rate.
/// The caller must call [dispose] when finished.
class AudioDecoder {
  static final DynamicLibrary _lib = DynamicLibrary.process();

  static final Pointer<Void> Function(
    Pointer<Utf8>,
    Pointer<Uint64>,
    Pointer<Uint32>,
    Pointer<Int32>,
  ) _open = _lib.lookupFunction<
    Pointer<Void> Function(
      Pointer<Utf8>,
      Pointer<Uint64>,
      Pointer<Uint32>,
      Pointer<Int32>,
    ),
    Pointer<Void> Function(
      Pointer<Utf8>,
      Pointer<Uint64>,
      Pointer<Uint32>,
      Pointer<Int32>,
    )
  >('lpls_audio_open');

  static final _read = _lib.lookupFunction<
      Int32 Function(Pointer<Void>, Pointer<Int16>, Uint64, Pointer<Uint64>),
      int Function(Pointer<Void>, Pointer<Int16>, int, Pointer<Uint64>)>(
    'lpls_audio_read',
  );

  static final _seek = _lib.lookupFunction<
      Int32 Function(Pointer<Void>, Uint64),
      int Function(Pointer<Void>, int)>('lpls_audio_seek');

  static final _export = _lib.lookupFunction<
      Int32 Function(Pointer<Void>, Uint64, Uint64, Pointer<Utf8>),
      int Function(Pointer<Void>, int, int, Pointer<Utf8>)>(
    'lpls_audio_export',
  );

  static final void Function(Pointer<Void>) _close = _lib.lookupFunction<
      Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
    'lpls_audio_close',
  );

  final Pointer<Void> _handle;
  int totalFrames;
  final int sampleRate;

  AudioDecoder._(this._handle, this.totalFrames, this.sampleRate);

  /// Opens a WAV or MP3 file. Throws [AudioCoreException] on failure.
  factory AudioDecoder.open(String path) {
    final cPath = path.toNativeUtf8();
    final outFrames = malloc<Uint64>();
    final outSampleRate = malloc<Uint32>();
    final outError = malloc<Int32>();
    try {
      final handle = _open(cPath, outFrames, outSampleRate, outError);
      final error = outError.value;
      if (handle == nullptr) {
        throw AudioCoreException('Failed to decode ${p.basename(path)}', error);
      }
      return AudioDecoder._(
        handle,
        outFrames.value,
        outSampleRate.value,
      );
    } finally {
      malloc.free(cPath);
      malloc.free(outFrames);
      malloc.free(outSampleRate);
      malloc.free(outError);
    }
  }

  double get durationSeconds =>
      sampleRate == 0 ? 0 : totalFrames / sampleRate;

  /// Reads up to [frameCount] mono frames into [out] starting at the current
  /// cursor. Returns the number of frames actually read.
  int read(Pointer<Int16> out, int frameCount) {
    final framesRead = malloc<Uint64>();
    try {
      final result = _read(_handle, out, frameCount, framesRead);
      // MA_AT_END (-17) means end-of-stream, which is a normal short read.
      if (result != 0 && result != -17) {
        throw AudioCoreException('Failed to read PCM frames', result);
      }
      return framesRead.value;
    } finally {
      malloc.free(framesRead);
    }
  }

  /// Moves the read cursor to [frame].
  void seek(int frame) {
    final result = _seek(_handle, frame);
    if (result != 0) {
      throw AudioCoreException('Failed to seek to frame $frame', result);
    }
  }

  /// Exports [frameCount] frames starting at [startFrame] into a WAV file.
  void export(int startFrame, int frameCount, String outPath) {
    final cPath = outPath.toNativeUtf8();
    try {
      final result = _export(_handle, startFrame, frameCount, cPath);
      if (result != 0) {
        throw AudioCoreException(
          'Failed to export ${p.basename(outPath)}',
          result,
        );
      }
    } finally {
      malloc.free(cPath);
    }
  }

  void dispose() => _close(_handle);
}

/// One level of a min/max envelope pyramid.
class PeakLevel {
  /// Number of source frames represented by each bucket.
  final int stepFrames;
  final Float32List mins;
  final Float32List maxs;

  const PeakLevel({
    required this.stepFrames,
    required this.mins,
    required this.maxs,
  });

  int get bucketCount => mins.length;
}

/// Multi-resolution min/max envelope for one decoded file.
class PeakPyramid {
  /// Levels ordered from coarsest to finest.
  final List<PeakLevel> levels;
  final int totalFrames;
  final int sampleRate;

  const PeakPyramid({
    required this.levels,
    required this.totalFrames,
    required this.sampleRate,
  });

  /// Returns the finest level with at most [maxBuckets] buckets, or the
  /// coarsest level if none qualifies.
  PeakLevel levelFor(int maxBuckets) {
    for (final level in levels) {
      if (level.bucketCount <= maxBuckets) return level;
    }
    return levels.first;
  }

  /// Builds the pyramid in a single decoding pass.
  static PeakPyramid build(AudioDecoder decoder) {
    const baseStep = 64;
    const chunkFrames = 8192;

    final bucketCount =
        (decoder.totalFrames + baseStep - 1) ~/ baseStep;
    final mins = Float32List(bucketCount);
    final maxs = Float32List(bucketCount);

    var decodedFrames = 0;
    final buffer = malloc<Int16>(chunkFrames);
    try {
      final view = buffer.cast<Int16>().asTypedList(chunkFrames);
      decoder.seek(0);
      var frame = 0;
      while (frame < decoder.totalFrames) {
        final toRead = chunkFrames < decoder.totalFrames - frame
            ? chunkFrames
            : decoder.totalFrames - frame;
        final read = decoder.read(buffer, toRead);
        if (read == 0) break;

        for (var i = 0; i < read; i++) {
          final bucket = (frame + i) ~/ baseStep;
          final value = view[i] / 32768.0;
          if (value < mins[bucket]) mins[bucket] = value;
          if (value > maxs[bucket]) maxs[bucket] = value;
        }
        frame += read;
      }
      decodedFrames = frame;
    } finally {
      malloc.free(buffer);
    }

    // MP3 length metadata can overestimate the actual decodable frames;
    // keep the decoder and waveform in sync with what was really decoded.
    decoder.totalFrames = decodedFrames;
    final usedBuckets = (decodedFrames + baseStep - 1) ~/ baseStep;
    final levels = <PeakLevel>[
      PeakLevel(
        stepFrames: baseStep,
        mins: Float32List.sublistView(mins, 0, usedBuckets),
        maxs: Float32List.sublistView(maxs, 0, usedBuckets),
      ),
    ];
    while (levels.last.bucketCount > 1024) {
      final prev = levels.last;
      final nextCount = (prev.bucketCount + 1) ~/ 2;
      final nextMins = Float32List(nextCount);
      final nextMaxs = Float32List(nextCount);
      for (var i = 0; i < nextCount; i++) {
        final a = i * 2;
        final b = a + 1 < prev.bucketCount ? a + 1 : a;
        nextMins[i] = prev.mins[a] < prev.mins[b]
            ? prev.mins[a]
            : prev.mins[b];
        nextMaxs[i] = prev.maxs[a] > prev.maxs[b]
            ? prev.maxs[a]
            : prev.maxs[b];
      }
      levels.add(
        PeakLevel(
          stepFrames: prev.stepFrames * 2,
          mins: nextMins,
          maxs: nextMaxs,
        ),
      );
    }

    return PeakPyramid(
      levels: levels.reversed.toList(),
      totalFrames: decodedFrames,
      sampleRate: decoder.sampleRate,
    );
  }
}
