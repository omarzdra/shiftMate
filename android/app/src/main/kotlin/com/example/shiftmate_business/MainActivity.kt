package com.example.shiftmate_business

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.print.PrintManager
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var csv: String? = null
    private var pending: MethodChannel.Result? = null
    private var printView: WebView? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "shiftmate/report").setMethodCallHandler { call, result ->
            val content = call.arguments as? String
            if (content == null) {
                result.error("invalid", "Manjka vsebina poročila.", null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "csv" -> {
                    if (pending != null) {
                        result.error("busy", "Izvoz že poteka.", null)
                    } else {
                        csv = content
                        pending = result
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "text/csv"
                            putExtra(Intent.EXTRA_TITLE, "ShiftMate-ure.csv")
                        }
                        try { startActivityForResult(intent, 7412) } catch (e: Exception) {
                            csv = null
                            pending = null
                            result.error("save", e.localizedMessage, null)
                        }
                    }
                }
                "print" -> {
                    val view = WebView(this)
                    printView = view
                    view.webViewClient = object : WebViewClient() {
                        override fun onPageFinished(browser: WebView, url: String) {
                            browser.webViewClient = WebViewClient()
                            val printer = getSystemService(Context.PRINT_SERVICE) as PrintManager
                            try {
                                printer.print("ShiftMate-ure", browser.createPrintDocumentAdapter("ShiftMate-ure"), null)
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("print", e.localizedMessage, null)
                            }
                        }
                    }
                    view.loadDataWithBaseURL(null, content, "text/html", "UTF-8", null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 7412) return
        val reply = pending ?: return
        val text = csv
        csv = null
        pending = null
        try {
            if (resultCode == Activity.RESULT_OK) {
                val uri = requireNotNull(data?.data)
                requireNotNull(contentResolver.openOutputStream(uri)).bufferedWriter(Charsets.UTF_8).use {
                    it.write(requireNotNull(text))
                }
            }
            reply.success(null)
        } catch (e: Exception) {
            reply.error("write", e.localizedMessage, null)
        }
    }
}
