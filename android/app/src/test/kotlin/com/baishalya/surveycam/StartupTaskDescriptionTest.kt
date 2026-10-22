package com.baishalya.surveycam

import android.app.Activity
import android.app.ActivityManager
import android.graphics.Color
import org.junit.Assert.*
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.Implementation
import org.robolectric.annotation.Implements
import org.robolectric.annotation.LooperMode
import org.robolectric.shadow.api.Shadow
import org.robolectric.shadows.ShadowActivity

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [24, 34, 35], manifest = Config.NONE,
    shadows = [StartupTaskDescriptionTest.RecordingActivityShadow::class])
@LooperMode(LooperMode.Mode.PAUSED)
@Suppress("DEPRECATION")
class StartupTaskDescriptionTest {
    @Implements(Activity::class)
    class RecordingActivityShadow : ShadowActivity() {
        var taskDescriptionUpdates = 0
        // Count entry into the framework method that performs the Binder RPC.
        @Implementation
        fun setTaskDescription(taskDescription: ActivityManager.TaskDescription?) {
            taskDescriptionUpdates++
        }
    }

    private fun taskDescriptionUpdates(activity: Activity): Int =
        Shadow.extract<RecordingActivityShadow>(activity).taskDescriptionUpdates

    @Test
    @Config(sdk = [34, 35])
    fun frameworkStatusBarUpdateNormallyPublishesTaskDescription() {
        // Control: exercise the real PhoneWindow -> Activity callback, rather
        // than invoking only the app's override. This is the Play ANR path.
        val activity = Robolectric.buildActivity(Activity::class.java).get()
        activity.window.statusBarColor = 0x40000000
        assertEquals(1, taskDescriptionUpdates(activity))
    }

    @Test fun flutterStartupStatusBarUpdateKeepsColorWithoutTaskDescriptionRpc() {
        val activity = Robolectric.buildActivity(MainActivity::class.java).get()
        activity.window.statusBarColor = 0x40000000
        assertEquals(0x40000000, activity.window.statusBarColor)
        assertEquals(0, taskDescriptionUpdates(activity))
    }

    @Test fun repeatedSystemChromeChangesDoNotReintroduceTaskDescriptionRpc() {
        val activity = Robolectric.buildActivity(MainActivity::class.java).get()
        repeat(5) {
            activity.window.statusBarColor = Color.TRANSPARENT
            activity.window.navigationBarColor = Color.BLACK
        }
        assertEquals(Color.TRANSPARENT, activity.window.statusBarColor)
        assertEquals(Color.BLACK, activity.window.navigationBarColor)
        assertEquals(0, taskDescriptionUpdates(activity))
    }

    @Test fun flutterApplicationSwitcherDescriptionUsesManifestDefaults() {
        val activity = Robolectric.buildActivity(MainActivity::class.java).get()
        activity.setTaskDescription(ActivityManager.TaskDescription("SurveyCam"))
        assertEquals(0, taskDescriptionUpdates(activity))
    }
}
