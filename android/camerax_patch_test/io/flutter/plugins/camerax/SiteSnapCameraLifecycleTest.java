package io.flutter.plugins.camerax;

import static org.junit.Assert.*;
import static org.mockito.Mockito.*;

import androidx.camera.video.Recording;
import androidx.lifecycle.Lifecycle;
import androidx.lifecycle.LifecycleOwner;
import androidx.lifecycle.LifecycleRegistry;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk = 35, manifest = Config.NONE)
public class SiteSnapCameraLifecycleTest {
  private static class Host implements LifecycleOwner {
    final LifecycleRegistry lifecycle = new LifecycleRegistry(this);
    @Override public Lifecycle getLifecycle() { return lifecycle; }
  }
  private Host host;
  private SiteSnapCameraLifecycle gate;
  @Before public void setUp() {
    host = new Host();
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    gate = SiteSnapCameraLifecycle.forOwner(host);
  }
  private Object record(Recording recording) {
    final Object token = gate.beginRecording();
    gate.attachRecording(token, recording);
    return token;
  }
  @Test public void idleLifecycleStillFollowsHost() {
    assertSame(gate, SiteSnapCameraLifecycle.forOwner(host));
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    assertEquals(Lifecycle.State.CREATED, gate.getLifecycle().getCurrentState());
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    assertEquals(Lifecycle.State.RESUMED, gate.getLifecycle().getCurrentState());
  }
  @Test public void stopsBeforeCameraSourceIsDetachedAndWaitsForFinalizeOnResume() {
    final Recording recording = mock(Recording.class);
    final Object token = record(recording);
    host.lifecycle.setCurrentState(Lifecycle.State.STARTED);
    verify(recording).stop();
    // Camera may finish its last frames while the Activity is still STARTED.
    assertEquals(Lifecycle.State.STARTED, gate.getLifecycle().getCurrentState());
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    assertEquals(Lifecycle.State.CREATED, gate.getLifecycle().getCurrentState());
    verify(recording, times(1)).stop();
    assertThrows(IllegalStateException.class, gate::beginRecording);
    gate.finalized(token);
    assertEquals(Lifecycle.State.RESUMED, gate.getLifecycle().getCurrentState());
  }
  @Test public void repeatedStopStartEventsCannotReopenAStoppingSource() {
    final Object token = record(mock(Recording.class));
    for (int i = 0; i < 10; i++) {
      host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
      host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
      assertEquals(Lifecycle.State.CREATED, gate.getLifecycle().getCurrentState());
    }
    gate.finalized(token);
    assertEquals(Lifecycle.State.RESUMED, gate.getLifecycle().getCurrentState());
  }
  @Test public void manualStopAlsoBlocksBackgroundReactivationUntilFinalize() {
    final Recording recording = mock(Recording.class);
    final Object token = record(recording);
    SiteSnapCameraLifecycle.stopRequested(recording);
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    verify(recording, never()).stop(); // Proxy already owns this Stop.
    assertEquals(Lifecycle.State.CREATED, gate.getLifecycle().getCurrentState());
    gate.finalized(token);
    assertEquals(Lifecycle.State.RESUMED, gate.getLifecycle().getCurrentState());
  }
  @Test public void stopBeforeRecordingHandleArrivesIsNotLost() {
    final Object token = gate.beginRecording();
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    final Recording recording = mock(Recording.class);
    gate.attachRecording(token, recording);
    verify(recording).stop();
    gate.finalized(token);
    assertEquals(Lifecycle.State.CREATED, gate.getLifecycle().getCurrentState());
  }
  @Test public void staleFinalizeCannotUnlockNewSession() {
    final Object old = record(mock(Recording.class));
    gate.finalized(old);
    final Object current = record(mock(Recording.class));
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    gate.finalized(old);
    assertEquals(Lifecycle.State.CREATED, gate.getLifecycle().getCurrentState());
    gate.finalized(current);
    assertEquals(Lifecycle.State.RESUMED, gate.getLifecycle().getCurrentState());
  }
  @Test public void finalizeAfterDestroyDoesNotResurrectCamera() {
    final Object token = record(mock(Recording.class));
    host.lifecycle.setCurrentState(Lifecycle.State.DESTROYED);
    gate.finalized(token);
    assertEquals(Lifecycle.State.DESTROYED, gate.getLifecycle().getCurrentState());
    assertThrows(IllegalStateException.class, () -> SiteSnapCameraLifecycle.forOwner(host));
  }
  @Test public void cannotStartRecordingInBackground() {
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    assertThrows(IllegalStateException.class, gate::beginRecording);
  }
}
