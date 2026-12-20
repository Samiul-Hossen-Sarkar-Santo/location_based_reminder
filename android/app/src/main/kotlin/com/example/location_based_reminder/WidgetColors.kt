package com.example.location_based_reminder

import android.content.Context
import android.os.Build
import android.widget.RemoteViews
import androidx.annotation.ColorRes

/**
 * Sets a TextView's colour from a colour resource. On Android 12+ the home
 * screen resolves it, so the widget follows the system light/dark theme
 * (values / values-night) even when the theme changes later; older versions
 * get the colour for the current theme.
 */
fun RemoteViews.setTextColorRes(ctx: Context, viewId: Int, @ColorRes color: Int) {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        setColorStateList(viewId, "setTextColor", color)
    } else {
        setTextColor(viewId, ctx.getColor(color))
    }
}
