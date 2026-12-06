package com.clearnet.adshield

import android.content.Intent
import com.clearnet.adshield.bridge.VpnMethodChannelHandler
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var vpnChannelHandler: VpnMethodChannelHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        vpnChannelHandler = VpnMethodChannelHandler(
            this,
            flutterEngine.dartExecutor.binaryMessenger
        )
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        vpnChannelHandler?.onActivityResult(requestCode, resultCode)
    }
}
