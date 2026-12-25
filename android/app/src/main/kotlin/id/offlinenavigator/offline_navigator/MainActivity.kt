package id.offlinenavigator.offline_navigator

import android.os.Handler
import android.os.Looper
import com.valhalla.valhalla.Valhalla
import com.valhalla.valhalla.config.ValhallaConfigFactory
import com.valhalla.valhalla.config.ValhallaConfigManager
import com.valhalla.valhalla.files.ValhallaFile
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Bridges Dart to the on-device Valhalla engine. Requests and responses are raw Valhalla JSON so
 * that all request building and parsing stays in (testable) Dart code.
 */
class MainActivity : FlutterActivity() {
    private val executor = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    // Only touched from the executor thread.
    private var engine: Valhalla? = null
    private var engineKey: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "offline_navigator/routing")
            .setMethodCallHandler { call, result ->
                if (call.method != "route") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val tar = call.argument<String>("tileExtract")
                val request = call.argument<String>("request")
                if (tar == null || request == null) {
                    result.error("bad_args", "tileExtract and request are required", null)
                    return@setMethodCallHandler
                }
                executor.execute {
                    try {
                        val response = engineFor(tar).routeRaw(request)
                        main.post { result.success(response) }
                    } catch (e: Throwable) {
                        // Throwable: a missing native library raises an Error, not an Exception.
                        main.post { result.error("routing_failed", e.message, null) }
                    }
                }
            }
    }

    private fun engineFor(tar: String): Valhalla {
        val file = File(tar)
        require(file.isFile) { "routing tiles not found: $tar" }
        // An updated package reuses the path, so the timestamp is part of the key.
        val key = "$tar:${file.lastModified()}:${file.length()}"
        engine?.takeIf { engineKey == key }?.let { return it }
        engine?.close()
        engine = null
        val manager =
            ValhallaConfigManager(applicationContext, ValhallaFile(applicationContext, "valhalla.json"))
        manager.writeConfig(ValhallaConfigFactory.usingTileExtract(tar))
        return Valhalla(manager.getAbsolutePath()).also {
            engine = it
            engineKey = key
        }
    }

    override fun onDestroy() {
        executor.execute {
            engine?.close()
            engine = null
        }
        executor.shutdown()
        super.onDestroy()
    }
}
