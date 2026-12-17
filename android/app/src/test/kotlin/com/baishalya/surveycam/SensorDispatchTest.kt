package com.baishalya.surveycam

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.annotation.LooperMode
import org.robolectric.shadows.ShadowSensor
import org.robolectric.shadows.ShadowSensorManager
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], manifest = Config.NONE)
@LooperMode(LooperMode.Mode.PAUSED)
class SensorDispatchTest {
    private class Sink : EventChannel.EventSink {
        val values = mutableListOf<DoubleArray>()
        override fun success(value: Any?) {
            assertSame(Looper.getMainLooper(), Looper.myLooper())
            values.add(value as DoubleArray)
        }
        override fun error(code: String, message: String?, details: Any?) { fail(code) }
        override fun endOfStream() {}
    }

    private fun field(target: Any, name: String): Any? =
        target.javaClass.getDeclaredField(name).also { it.isAccessible = true }.get(target)

    private fun onWorker(handler: Handler, action: () -> Unit) {
        assertNotSame(Looper.getMainLooper(), handler.looper)
        val finished = CountDownLatch(1)
        var failure: Throwable? = null
        handler.post {
            try { action() } catch (error: Throwable) { failure = error }
            finally { finished.countDown() }
        }
        assertTrue(finished.await(5, TimeUnit.SECONDS))
        failure?.let { throw it }
    }

    @Test fun sensorCopiesValuesAndDropsQueuedDeliveryAfterCancelOrRestart() {
        val manager = RuntimeEnvironment.getApplication().getSystemService(Context.SENSOR_SERVICE) as SensorManager
        shadowOf(manager).addSensor(ShadowSensor.newInstance(Sensor.TYPE_ACCELEROMETER))
        val handler = Class.forName("dev.fluttercommunity.plus.sensors.StreamHandlerImpl")
            .getDeclaredConstructor(SensorManager::class.java, Int::class.javaPrimitiveType)
            .newInstance(manager, Sensor.TYPE_ACCELEROMETER) as EventChannel.StreamHandler
        val first = Sink()
        handler.onListen(null, first)
        val worker = field(handler, "workerHandler") as Handler
        val listener = field(handler, "sensorEventListener") as SensorEventListener
        val event = ShadowSensorManager.createSensorEvent(3, Sensor.TYPE_ACCELEROMETER)
        event.values[0] = 7f
        onWorker(worker) { listener.onSensorChanged(event) }
        event.values[0] = 99f
        assertTrue(first.values.isEmpty())
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(7.0, first.values.single()[0], 0.0)
        onWorker(worker) { listener.onSensorChanged(event) }
        handler.onCancel(null)
        val second = Sink()
        handler.onListen(null, second)
        // Simulate an old callback already running during cancellation.
        listener.onSensorChanged(event)
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(1, first.values.size)
        assertTrue(second.values.isEmpty())
        handler.onCancel(null)
        assertFalse(shadowOf(manager).hasListener(listener))
        assertNull(field(handler, "worker"))
    }

    @Test fun compassDispatchesOnWorkerAndCannotReplyToCancelledSubscription() {
        val context = RuntimeEnvironment.getApplication()
        val manager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
        shadowOf(manager).addSensor(ShadowSensor.newInstance(Sensor.TYPE_ROTATION_VECTOR))
        val plugin = Class.forName("com.hemanthraj.fluttercompass.FlutterCompassPlugin")
            .getDeclaredConstructor().newInstance()
        plugin.javaClass.getDeclaredMethod("getSensors", Context::class.java).also {
            it.isAccessible = true
            it.invoke(plugin, context)
        }
        val stream = plugin as EventChannel.StreamHandler
        val sink = Sink()
        stream.onListen(null, sink)
        val worker = field(plugin, "sensorHandler") as Handler
        val listener = field(plugin, "sensorEventListener") as SensorEventListener
        val event = ShadowSensorManager.createSensorEvent(4, Sensor.TYPE_ROTATION_VECTOR)
        event.values[3] = 1f
        onWorker(worker) { listener.onSensorChanged(event) }
        assertTrue(sink.values.isEmpty())
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(1, sink.values.size)
        assertTrue(sink.values.single()[0].isFinite())
        stream.onCancel(null)
        val next = Sink()
        stream.onListen(null, next)
        listener.javaClass.getDeclaredField("compassUpdateNextTimestamp").also {
            it.isAccessible = true
            it.setLong(listener, 0L)
        }
        listener.onSensorChanged(event)
        shadowOf(Looper.getMainLooper()).idle()
        assertEquals(1, sink.values.size)
        assertTrue(next.values.isEmpty())
        stream.onCancel(null)
        assertFalse(shadowOf(manager).hasListener(listener))
        assertNull(field(plugin, "sensorWorker"))
    }
}
