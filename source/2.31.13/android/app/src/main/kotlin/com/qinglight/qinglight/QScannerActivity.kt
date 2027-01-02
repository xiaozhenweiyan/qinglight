package com.qinglight.qinglight

import android.content.pm.ActivityInfo
import android.os.Bundle
import android.view.View
import com.journeyapps.barcodescanner.CaptureActivity
import com.journeyapps.barcodescanner.DecoratedBarcodeView

/// 轻light 专属扫码界面：固定竖屏、深色纸感顶栏与橙色取景框，
/// 沿用 ZXing 的解码与权限流程，只替换界面与朝向。
class QScannerActivity : CaptureActivity() {
    private var torchOn = false

    override fun onCreate(savedInstanceState: Bundle?) {
        setTheme(R.style.QLightScannerTheme)
        super.onCreate(savedInstanceState)
        // 无论系统旋转设置或方向传感器如何，扫码界面始终竖屏
        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
    }

    override fun initializeContent(): DecoratedBarcodeView {
        setContentView(R.layout.q_scanner_view)
        val view = findViewById<DecoratedBarcodeView>(R.id.zxing_barcode_scanner)
        // 库自带的英文状态栏提示与底部中文说明重叠，隐藏后统一用自定义提示
        view.statusView?.visibility = View.GONE
        findViewById<View>(R.id.q_scanner_back)?.setOnClickListener { finish() }
        val torch = findViewById<View>(R.id.q_scanner_torch)
        torch?.setOnClickListener {
            try {
                torchOn = !torchOn
                if (torchOn) view.setTorchOn() else view.setTorchOff()
                torch.alpha = if (torchOn) 1f else 0.72f
            } catch (_: Exception) {
                torchOn = false
            }
        }
        return view
    }
}
