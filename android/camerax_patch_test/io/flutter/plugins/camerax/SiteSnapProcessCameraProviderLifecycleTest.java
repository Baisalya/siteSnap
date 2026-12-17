package io.flutter.plugins.camerax;

import static org.junit.Assert.assertSame;
import static org.junit.Assert.fail;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.mockStatic;
import static org.mockito.Mockito.verify;

import androidx.camera.lifecycle.ProcessCameraProvider;
import androidx.core.content.ContextCompat;
import com.google.common.util.concurrent.Futures;
import com.google.common.util.concurrent.ListenableFuture;
import java.util.Collections;
import java.util.concurrent.Executor;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.Consumer;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.mockito.ArgumentCaptor;
import org.mockito.MockedStatic;
import org.robolectric.RobolectricTestRunner;

@RunWith(RobolectricTestRunner.class)
public class SiteSnapProcessCameraProviderLifecycleTest {
  @Test
  public void providerSuccessAfterEngineDetachDoesNotEnterCodec() {
    final TestProxyApiRegistrar registrar = new TestProxyApiRegistrar();
    final ProcessCameraProvider provider = mock(ProcessCameraProvider.class);
    final Runnable reply = queueProviderReply(registrar, Futures.immediateFuture(provider), result ->
        registrar.getCodec().encodeMessage(Collections.singletonList(result.getOrNull())));

    registrar.setIgnoreCallsToDart(true);
    reply.run();
  }

  @Test
  public void providerFailureAfterEngineDetachDoesNotReply() {
    final TestProxyApiRegistrar registrar = new TestProxyApiRegistrar();
    final Runnable reply = queueProviderReply(
        registrar, Futures.immediateFailedFuture(new IllegalStateException("Camera unavailable")),
        result -> fail("A detached Flutter engine received the provider failure"));

    registrar.setIgnoreCallsToDart(true);
    reply.run();
  }

  @Test
  public void providerFailureWhileAttachedStillReplies() {
    final TestProxyApiRegistrar registrar = new TestProxyApiRegistrar();
    final IllegalStateException failure = new IllegalStateException("Camera unavailable");
    final AtomicReference<Throwable> received = new AtomicReference<>();
    final Runnable reply = queueProviderReply(registrar, Futures.immediateFailedFuture(failure),
        result -> received.set(result.exceptionOrNull().getCause()));

    reply.run();

    assertSame(failure, received.get());
  }

  private static Runnable queueProviderReply(
      TestProxyApiRegistrar registrar,
      ListenableFuture<ProcessCameraProvider> future,
      Consumer<ResultCompat<ProcessCameraProvider>> callback) {
    final Executor mainExecutor = mock(Executor.class);
    try (MockedStatic<ProcessCameraProvider> provider = mockStatic(ProcessCameraProvider.class);
        MockedStatic<ContextCompat> context = mockStatic(ContextCompat.class)) {
      provider.when(() -> ProcessCameraProvider.getInstance(registrar.getContext()))
          .thenReturn(future);
      context.when(() -> ContextCompat.getMainExecutor(registrar.getContext()))
          .thenReturn(mainExecutor);

      registrar.getPigeonApiProcessCameraProvider().getInstance(
          ResultCompat.asCompatCallback(result -> {
            callback.accept(result);
            return null;
          }));

      final ArgumentCaptor<Runnable> runnable = ArgumentCaptor.forClass(Runnable.class);
      verify(mainExecutor).execute(runnable.capture());
      return runnable.getValue();
    }
  }
}
