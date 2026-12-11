package com.zaidroy.sakha

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val COMMUNICATION_CHANNEL = "com.zaidroy.sakha/communication"
        private const val COMMUNICATION_PERMISSION_REQUEST = 7218
    }

    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, COMMUNICATION_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestCommunicationPermissions" -> requestCommunicationPermissions(call, result)
                    "sendSms" -> sendSms(call, result)
                    "placeCall" -> placeCall(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasPermission(permission: String): Boolean {
        return Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
    }

    private fun permissionState(): Map<String, Boolean> = mapOf(
        "sms" to hasPermission(Manifest.permission.SEND_SMS),
        "call" to hasPermission(Manifest.permission.CALL_PHONE)
    )

    private fun requestCommunicationPermissions(call: MethodCall, result: MethodChannel.Result) {
        val wantsSms = call.argument<Boolean>("sms") == true
        val wantsCall = call.argument<Boolean>("call") == true
        val requested = mutableListOf<String>()
        if (wantsSms && !hasPermission(Manifest.permission.SEND_SMS)) {
            requested.add(Manifest.permission.SEND_SMS)
        }
        if (wantsCall && !hasPermission(Manifest.permission.CALL_PHONE)) {
            requested.add(Manifest.permission.CALL_PHONE)
        }
        if (requested.isEmpty()) {
            result.success(permissionState())
            return
        }
        if (pendingPermissionResult != null) {
            result.error("permission_request_in_progress", "Another communication permission request is in progress.", null)
            return
        }
        pendingPermissionResult = result
        requestPermissions(requested.toTypedArray(), COMMUNICATION_PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == COMMUNICATION_PERMISSION_REQUEST) {
            val result = pendingPermissionResult
            pendingPermissionResult = null
            result?.success(permissionState())
        }
    }

    private fun sendSms(call: MethodCall, result: MethodChannel.Result) {
        if (!hasPermission(Manifest.permission.SEND_SMS)) {
            result.error("permission_denied", "SMS permission was not granted.", null)
            return
        }
        if (!packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY_MESSAGING)) {
            result.error("no_sms_hardware", "This device does not support sending SMS messages.", null)
            return
        }
        val phone = (call.argument<String>("phone") ?: "").trim()
        val message = (call.argument<String>("message") ?: "").trim()
        if (!phone.matches(Regex("^[+0-9*#]{3,24}$")) || message.isBlank()) {
            result.error("invalid_sms", "A valid phone number and non-empty message are required.", null)
            return
        }
        try {
            @Suppress("DEPRECATION")
            val manager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                getSystemService(SmsManager::class.java)
                    ?: throw IllegalStateException("Android SMS service is unavailable.")
            } else {
                SmsManager.getDefault()
            }
            val parts = manager.divideMessage(message)
            if (parts.size > 1) {
                manager.sendMultipartTextMessage(phone, null, parts, null, null)
            } else {
                manager.sendTextMessage(phone, null, message, null, null)
            }
            // This reports that Android accepted the send request, not that the
            // carrier delivered it or that the recipient read it.
            result.success(true)
        } catch (error: Exception) {
            result.error("sms_send_failed", error.message ?: "Android could not submit the SMS.", null)
        }
    }

    private fun placeCall(call: MethodCall, result: MethodChannel.Result) {
        if (!hasPermission(Manifest.permission.CALL_PHONE)) {
            result.error("permission_denied", "Phone-call permission was not granted.", null)
            return
        }
        val phone = (call.argument<String>("phone") ?: "").trim()
        if (!phone.matches(Regex("^[+0-9*#]{3,24}$"))) {
            result.error("invalid_number", "A valid phone number is required.", null)
            return
        }
        try {
            val intent = Intent(Intent.ACTION_CALL, Uri.parse("tel:$phone"))
            startActivity(intent)
            // This reports that Android accepted the call intent, not that the
            // call connected, rang, or was answered.
            result.success(true)
        } catch (error: Exception) {
            result.error("call_start_failed", error.message ?: "Android could not start the call.", null)
        }
    }
}
