import 'dart:async';

/// Serializes whole recording transitions, including overlay preparation and
/// segment finalization. The repository queue alone only covers native calls.
class CameraSessionQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() operation) {
    final result = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        result.complete(await operation());
      } catch (error, stack) {
        result.completeError(error, stack);
      }
    });
    return result.future;
  }
}

/// A fast Home/resume can supersede queued lifecycle handlers, but must never
/// discard the obligation to save the recording that native onPause stopped.
class RecordingLifecycleStopLatch {
  bool _pending = false;

  void observe({required bool isResumed, required bool recordingMayBeActive}) {
    if (!isResumed && recordingMayBeActive) _pending = true;
  }

  bool takePendingStop() {
    final pending = _pending;
    _pending = false;
    return pending;
  }
}
