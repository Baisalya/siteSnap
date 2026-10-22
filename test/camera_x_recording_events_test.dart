// The adapter deliberately tests events from the pinned CameraX implementation.
// ignore_for_file: implementation_imports
import 'dart:async';

import 'package:camera_android_camerax/src/camerax_library.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/features/camera/data/lifecycle_safe_camera_x.dart';

class _Start extends VideoRecordEventStart {
  _Start() : super.pigeon_detached();
}

class _Finalize extends VideoRecordEventFinalize {
  _Finalize() : super.pigeon_detached();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Finalize before Start fails promptly instead of hanging the session',
      () async {
    final source = StreamController<VideoRecordEvent>();
    final queue = CameraXRecordingEventQueue(source.stream)
      ..waitingForStart = true;
    final next = queue.next;
    source.add(_Finalize());
    await expectLater(
        next,
        throwsA(isA<CameraException>().having(
            (error) => error.code, 'code', 'recordingFinalizedBeforeStart')));
    await queue.cancel();
    await source.close();
  });

  test('normal Start and buffered automatic Finalize remain available to Stop',
      () async {
    final source = StreamController<VideoRecordEvent>();
    final queue = CameraXRecordingEventQueue(source.stream)
      ..waitingForStart = true;
    source.add(_Start());
    source.add(_Finalize());
    expect(await queue.next, isA<VideoRecordEventStart>());
    queue.waitingForStart = false;
    expect(await queue.next, isA<VideoRecordEventFinalize>());
    await queue.cancel();
    await source.close();
  });

  test('failed startup does not consume the next recording Start', () async {
    final source = StreamController<VideoRecordEvent>();
    final queue = CameraXRecordingEventQueue(source.stream)
      ..waitingForStart = true;
    source.add(_Finalize());
    await expectLater(queue.next, throwsA(isA<CameraException>()));
    source.add(_Start());
    expect(await queue.next, isA<VideoRecordEventStart>());
    await queue.cancel();
    await source.close();
  });
}
