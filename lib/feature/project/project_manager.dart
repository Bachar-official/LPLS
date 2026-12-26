import 'dart:async';
import 'dart:io';

import 'package:lpls/constants/constants.dart';
import 'package:lpls/domain/entiy/entity.dart';
import 'package:lpls/domain/enum/enum.dart';

import 'package:lpls/feature/effect_editor/effect_manager.dart';
import 'package:lpls/feature/home/home_manager.dart';
import 'package:lpls/feature/project/project_file_manager.dart';
import 'package:lpls/feature/project/project_holder.dart';

import 'package:flutter_midi_command/flutter_midi_command.dart';

import 'package:lpls/feature/project/project_state.dart';
import 'package:lpls/feature/project/utils/check_file_extension.dart';
import 'package:lpls/feature/track_editor/track_manager.dart';

import 'package:lpls/utils/utils.dart';

class ProjectManager {
  final ProjectHolder holder;
  final ManagerDeps deps;
  final EffectManager effectManager;
  final TrackManager trackManager;
  final HomeManager homeManager;
  final MidiCommand midi = MidiCommand();
  final fileManager = ProjectFileManager();
  StreamSubscription<MidiDataReceivedEvent>? _midiSubscription;

  bool get isConnected => holder.rState.device != null;
  bool get isSaveAvailable => fileManager.isSaveAvailable;
  bool get isSaveAsAvailable => !isPadStructureEmpty(holder.rState.banks);

  Pad? _hoveredPad;
  Pad? get hoveredPad => _hoveredPad;

  void hoverPad(Pad pad) {
    debug(deps, 'Hovered pad $pad');
    _hoveredPad = pad;
  }

  void leavePad() => _hoveredPad = null;

  ProjectManager({
    required this.holder,
    required this.deps,
    required this.effectManager,
    required this.trackManager,
    required this.homeManager,
  });

  void setLoading(bool isLoading) => holder.setIsLoading(isLoading);
  ProjectState get state => holder.rState;

  Future<void> getDevices() async {
    setLoading(true);
    try {
      debug(deps, 'Try to get MIDI devices list');
      final devices = await midi.devices ?? [];
      for (var device in devices) {
        debug(deps, '${device.name}, ${device.id}, ${device.type}');
      }
      holder.setDevices(devices);
      success(deps, 'Got ${devices.length} devices');
    } catch (e, s) {
      catchException(
        deps,
        e,
        stackTrace: s,
        description: 'Error while getting MIDI devices list: ',
      );
    } finally {
      setLoading(false);
    }
  }

  Future<void> setDevice(MidiDevice? device) async {
    debug(deps, 'Trying to set device to ${device?.name ?? 'Unnamed device'}');
    _midiSubscription?.cancel();
    holder.setDevice(device, midi);
    if (device != null) {
      await midi.connectToDevice(device);
      final stream = state.lpDevice?.midi.onMidiDataReceived;
      if (stream == null) {
        warning(
          deps,
          'No stream from device',
          scaffoldMessage: 'Error while getting commands from Launchpad.',
        );
        return;
      }
      _midiSubscription = stream.listen(_handleMidiMessage);
      effectManager.setEffect(state.lpDevice!.createEffect());
      success(deps, 'Device set to ${state.lpDevice}');
    }
  }

  void _handleMidiMessage(MidiDataReceivedEvent event) async {
    // If event in "Note ON"
    if (event.message.data[2] == 127) {
      var pressedPad = state.lpDevice?.pressedPad(event.message.data[1]);
      debug(deps, 'Pressed pad: ${pressedPad?.name}');
      // Check if change page button pressed
      if (managingPads.contains(pressedPad)) {
        holder.setPage(pressedPad);
      } else {
        var bank = state.banks[state.page]?[pressedPad];
        if (bank != null) {
          try {
            Pad pad = pressedPad!;
            state.lpDevice?.playEffect(bank.currentEffect);
            var newBank = await bank.trigger();
            final updatedPageBanks = {
              ...state.banks[state.page]!,
              pad: newBank,
            };
            final updatedBanks = {...state.banks, state.page: updatedPageBanks};
            holder.setBanks(updatedBanks);
          } catch (e, s) {
            catchException(deps, e, stackTrace: s);
          }
        }
      }
      debug(deps, 'Event in ${event.message.data}');
    }
  }

  void setMode(Set<Mode> modes) => holder.setMode(modes.first);

  Future<void> disconnect() async {
    debug(deps, 'Disconnecting from device ${state.device}');
    _midiSubscription?.cancel();
    await getDevices();
    if (state.device != null) {
      midi.disconnectDevice(state.device!);
      holder.setDevice(null, midi);
    }
  }

  void sendCheckSignal(Pad pad, {bool stop = false}) =>
      state.lpDevice?.sendCheckSignal(pad, stop: stop);

