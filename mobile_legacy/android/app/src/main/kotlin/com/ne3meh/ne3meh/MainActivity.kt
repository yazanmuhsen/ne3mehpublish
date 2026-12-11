package com.ne3meh.ne3meh

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The high-importance channel pushes are delivered on (PFR-NA-01, docs/contracts/na.md).
        val channel = NotificationChannel("ne3meh_default", "Ne3meh", NotificationManager.IMPORTANCE_HIGH)
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
