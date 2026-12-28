package com.example.smartwatch_app

import android.app.Activity
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.WindowManager
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView

class SosLockScreenActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        activeActivity = this

        // Show only this SOS view over the keyguard and keep it awake until cleared.
        setShowWhenLocked(true)
        setTurnScreenOn(true)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        setContentView(createSosView(intent.getBooleanExtra(EXTRA_CONNECTION_LOST, false)))
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        setContentView(createSosView(intent.getBooleanExtra(EXTRA_CONNECTION_LOST, false)))
    }

    override fun onDestroy() {
        if (activeActivity === this) activeActivity = null
        super.onDestroy()
    }

    private fun createSosView(connectionLost: Boolean): LinearLayout {
        val backgroundColor = Color.rgb(12, 48, 36)
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(28), dp(28), dp(28), dp(28))
            setBackgroundColor(backgroundColor)
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(dp(28), dp(32), dp(28), dp(32))
            setBackground(GradientDrawable().apply {
                setColor(Color.WHITE)
                cornerRadius = dp(24).toFloat()
            })
        }
        card.addView(ImageView(this).apply {
            setImageResource(android.R.drawable.ic_dialog_alert)
            imageTintList = android.content.res.ColorStateList.valueOf(Color.rgb(190, 32, 32))
            contentDescription = "Emergency alert"
        }, LinearLayout.LayoutParams(dp(56), dp(56)))
        card.addView(TextView(this).apply {
            text = if (connectionLost) "SOS STATUS UNKNOWN" else "SOS ACTIVE"
            textSize = 28f
            setTextColor(Color.rgb(160, 24, 24))
            setTypeface(typeface, Typeface.BOLD)
            gravity = Gravity.CENTER
            setPadding(0, dp(18), 0, dp(10))
        })
        card.addView(TextView(this).apply {
            text = if (connectionLost) "Watch disconnected. SOS was last reported active."
                else "The watch has triggered an emergency alert"
            textSize = 17f
            setTextColor(Color.rgb(40, 40, 40))
            gravity = Gravity.CENTER
        })

        root.addView(
            card,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )
        return root
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()

    companion object {
        const val EXTRA_CONNECTION_LOST = "connectionLost"
        private var activeActivity: SosLockScreenActivity? = null

        fun updateIfVisible(connectionLost: Boolean) {
            activeActivity?.let { it.setContentView(it.createSosView(connectionLost)) }
        }

        fun dismissIfVisible() {
            activeActivity?.finish()
        }
    }
}
