package com.example.sms_proxy_app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.sms_proxy/sms"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sendSms" -> {
                        val to = call.argument<String>("to")?.trim()
                        val body = call.argument<String>("body")

                        if (to.isNullOrEmpty() || body.isNullOrEmpty()) {
                            result.error("INVALID_ARGS", "رقم الهاتف ونص الرسالة مطلوبان", null)
                            return@setMethodCallHandler
                        }

                        try {
                            val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                applicationContext.getSystemService(SmsManager::class.java)
                            } else {
                                @Suppress("DEPRECATION")
                                SmsManager.getDefault()
                            }

                            val parts = smsManager.divideMessage(body)
                            if (parts.size > 1) {
                                smsManager.sendMultipartTextMessage(to, null, parts, null, null)
                            } else {
                                smsManager.sendTextMessage(to, null, body, null, null)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SMS_FAILED", e.localizedMessage ?: "تعذر إرسال الرسالة", null)
                        }
                    }

                    "openWhatsApp" -> {
                        val phone = call.argument<String>("phone")?.replace(Regex("[^0-9]"), "") ?: ""
                        val message = call.argument<String>("message") ?: ""
                        try {
                            val encoded = Uri.encode(message)
                            val url = "https://wa.me/$phone?text=$encoded"
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("WHATSAPP_FAILED", e.localizedMessage ?: "تعذر فتح واتساب", null)
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }
}
