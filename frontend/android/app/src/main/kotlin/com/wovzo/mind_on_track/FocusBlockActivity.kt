package com.wovzo.mind_on_track

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

class FocusBlockActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val blockedPkg = intent.getStringExtra("blocked_package") ?: "This application"
        val appLabel = try {
            val info = packageManager.getApplicationInfo(blockedPkg, 0)
            packageManager.getApplicationLabel(info).toString()
        } catch (_: Exception) {
            blockedPkg
        }

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#121026"))
            setPadding(64, 64, 64, 64)
        }

        val title = TextView(this).apply {
            text = "Focus Session Active"
            textSize = 24f
            setTextColor(Color.WHITE)
            gravity = Gravity.CENTER
        }

        val message = TextView(this).apply {
            text = "$appLabel is restricted during your Mind On Track focus session."
            textSize = 15f
            setTextColor(Color.parseColor("#CCCCCC"))
            gravity = Gravity.CENTER
            setPadding(0, 24, 0, 48)
        }

        val returnBtn = Button(this).apply {
            text = "Return to Mind On Track"
            setBackgroundColor(Color.parseColor("#6C5CE7"))
            setTextColor(Color.WHITE)
            setOnClickListener {
                val mainIntent = Intent(this@FocusBlockActivity, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                }
                startActivity(mainIntent)
                finish()
            }
        }

        val emergencyBtn = Button(this).apply {
            text = "Emergency / Phone Dialer"
            setBackgroundColor(Color.parseColor("#1E1B3A"))
            setTextColor(Color.parseColor("#00D9C0"))
            setOnClickListener {
                startActivity(Intent(Intent.ACTION_DIAL))
                finish()
            }
        }

        val releaseBtn = Button(this).apply {
            text = "Stop Restrictions & Exit"
            setBackgroundColor(Color.TRANSPARENT)
            setTextColor(Color.parseColor("#FFB020"))
            setOnClickListener {
                val prefs = getSharedPreferences(FocusRestrictionPlugin.PREFS_NAME, MODE_PRIVATE)
                prefs.edit().clear().apply()
                stopService(Intent(this@FocusBlockActivity, AppUsageMonitorService::class.java))
                finish()
            }
        }

        root.addView(title)
        root.addView(message)
        root.addView(returnBtn)
        root.addView(emergencyBtn)
        root.addView(releaseBtn)
        setContentView(root)
    }
}
