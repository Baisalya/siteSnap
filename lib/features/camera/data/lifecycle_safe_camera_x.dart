// This adapter is intentionally coupled to pinned camera_android_camerax 0.7.1+2.
// Keep its native patches and event-queue tests when upgrading that dependency.
// ignore_for_file: implementation_imports, invalid_use_of_visible_for_testing_member

import 'dart:async';

import 'package:async/async.dart';
import 'package:camera_android_camerax/camera_android_camerax.dart';
import 'package:camera_android_camerax/src/camerax_library.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart';

/// Upstream waits only for Start and silently consumes an early Finalize. A
/// lifecycle stop during startup would then leave the app's operation queue
/// waiting forever. Fail that start instead, without fabricating a Start event.
class CameraXRecordingEventQueue {
  CameraXRecordingEventQueue(Stream<VideoRecordEvent> source) {
    queue = StreamQueue(source.map(_validate));
  }

  late final StreamQueue<VideoRecordEvent> queue;

  bool waitingForStart = false;

  Future<VideoRecordEvent> get next => queue.next;
  Future<void> cancel() async => queue.cancel();

  VideoRecordEvent _validate(VideoRecordEvent event) {
    if (waitingForStart && event is VideoRecordEventFinalize) {
      throw CameraException(
        'recordingFinalizedBeforeStart',
        'Recording ended before it started. Keep the camera open and try again.',
      );
    }
    return event;
  }
}

class LifecycleSafeCameraX extends AndroidCameraCameraX {
  LifecycleSafeCameraX() {
    // The superclass creates its own eager subscription. Cancel that unused
    // queue so it cannot buffer every recording event for the app's lifetime.
    unawaited(super.videoRecordingEventStreamQueue.cancel());
  }

  late final CameraXRecordingEventQueue _events = CameraXRecordingEventQueue(
    AndroidCameraCameraX.videoRecordingEventStreamController.stream,
  );

  @override
  StreamQueue<VideoRecordEvent> get videoRecordingEventStreamQueue =>
      _events.queue;

  @override
  Future<void> startVideoCapturing(VideoCaptureOptions options) async {
    final events = _events;
    events.waitingForStart = true;
    try {
      await super.startVideoCapturing(options);
    } on CameraException catch (error) {
      if (error.code == 'recordingFinalizedBeforeStart') {
        // Finalize was already consumed. Never call upstream stop here: it
        // would wait for a second Finalize that will not arrive.
        try {
          await recording?.close();
        } finally {
          recording = null;
          pendingRecording = null;
          videoOutputPath = null;
          final capture = videoCapture;
          final provider = processCameraProvider;
          if (capture != null &&
              provider != null &&
              await provider.isBound(capture)) {
            await provider.unbind(<UseCase>[capture]);
          }
        }
      }
      rethrow;
    } finally {
      events.waitingForStart = false;
    }
  }
}
