package io.flutter.plugins.camerax;

import static org.junit.Assert.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import android.content.Context;
import androidx.camera.video.PendingRecording;
import androidx.camera.video.Recording;
import androidx.camera.video.VideoRecordEvent;
import androidx.core.util.Consumer;
import androidx.lifecycle.Lifecycle;
import androidx.lifecycle.LifecycleOwner;
import androidx.lifecycle.LifecycleRegistry;
import androidx.test.core.app.ApplicationProvider;
import java.util.concurrent.Executor;
import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.mockito.ArgumentCaptor;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk = 35, manifest = Config.NONE)
public class SiteSnapRecordingProxyTest {
  private final class Host implements LifecycleOwner {
    final LifecycleRegistry lifecycle = new LifecycleRegistry(this);
    @Override public Lifecycle getLifecycle() { return lifecycle; }
  }
  private Host host;
  private TestProxyApiRegistrar registrar;
  private PendingRecordingProxyApi api;
  @Before public void setUp() {
    host = new Host();
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    registrar = new TestProxyApiRegistrar() {
      @Override public Context getContext() { return ApplicationProvider.getApplicationContext(); }
      @Override public LifecycleOwner getLifecycleOwner() { return host; }
    };
    api = new PendingRecordingProxyApi(registrar);
  }
  @Test public void persistentRequestsCannotReenableTheCrashingMode() {
    final PendingRecording pending = mock(PendingRecording.class);
    assertSame(pending, api.asPersistentRecording(pending));
    verifyNoInteractions(pending);
  }
  @SuppressWarnings("unchecked")
  @Test public void detachedFinalizeStillUnlocksNativeLifecycleWithoutCallingDart() {
    final PendingRecording pending = mock(PendingRecording.class);
    final Recording recording = mock(Recording.class);
    final VideoRecordEventListener listener = mock(VideoRecordEventListener.class);
    when(pending.start(any(Executor.class), any())).thenReturn(recording);
    api.start(pending, listener);
    final ArgumentCaptor<Consumer<VideoRecordEvent>> events = ArgumentCaptor.forClass(Consumer.class);
    verify(pending).start(any(), events.capture());
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    final SiteSnapCameraLifecycle gate = SiteSnapCameraLifecycle.forOwner(host);
    assertEquals(Lifecycle.State.CREATED, gate.getLifecycle().getCurrentState());
    registrar.setIgnoreCallsToDart(true);
    events.getValue().accept(mock(VideoRecordEvent.Finalize.class));
    assertEquals(Lifecycle.State.RESUMED, gate.getLifecycle().getCurrentState());
    verifyNoInteractions(listener);
  }
  @Test public void synchronousStartFailureDoesNotLeaveLifecycleLocked() {
    final PendingRecording pending = mock(PendingRecording.class);
    when(pending.start(any(Executor.class), any())).thenThrow(new IllegalStateException("start failed"));
    assertThrows(IllegalStateException.class, () -> api.start(pending, mock(VideoRecordEventListener.class)));
    final SiteSnapCameraLifecycle gate = SiteSnapCameraLifecycle.forOwner(host);
    final Object next = gate.beginRecording();
    gate.finalized(next);
    assertEquals(Lifecycle.State.RESUMED, gate.getLifecycle().getCurrentState());
  }
  @Test public void closeProxyClaimsStopBeforeLifecyclePause() {
    final PendingRecording pending = mock(PendingRecording.class);
    final Recording recording = mock(Recording.class);
    when(pending.start(any(Executor.class), any())).thenReturn(recording);
    api.start(pending, mock(VideoRecordEventListener.class));
    new RecordingProxyApi(registrar).close(recording);
    host.lifecycle.setCurrentState(Lifecycle.State.CREATED);
    host.lifecycle.setCurrentState(Lifecycle.State.RESUMED);
    verify(recording).close();
    verify(recording, never()).stop();
    assertEquals(Lifecycle.State.CREATED,
        SiteSnapCameraLifecycle.forOwner(host).getLifecycle().getCurrentState());
  }
}
