// Adapted from Flutter camera_android_camerax 0.7.1+2 (BSD-3-Clause).
package io.flutter.plugins.camerax;

import android.Manifest;
import android.content.pm.PackageManager;
import androidx.annotation.NonNull;
import androidx.camera.video.PendingRecording;
import androidx.camera.video.Recording;
import androidx.camera.video.VideoRecordEvent;
import androidx.core.content.ContextCompat;

/** Records stop/finalize at the native boundary, before asynchronous Dart lifecycle delivery. */
class PendingRecordingProxyApi extends PigeonApiPendingRecording {
  PendingRecordingProxyApi(@NonNull ProxyApiRegistrar registrar) { super(registrar); }

  @NonNull @Override public ProxyApiRegistrar getPigeonRegistrar() {
    return (ProxyApiRegistrar) super.getPigeonRegistrar();
  }

  @NonNull @Override public PendingRecording asPersistentRecording(PendingRecording instance) {
    // SurveyCam switches lenses using finalized segments, never a persistent recorder.
    // Keep this safety contract even if a caller accidentally requests persistence.
    return instance;
  }

  @NonNull @Override public PendingRecording withAudioEnabled(PendingRecording instance, boolean muted) {
    return ContextCompat.checkSelfPermission(getPigeonRegistrar().getContext(), Manifest.permission.RECORD_AUDIO)
        == PackageManager.PERMISSION_GRANTED ? instance.withAudioEnabled(muted) : instance;
  }

  @NonNull @Override public Recording start(PendingRecording instance, @NonNull VideoRecordEventListener listener) {
    final SiteSnapCameraLifecycle gate =
        SiteSnapCameraLifecycle.forOwner(getPigeonRegistrar().getLifecycleOwner());
    final Object token = gate.beginRecording();
    try {
      final Recording recording = instance.start(
          ContextCompat.getMainExecutor(getPigeonRegistrar().getContext()), event -> {
            // Always release native state, even after the Flutter engine detached.
            if (event instanceof VideoRecordEvent.Finalize) gate.finalized(token);
            if (!getPigeonRegistrar().getIgnoreCallsToDart()) listener.onEvent(event);
          });
      gate.attachRecording(token, recording);
      return recording;
    } catch (RuntimeException error) {
      gate.finalized(token);
      throw error;
    }
  }
}
