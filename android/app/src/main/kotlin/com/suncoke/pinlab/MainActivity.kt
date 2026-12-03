package com.suncoke.pinlab

import android.content.Context
import android.location.Location
import android.location.LocationManager
import android.location.provider.ProviderProperties
import android.os.Build
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Android mock-location implementation.
 * Uses the OS-supported test provider (LocationManager.addTestProvider).
 * Only works when:
 *  - the app declares ACCESS_MOCK_LOCATION, AND
 *  - the user picks PinLab under Settings > Developer options > Select mock location app.
 * That is Android's documented developer-testing pathway, not a hack
 * around the OS. Games / banking / ride apps may detect mock locations
 * and ban accounts — do not use it against other services' terms.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "pinlab/mock_location"
    private val providerName = LocationManager.GPS_PROVIDER

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setMockLocation" -> {
                        val lat = call.argument<Double>("lat")
                        val lon = call.argument<Double>("lon")
                        if (lat == null || lon == null) {
                            result.error("BAD_ARGS", "lat/lon required", null)
                            return@setMethodCallHandler
                        }
                        try {
                            setMock(lat, lon)
                            result.success(true)
                        } catch (e: SecurityException) {
                            result.error("NOT_MOCK_APP",
                                "Pick PinLab in Developer options > Select mock location app first.", null)
                        } catch (e: Exception) {
                            result.error("MOCK_FAILED", e.message, null)
                        }
                    }
                    "clearMockLocation" -> {
                        try {
                            clearMock()
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("CLEAR_FAILED", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun locationManager() =
        getSystemService(Context.LOCATION_SERVICE) as LocationManager

    private fun setMock(lat: Double, lon: Double) {
        val lm = locationManager()
        try { lm.removeTestProvider(providerName) } catch (_: Exception) {}
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            lm.addTestProvider(providerName, false, false, false, false,
                true, true, true, ProviderProperties.POWER_USAGE_LOW,
                ProviderProperties.ACCURACY_FINE)
        } else {
            @Suppress("DEPRECATION")
            lm.addTestProvider(providerName, false, false, false, false,
                true, true, true, 0, 5)
        }
        lm.setTestProviderEnabled(providerName, true)
        val loc = Location(providerName).apply {
            latitude = lat
            longitude = lon
            altitude = 0.0
            accuracy = 3f
            time = System.currentTimeMillis()
            elapsedRealtimeNanos = SystemClock.elapsedRealtimeNanos()
        }
        lm.setTestProviderLocation(providerName, loc)
    }

    private fun clearMock() {
        val lm = locationManager()
        try { lm.setTestProviderEnabled(providerName, false) } catch (_: Exception) {}
        try { lm.removeTestProvider(providerName) } catch (_: Exception) {}
    }
}
