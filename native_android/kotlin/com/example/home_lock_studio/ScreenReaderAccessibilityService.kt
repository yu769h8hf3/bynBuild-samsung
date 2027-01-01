package com.example.home_lock_studio

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import android.graphics.Rect
import android.graphics.RectF
import android.os.Build
import android.view.Display
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import java.util.concurrent.Executors

/**
 * On-device AccessibilityService enabling real screen reading,
 * text extraction within drawn Circle-to-Select bounds, and
 * full visible page reading without relying on the clipboard.
 */
class ScreenReaderAccessibilityService : AccessibilityService() {

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Track active screen text passively if needed; extraction runs on demand.
    }

    override fun onInterrupt() {
        // No-op
    }

    override fun onDestroy() {
        if (instance === this) {
            instance = null
        }
        super.onDestroy()
    }

    companion object {
        @Volatile
        var instance: ScreenReaderAccessibilityService? = null
            private set

        private val bgExecutor = Executors.newSingleThreadExecutor()

        fun isEnabled(): Boolean = instance != null

        /**
         * Extracts all visible text from the current foreground screen/page.
         */
        fun extractVisibleScreenText(excludePackage: String? = null): String {
            val svc = instance ?: return ""
            val root = try {
                svc.rootInActiveWindow
            } catch (_: Exception) {
                null
            } ?: return ""

            if (excludePackage != null && root.packageName?.toString() == excludePackage) {
                // Still attempt to read if another window is active via svc.windows
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                    val otherText = extractFromOtherWindows(svc, excludePackage)
                    if (otherText.isNotBlank()) return otherText
                }
            }

            val collected = LinkedHashSet<String>()
            collectNodes(root, null, collected)
            return collected.joinToString("\n").trim()
        }

        /**
         * Extracts text from UI nodes whose visible bounds intersect the given rectangle.
         */
        fun extractTextInBounds(bounds: RectF, excludePackage: String? = null): String {
            val svc = instance ?: return ""
            val target = Rect(
                bounds.left.toInt(),
                bounds.top.toInt(),
                bounds.right.toInt(),
                bounds.bottom.toInt()
            )
            // Expand slightly so edge characters inside a drawn circle are captured cleanly
            target.inset(-12, -12)

            val collected = LinkedHashSet<String>()

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                val windows = try {
                    svc.windows
                } catch (_: Exception) {
                    emptyList()
                }
                for (win in windows) {
                    val r = win.root ?: continue
                    if (excludePackage != null && r.packageName?.toString() == excludePackage) continue
                    collectNodes(r, target, collected)
                }
            }

            if (collected.isEmpty()) {
                val root = try {
                    svc.rootInActiveWindow
                } catch (_: Exception) {
                    null
                }
                if (root != null) {
                    collectNodes(root, target, collected)
                }
            }

            return collected.joinToString(" ").trim()
        }

        /**
         * Captures the current screen as a Bitmap (Android 11 / API 30+) for offline ML Kit OCR.
         */
        fun captureScreenBitmap(
            onSuccess: (Bitmap) -> Unit,
            onError: (String) -> Unit
        ) {
            val svc = instance
            if (svc == null) {
                onError("خدمة قراءة الشاشة غير مفعلة")
                return
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                onError("التقاط الشاشة المباشر يتطلب أندرويد 11 أو أحدث")
                return
            }
            try {
                svc.takeScreenshot(
                    Display.DEFAULT_DISPLAY,
                    bgExecutor,
                    object : TakeScreenshotCallback {
                        override fun onSuccess(screenshot: ScreenshotResult) {
                            try {
                                val hwBuffer = screenshot.hardwareBuffer
                                val colorSpace = screenshot.colorSpace
                                val hwBitmap = Bitmap.wrapHardwareBuffer(hwBuffer, colorSpace)
                                val softBitmap = hwBitmap?.copy(Bitmap.Config.ARGB_8888, false)
                                hwBuffer.close()
                                if (softBitmap != null) {
                                    onSuccess(softBitmap)
                                } else {
                                    onError("تعذّر تحويل صورة الشاشة")
                                }
                            } catch (e: Exception) {
                                onError(e.localizedMessage ?: "خطأ في قراءة الشاشة")
                            }
                        }

                        override fun onFailure(errorCode: Int) {
                            onError("تعذّر التقاط الشاشة ($errorCode)")
                        }
                    }
                )
            } catch (e: Exception) {
                onError(e.localizedMessage ?: "تعذّر بدء التقاط الشاشة")
            }
        }

        private fun extractFromOtherWindows(
            svc: ScreenReaderAccessibilityService,
            excludePackage: String
        ): String {
            val collected = LinkedHashSet<String>()
            val windows = try {
                svc.windows
            } catch (_: Exception) {
                emptyList()
            }
            for (win in windows) {
                val r = win.root ?: continue
                if (r.packageName?.toString() == excludePackage) continue
                collectNodes(r, null, collected)
            }
            return collected.joinToString("\n").trim()
        }

        private fun collectNodes(
            node: AccessibilityNodeInfo?,
            filterBounds: Rect?,
            out: LinkedHashSet<String>
        ) {
            if (node == null) return
            if (!node.isVisibleToUser) return

            val nodeRect = Rect()
            node.getBoundsInScreen(nodeRect)

            val matchesBounds = filterBounds == null || Rect.intersects(nodeRect, filterBounds)
            if (matchesBounds) {
                val rawText = node.text?.toString()?.trim().orEmpty()
                if (rawText.isNotEmpty()) {
                    out.add(rawText)
                } else {
                    val desc = node.contentDescription?.toString()?.trim().orEmpty()
                    if (desc.isNotEmpty() && desc.length <= 300) {
                        out.add(desc)
                    }
                }
            }

            for (i in 0 until node.childCount) {
                val child = try {
                    node.getChild(i)
                } catch (_: Exception) {
                    null
                }
                if (child != null) {
                    collectNodes(child, filterBounds, out)
                }
            }
        }
    }
}
