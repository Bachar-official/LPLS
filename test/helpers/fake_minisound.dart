import 'package:minisound_platform_interface/minisound_platform_interface.dart';

/// Lets `Engine()` be created in tests. Audio isn't loaded in tests, so the
/// engine is only passed around.
void useFakeMinisound() => MinisoundPlatform.instance = _FakeMinisound();

class _FakeMinisound extends MinisoundPlatform {
  @override
  PlatformEngine createEngine() => _FakeEngine();

  @override
  PlatformRecorder createRecorder() => throw UnimplementedError();
}

class _FakeEngine implements PlatformEngine {
  // Called by the engine finalizer on garbage collection.
  @override
  void dispose() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}
