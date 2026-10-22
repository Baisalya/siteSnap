import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:surveycam/features/camera/application/camera_session_queue.dart';

void main() {
  test('quick resume cannot discard a recording lifecycle Stop', () {
    final latch = RecordingLifecycleStopLatch();
    latch.observe(isResumed: false, recordingMayBeActive: true);
    latch.observe(isResumed: true, recordingMayBeActive: true);
    expect(latch.takePendingStop(), isTrue);
    expect(latch.takePendingStop(), isFalse);
  });

  test(
      'idle transitions do not request Stop, and a later interruption survives',
      () {
    final latch = RecordingLifecycleStopLatch();
    latch.observe(isResumed: false, recordingMayBeActive: false);
    expect(latch.takePendingStop(), isFalse);
    latch.observe(isResumed: false, recordingMayBeActive: true);
    expect(latch.takePendingStop(), isTrue);
    latch.observe(isResumed: false, recordingMayBeActive: true);
    expect(latch.takePendingStop(), isTrue);
  });

  test('switch finalization cannot overlap Stop or background disposal',
      () async {
    final queue = CameraSessionQueue();
    final finalized = Completer<void>();
    final events = <String>[];
    final switching = queue.run(() async {
      events.add('segment-stop');
      await finalized.future;
      events.add('segment-finalized');
      events.add('lens-switch');
    });
    final stop = queue.run(() async => events.add('stop-and-save'));
    final background = queue.run(() async => events.add('dispose'));
    await Future<void>.delayed(Duration.zero);
    expect(events, ['segment-stop']);
    finalized.complete();
    await Future.wait([switching, stop, background]);
    expect(events, [
      'segment-stop',
      'segment-finalized',
      'lens-switch',
      'stop-and-save',
      'dispose',
    ]);
  });

  test('failed transition does not prevent queued cleanup', () async {
    final queue = CameraSessionQueue();
    final failed = queue.run<void>(() async => throw StateError('camera lost'));
    final cleanup = queue.run(() async => 'disposed');
    await expectLater(failed, throwsStateError);
    expect(await cleanup, 'disposed');
  });
}