  /// Adds files dropped onto a pad. Sounds and effects are recognized by
  /// extension, so they don't depend on the current mode.
  Future<void> addFilesToPad(int page, Pad pad, List<File> files) async {
    final audio = files.where((f) => isFileSupported(Mode.audio, f)).toList();
    final midi = files.where((f) => isFileSupported(Mode.midi, f)).toList();
    final skipped = files.length - audio.length - midi.length;
    debug(deps, 'Dropped on $pad: ${audio.length} audio, ${midi.length} midi');

    if (skipped > 0) {
      warning(
        deps,
        'Skipped $skipped unsupported files',
        scaffoldMessage:
            'Only audio (${FileExtensions.audio.join(', ')}) and '
            '${FileExtensions.effect} files are supported',
      );
    }
    final bank = state.banks[page]?[pad];
    if (bank == null || (audio.isEmpty && midi.isEmpty)) return;

    setLoading(true);
    try {
      final newBank = await bank.copyWith(
        audioFiles: audio.isEmpty ? null : [...bank.audioFiles, ...audio],
        midiFiles: midi.isEmpty ? null : [...bank.midiFiles, ...midi],
      );
      _setBank(page, pad, newBank);
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      setLoading(false);
    }
  }

  Future<void> removeFileFromBank({
    required Pad pad,
    required PadBank bank,
    required int index,
    required bool isMidi,
  }) async {
    try {
      setLoading(true);
      final newBank = await bank.removeFile(index, isMidi);
      setBank(newBank, pad);
      selectPad(pad);
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      setLoading(false);
    }
  }

  /// Removes sounds or effects (depending on the mode) from the hovered pad.
  Future<void> clearBank() async {
    final pad = _hoveredPad;
    final page = state.page;
    final bank = state.banks[page]?[pad];
    if (pad == null || bank == null) return;

    debug(deps, 'Clearing bank from pad $pad');
    try {
      final cleared =
          state.mode == Mode.audio
              ? await bank.copyWith(audioFiles: [])
              : await bank.copyWith(midiFiles: []);
      _setBank(page, pad, cleared);
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    }
  }

  void setBank(PadBank bank, Pad pad) => _setBank(state.page, pad, bank);

  void _setBank(int page, Pad pad, PadBank bank) {
    holder.setBanks({
      ...state.banks,
      page: {...?state.banks[page], pad: bank},
    });
  }

  void selectPad(Pad pad) {
    trackManager.setBank(state.banks[state.page]?[pad]);
    trackManager.setPad(pad);
    homeManager.toTrackScreen();
  }

  Future<void> exportProject() async {
    debug(deps, 'Try to export project');
    setLoading(true);
    try {
      await fileManager.exportProject(state.banks);
      success(
        deps,
        'Project file exported',
        scaffoldMessage: 'Successfully saved!',
      );
    } on ConditionException catch (e) {
      warning(deps, e.message, scaffoldMessage: e.notificationMessage);
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      setLoading(false);
    }
  }

  Future<void> importProject() async {
    debug(deps, 'Try to import project');
    setLoading(true);
    try {
      final structure = await fileManager.importProject(holder.engine);
      _replaceProject(structure);
      success(deps, 'Imported!', scaffoldMessage: 'Successfully imported');
    } on ConditionException catch (e) {
      warning(deps, e.message, scaffoldMessage: e.notificationMessage);
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      setLoading(false);
    }
  }

  Future<void> saveProject({bool saveAs = false}) async {
    debug(deps, 'Trying to save project');
    setLoading(true);
    try {
      await fileManager.saveProject(state.banks, saveAs: saveAs);
      success(deps, 'Project saved', scaffoldMessage: 'Sucessfully saved!');
    } on ConditionException catch (e) {
      warning(deps, e.message, scaffoldMessage: e.notificationMessage);
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      setLoading(false);
    }
  }

  Future<void> openProject({String? path}) async {
    debug(deps, 'Trying to open project from file');
    setLoading(true);
    try {
      final structure = await fileManager.open(holder.engine, path: path);
      _replaceProject(structure);
      success(deps, 'Project opened');
    } on ConditionException catch (e) {
      warning(deps, e.message, scaffoldMessage: e.notificationMessage);
    } catch (e, s) {
      catchException(deps, e, stackTrace: s);
    } finally {
      setLoading(false);
    }
  }

  /// Sets a newly loaded project and frees sounds of the previous one.
  void _replaceProject(PadStructure structure) {
    final previous = state.banks;
    _applyVolume(structure, state.volume);
    holder.setBanks(structure);
    PadStructureSerializer.dispose(previous);
  }

  void setVolume(double volume) {
    _applyVolume(state.banks, volume);
    holder.setVolume(volume);
  }

  void _applyVolume(PadStructure structure, double volume) {
    for (final page in structure.values) {
      for (final bank in page.values) {
        bank.allVolume = volume;
      }
    }
  }
}
