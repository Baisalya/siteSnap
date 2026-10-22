package io.flutter.plugins.camerax;

import android.util.Log;
import androidx.annotation.NonNull;
import androidx.camera.video.Recording;
import androidx.lifecycle.Lifecycle;
import androidx.lifecycle.LifecycleEventObserver;
import androidx.lifecycle.LifecycleOwner;
import androidx.lifecycle.LifecycleRegistry;
import java.util.WeakHashMap;

/** Main-thread lifecycle barrier: never reactivate a stopping Recorder's camera source. */
final class SiteSnapCameraLifecycle implements LifecycleOwner, LifecycleEventObserver {
  private static final WeakHashMap<LifecycleOwner, SiteSnapCameraLifecycle> OWNERS =
      new WeakHashMap<>();
  private static final WeakHashMap<Recording, SiteSnapCameraLifecycle> RECORDINGS =
      new WeakHashMap<>();

  static SiteSnapCameraLifecycle forOwner(LifecycleOwner owner) {
    if (owner == null || owner.getLifecycle().getCurrentState() == Lifecycle.State.DESTROYED) {
      throw new IllegalStateException("Camera Activity is no longer available");
    }
    SiteSnapCameraLifecycle gate = OWNERS.get(owner);
    if (gate == null) {
      gate = new SiteSnapCameraLifecycle(owner.getLifecycle());
      OWNERS.put(owner, gate);
      owner.getLifecycle().addObserver(gate);
    }
    return gate;
  }

  static void stopRequested(Recording recording) {
    final SiteSnapCameraLifecycle gate = RECORDINGS.get(recording);
    if (gate != null) gate.stopRequested = true;
  }

  private final Lifecycle source;
  private final LifecycleRegistry registry = new LifecycleRegistry(this);
  private Object session;
  private Recording recording;
  private boolean stopRequested;
  private boolean suspendedUntilFinalize;

  SiteSnapCameraLifecycle(Lifecycle source) {
    this.source = source;
    syncState();
  }

  @NonNull @Override public Lifecycle getLifecycle() { return registry; }

  Object beginRecording() {
    if (session != null || source.getCurrentState() != Lifecycle.State.RESUMED) {
      throw new IllegalStateException("Camera must be resumed with no recording finalizing");
    }
    session = new Object();
    stopRequested = false;
    return session;
  }

  void attachRecording(Object token, Recording value) {
    if (session != token) return;
    recording = value;
    RECORDINGS.put(value, this);
    if (stopRequested) value.stop();
  }

  void finalized(Object token) {
    if (session != token) return; // A late callback must not unlock a newer recording.
    if (recording != null) RECORDINGS.remove(recording);
    recording = null;
    session = null;
    stopRequested = false;
    suspendedUntilFinalize = false;
    Log.i("SiteSnapLifecycle", "Recorder finalized; lifecycle barrier released");
    syncState();
  }

  @Override public void onStateChanged(@NonNull LifecycleOwner owner, @NonNull Lifecycle.Event event) {
    if (event == Lifecycle.Event.ON_PAUSE || event == Lifecycle.Event.ON_STOP
        || event == Lifecycle.Event.ON_DESTROY) {
      // Native onPause precedes CameraX's onStop and Flutter's asynchronous paused callback.
      // Stop while the source can still deliver its last frames. No UI-thread waiting.
      if (session != null && !stopRequested) {
        stopRequested = true;
        Log.i("SiteSnapLifecycle", "Stopping recording before Activity camera teardown");
        if (recording != null) recording.stop();
      }
      if (session != null && event != Lifecycle.Event.ON_PAUSE) {
        suspendedUntilFinalize = true;
      }
    }
    syncState();
    if (event == Lifecycle.Event.ON_DESTROY) {
      source.removeObserver(this);
      OWNERS.remove(owner);
    }
  }

  private void syncState() {
    Lifecycle.State target = source.getCurrentState();
    if (suspendedUntilFinalize && session != null && target.isAtLeast(Lifecycle.State.STARTED)) {
      target = Lifecycle.State.CREATED;
      Log.i("SiteSnapLifecycle", "Deferring camera reactivation until Recorder Finalize");
    }
    if (registry.getCurrentState() != Lifecycle.State.DESTROYED) registry.setCurrentState(target);
  }
}
