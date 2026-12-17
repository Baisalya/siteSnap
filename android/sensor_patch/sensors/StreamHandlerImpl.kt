package dev.fluttercommunity.plus.sensors

import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.EventChannel.EventSink

// Based on sensors_plus 7.1.0 (see sensors_plus.LICENSE). Some OEMs make a
// blocking DisplayManager Binder call before dispatching a sensor event. Keep
// that dispatch off the UI thread, but deliver Flutter messages on the UI thread.
internal class StreamHandlerImpl(
    private val sensorManager: SensorManager,
    private val sensorType: Int
) : EventChannel.StreamHandler {
    @Volatile private var sensorEventListener: SensorEventListener? = null
    private var sensor: Sensor? = null
    private var worker: HandlerThread? = null
    private var workerHandler: Handler? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val timestampMicroAtBoot =
        System.currentTimeMillis() * 1000 - SystemClock.elapsedRealtimeNanos() / 1000

    var samplingPeriod = 200000
        set(value) {
            field = value
            val listener = sensorEventListener ?: return
            sensorManager.unregisterListener(listener)
            sensorManager.registerListener(listener, sensor, value, workerHandler)
        }

    override fun onListen(arguments: Any?, events: EventSink) {
        onCancel(null)
        sensor = sensorManager.getDefaultSensor(sensorType)
        if (sensor == null) {
            events.error("NO_SENSOR", "Sensor not found",
                "It seems that your device has no ${getSensorName(sensorType)} sensor")
            return
        }
        worker = HandlerThread("SurveyCam-sensor-$sensorType").also { it.start() }
        workerHandler = Handler(worker!!.looper)
        val listener = object : SensorEventListener {
            override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {}
            override fun onSensorChanged(event: SensorEvent) {
                val values = DoubleArray(event.values.size + 1)
                event.values.forEachIndexed { index, value -> values[index] = value.toDouble() }
                values[event.values.size] =
                    (timestampMicroAtBoot + event.timestamp / 1000).toDouble()
                val source = this
                mainHandler.post {
                    if (sensorEventListener === source) events.success(values)
                }
            }
        }
        sensorEventListener = listener
        sensorManager.registerListener(listener, sensor, samplingPeriod, workerHandler)
    }

    override fun onCancel(arguments: Any?) {
        val listener = sensorEventListener
        sensorEventListener = null
        if (listener != null) sensorManager.unregisterListener(listener)
        mainHandler.removeCallbacksAndMessages(null)
        worker?.quitSafely()
        worker = null
        workerHandler = null
        sensor = null
    }

    private fun getSensorName(type: Int) = when (type) {
        Sensor.TYPE_ACCELEROMETER -> "Accelerometer"
        Sensor.TYPE_LINEAR_ACCELERATION -> "User Accelerometer"
        Sensor.TYPE_GYROSCOPE -> "Gyroscope"
        Sensor.TYPE_MAGNETIC_FIELD -> "Magnetometer"
        Sensor.TYPE_PRESSURE -> "Barometer"
        else -> "Undefined"
    }
}
