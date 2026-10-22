// Adapted from Flutter camera_android_camerax 0.7.1+2 (BSD-3-Clause).
package io.flutter.plugins.camerax;

import androidx.annotation.NonNull;
import androidx.camera.video.Recording;

class RecordingProxyApi extends PigeonApiRecording {
  RecordingProxyApi(@NonNull ProxyApiRegistrar registrar) { super(registrar); }
  @Override public void close(Recording instance) {
    SiteSnapCameraLifecycle.stopRequested(instance);
    instance.close();
  }
  @Override public void stop(Recording instance) {
    SiteSnapCameraLifecycle.stopRequested(instance);
    instance.stop();
  }
  @Override public void pause(Recording instance) { instance.pause(); }
  @Override public void resume(Recording instance) { instance.resume(); }
}
