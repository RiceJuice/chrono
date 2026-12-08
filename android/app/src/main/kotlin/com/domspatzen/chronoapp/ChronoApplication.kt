package com.domspatzen.chronoapp

import android.app.Application
import com.istornz.live_activities.LiveActivityManagerHolder

/**
 * Registriert den Live-Activity-Manager pro Prozess statt pro Activity. So kann
 * ein Stundenplan-Push die laufende Benachrichtigung auch dann aktualisieren,
 * wenn Android nur den Hintergrund-Prozess fuer Firebase Messaging startet.
 */
class ChronoApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        LiveActivityManagerHolder.instance = ChronoLiveActivityManager(this)
    }
}
