abstract class FileExtensions {
  /// Project description with paths to effects and sounds.
  static const tempProject = 'lpp';

  /// Light effect.
  static const effect = 'lpe';

  /// Self-contained project archive (`.lpp` + effects + audio).
  static const project = 'lpls';

  static const audio = ['mp3', 'wav', 'ogg'];

  static const effectFileName = 'effect.$effect';
  static const tempProjectFileName = 'tempProject.$tempProject';
  static const projectFileName = 'project.$project';
}
