import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_midi_command/flutter_midi_command.dart';
import 'package:lpls/constants/constants.dart';
import 'package:lpls/domain/entiy/entity.dart';
import 'package:lpls/domain/enum/enum.dart';
import 'package:lpls/feature/mobile_project/mobile_project_holder.dart';
import 'package:lpls/feature/mobile_project/mobile_project_state.dart';
import 'package:lpls/utils/utils.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class MobileProjectManager {
  final MobileProjectHolder holder;
  final MobileManagerDeps deps;
  final MidiCommand midi = MidiCommand();
  StreamSubscription<MidiDataReceivedEvent>? _midiSubscription;

  bool get isConnected => holder.rState.device != null;

  MobileProjectManager({required this.holder, required this.deps});

  MobileProjectState get state => holder.rState;

  void setLoading(bool isLoading) => holder.setIsLoading(isLoading);

  Future<void> disconnect() async {
    mobileDebug(deps, 'Disconnecting from device ${state.device}');
    _midiSubscription?.cancel();
    if (state.device != null) {
      midi.disconnectDevice(state.device!);
      holder.setDevice(null, midi);
    }
  }

  Future<void> getDevices() async {
    await disconnect();
    setLoading(true);
    try {
      mobileDebug(deps, 'Try to get MIDI devices list');
      final devices = await midi.devices ?? [];
      for (var device in devices) {
        mobileDebug(deps, '${device.name}, ${device.id}, ${device.type}');
      }
      holder.setDevices(devices);
      mobileSuccess(deps, 'Got ${devices.length} devices');
    } catch (e, s) {
      mobileCatchException(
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
    mobileDebug(
      deps,
      'Trying to set device to ${device?.name ?? 'Unnamed device'}',
    );
    _midiSubscription?.cancel();
    holder.setDevice(device, midi);
    if (device != null) {
      await midi.connectToDevice(device);
      final stream = state.lpDevice?.midi.onMidiDataReceived;
      if (stream == null) {
        mobileWarning(
          deps,
          'No stream from device',
          scaffoldMessage: 'Error while getting MIDI commands from device',
        );
        return;
      }
      _midiSubscription = stream.listen(_handleMidiMessage);
      mobileSuccess(deps, 'Device set to ${state.lpDevice}');
    }
  }

  void _handleMidiMessage(MidiDataReceivedEvent event) async {
    if (event.message.data[2] == 127) {
      var pressedPad = state.lpDevice?.pressedPad(event.message.data[1]);
      mobileDebug(deps, 'Pressed pad: ${pressedPad?.name}');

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
            mobileCatchException(deps, e, stackTrace: s);
          }
        }
      }
      mobileDebug(deps, 'Event in ${event.message.data}');
    }
  }

  /// Directory where imported projects are kept between app launches.
  Future<Directory> _projectsDir() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'projects'));
  }

  /// Picks a `.lpls` archive, unpacks it into app storage and opens it.
  ///
  /// The previously imported project is kept until the new one is loaded
  /// successfully.
  Future<void> importProject() async {
    mobileDebug(deps, 'Try to import project');
    setLoading(true);
    Directory? target;
    try {
      // Android doesn't know the `.lpls` MIME type, so the system picker
      // can't filter by it: the extension is checked manually below.
      final picked = await FilePicker.pickFile();
      final archivePath = picked?.path;
      if (archivePath == null) {
        mobileWarning(
          deps,
          'file pick result is null',
          scaffoldMessage: 'There is no project to open',
        );
        return;
      }
      if (FileUtils.getExtension(archivePath) != FileExtensions.project) {
        mobileWarning(
          deps,
          'Picked file is not a project: $archivePath',
          scaffoldMessage:
              'Please select a .${FileExtensions.project} project file',
        );
        return;
      }

      final root = await _projectsDir();
      final name = p.basenameWithoutExtension(archivePath);
      target = Directory(
        p.join(root.path, '${DateTime.now().millisecondsSinceEpoch}_$name'),
      );
      final lppPath = await FileUtils.extractProject(archivePath, target.path);
      await _loadProject(lppPath, name);

      // The new project is loaded, older ones are not needed anymore.
      await for (final entity in root.list()) {
        if (entity.path != target.path) {
          await entity.delete(recursive: true);
        }
      }
      mobileSuccess(
        deps,
        'Project imported',
        scaffoldMessage: 'Project "$name" opened',
      );
    } catch (e, s) {
      if (target != null && await target.exists()) {
        await target.delete(recursive: true);
      }
      mobileCatchException(deps, e, stackTrace: s);
    } finally {
      await FilePicker.clearTemporaryFiles();
      setLoading(false);
    }
  }

  /// Opens the last imported project, if there is one.
  Future<void> restoreLastProject() async {
    setLoading(true);
    try {
      final root = await _projectsDir();
      if (!await root.exists()) return;

      final dirs = await root.list().where((e) => e is Directory).toList();
      if (dirs.isEmpty) return;
      // Names start with the import timestamp, so the last one is the newest.
      dirs.sort((a, b) => a.path.compareTo(b.path));
      final dir = dirs.last;

      final lppPath = await FileUtils.findProjectFile(dir.path);
      if (lppPath == null) {
        mobileWarning(deps, 'No project file in ${dir.path}');
        return;
      }
      final dirName = p.basename(dir.path);
      final name = dirName.substring(dirName.indexOf('_') + 1);
      await _loadProject(lppPath, name);
      mobileDebug(deps, 'Restored project "$name"');
    } catch (e, s) {
      mobileCatchException(deps, e, stackTrace: s);
    } finally {
      setLoading(false);
    }
  }

  Future<void> _loadProject(String lppPath, String name) async {
    mobileDebug(deps, 'Trying to open project from file: $lppPath');
    final structure = await PadStructureSerializer.readFile(
      lppPath,
      holder.engine,
    );
    final previous = state.banks;
    holder.setProject(structure, name);
    PadStructureSerializer.dispose(previous);
  }

  Future<void> checkLights() async {
    mobileDebug(deps, 'Try to check lights');
    try {
      for (final pad in Pad.regularPads) {
        state.lpDevice?.sendCheckSignal(pad);
      }
      await Future.delayed(const Duration(seconds: 2), () {
        for (final pad in Pad.regularPads) {
          state.lpDevice?.sendCheckSignal(pad, stop: true);
        }
      });
    } catch (e, s) {
      mobileCatchException(deps, e, stackTrace: s);
    }
  }
}
