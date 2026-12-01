package su.android.arch

import android.content.ContentResolver
import android.os.Bundle
import android.view.KeyEvent
import androidx.activity.BackEventCompat
import androidx.activity.OnBackPressedCallback
import androidx.databinding.ViewDataBinding
import androidx.navigation.NavController
import androidx.navigation.NavDirections
import androidx.navigation.fragment.NavHostFragment
import androidx.navigation.navOptions
import su.android.utils.AccessibilityUtils

abstract class NavigationActivity<Binding : ViewDataBinding> : UIActivity<Binding>() {

    abstract val navHostId: Int

    private val navHostFragment by lazy {
        supportFragmentManager.findFragmentById(navHostId) as NavHostFragment
    }

    protected val currentFragment get() =
        navHostFragment.childFragmentManager.fragments.getOrNull(0) as? BaseFragment<*>

    val navigation: NavController get() = navHostFragment.navController

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // OnBackPressedDispatcher keeps the system predictive-back animations working
        // (Android 13+) while preserving the per-fragment back handling below.
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                val consumed = binded && currentFragment?.onBackPressed() == true
                resetBackAnimation()
                if (consumed) return

                // Delegate to Navigation component's own callback, then re-enable ours.
                isEnabled = false
                onBackPressedDispatcher.onBackPressed()
                isEnabled = true
            }

            override fun handleOnBackStarted(backEvent: BackEventCompat) =
                updateBackAnimation(backEvent.progress)

            override fun handleOnBackProgressed(backEvent: BackEventCompat) =
                updateBackAnimation(backEvent.progress)

            override fun handleOnBackCancelled() = resetBackAnimation()
        })
    }

    private fun updateBackAnimation(progress: Float) {
        val view = currentFragment?.view ?: return
        val p = progress.coerceIn(0f, 1f)
        view.translationX = view.width * 0.12f * p
        view.scaleX = 1f - 0.04f * p
        view.scaleY = 1f - 0.04f * p
        view.alpha = 1f - 0.08f * p
    }

    private fun resetBackAnimation() {
        val view = currentFragment?.view ?: return
        view.translationX = 0f
        view.scaleX = 1f
        view.scaleY = 1f
        view.alpha = 1f
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        return if (binded && currentFragment?.onKeyEvent(event) == true) true else super.dispatchKeyEvent(event)
    }

    companion object {
        fun navigate(directions: NavDirections, navigation: NavController, cr: ContentResolver) {
            if (AccessibilityUtils.isAnimationEnabled(cr)) {
                navigation.navigate(directions)
            } else {
                navigation.navigate(directions, navOptions {})
            }
        }
    }

    fun NavDirections.navigate() {
        navigate(this, navigation, contentResolver)
    }
}
