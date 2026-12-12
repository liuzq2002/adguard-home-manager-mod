package com.liuzq2002.adguard_home_manager

import android.app.Activity
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.roundToInt

internal class NavLightTilt(private val activity: Activity) :
    EventChannel.StreamHandler, SensorEventListener {
    private val manager = activity.getSystemService(SensorManager::class.java)
    private val sensor = manager?.getDefaultSensor(Sensor.TYPE_GRAVITY)
        ?: manager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private var sink: EventChannel.EventSink? = null
    private var resumed = false
    private var lastStep: Int? = null
    private var smoothedX: Double? = null
    private var smoothedY: Double? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        lastStep = null
        if (resumed) start()
    }

    override fun onCancel(arguments: Any?) {
        manager?.unregisterListener(this)
        sink = null
    }

    fun resume() {
        resumed = true
        if (sink != null) start()
    }

    fun pause() {
        resumed = false
        manager?.unregisterListener(this)
    }

    private fun start() {
        val source = sensor ?: return
        manager?.registerListener(this, source, SensorManager.SENSOR_DELAY_UI)
    }

    @Suppress("DEPRECATION")
    override fun onSensorChanged(event: SensorEvent) {
        val rawX = event.values[0].toDouble()
        val rawY = event.values[1].toDouble()
        val x = if (event.sensor.type == Sensor.TYPE_ACCELEROMETER)
            smoothedX?.let { it + 0.22 * (rawX - it) } ?: rawX else rawX
        val y = if (event.sensor.type == Sensor.TYPE_ACCELEROMETER)
            smoothedY?.let { it + 0.22 * (rawY - it) } ?: rawY else rawY
        smoothedX = x
        smoothedY = y
        val angle = if (x * x + y * y < 1.0) {
            -PI / 2
        } else {
            when (activity.windowManager.defaultDisplay.rotation) {
                Surface.ROTATION_90 -> atan2(x, y)
                Surface.ROTATION_180 -> atan2(y, -x)
                Surface.ROTATION_270 -> atan2(-x, -y)
                else -> atan2(-y, x)
            }
        }
        val stepSize = PI / 60
        val step = (angle / stepSize).roundToInt()
        if (step == lastStep) return
        lastStep = step
        sink?.success(step * stepSize)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
}
