package com.gprosys.equb

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.ContactsContract
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Small native surface for the things Flutter cannot do offline:
 * - send / compose SMS through the device SIMs
 * - list SIM cards
 * - import phonebook contacts
 * - save / open JSON and CSV backups through the system document picker
 */
class MainActivity : FlutterActivity() {
    private val channelName = "equb/native"
    private var pendingSmsResult: MethodChannel.Result? = null
    private var pendingContactsResult: MethodChannel.Result? = null
    private var pendingInitialResult: MethodChannel.Result? = null
    private var pendingCreateResult: MethodChannel.Result? = null
    private var pendingCreateContent: String? = null
    private var pendingOpenResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call: MethodCall, result: MethodChannel.Result ->
                when (call.method) {
                    "hasSmsPermission" -> result.success(hasPermission(Manifest.permission.SEND_SMS))
                    "requestSmsPermission" -> requestSmsPermission(result)
                    "listSims" -> result.success(listSims())
                    "sendSms" -> sendSms(call, result)
                    "composeSms" -> composeSms(call, result)

                    "hasContactsPermission" ->
                        result.success(hasPermission(Manifest.permission.READ_CONTACTS))
                    "requestContactsPermission" -> requestContactsPermission(result)
                    "requestInitialPermissions" -> requestInitialPermissions(result)
                    "listContacts" -> listContacts(result)

                    "exportTextFile" -> exportTextFile(call, result)
                    "importTextFile" -> importTextFile(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    // ------------------------------- Permissions ---------------------------

    private fun hasPermission(permission: String): Boolean =
        ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED

    private fun requestSmsPermission(result: MethodChannel.Result) {
        if (hasPermission(Manifest.permission.SEND_SMS)) {
            result.success(true)
            return
        }
        if (pendingSmsResult != null) {
            result.error("busy", "Another permission request is open.", null)
            return
        }
        pendingSmsResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.SEND_SMS, Manifest.permission.READ_PHONE_STATE),
            REQ_SMS,
        )
    }

    private fun requestContactsPermission(result: MethodChannel.Result) {
        if (hasPermission(Manifest.permission.READ_CONTACTS)) {
            result.success(true)
            return
        }
        if (pendingContactsResult != null) {
            result.error("busy", "Another permission request is open.", null)
            return
        }
        pendingContactsResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.READ_CONTACTS),
            REQ_CONTACTS,
        )
    }

    private fun requestInitialPermissions(result: MethodChannel.Result) {
        val wanted = mutableListOf(
            Manifest.permission.SEND_SMS,
            Manifest.permission.READ_PHONE_STATE,
            Manifest.permission.READ_CONTACTS,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            wanted.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        val missing = wanted.filter { !hasPermission(it) }
        if (missing.isEmpty()) {
            result.success(true)
            return
        }
        if (pendingInitialResult != null) {
            result.error("busy", "Another permission request is open.", null)
            return
        }
        pendingInitialResult = result
        ActivityCompat.requestPermissions(this, missing.toTypedArray(), REQ_INITIAL)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        when (requestCode) {
            REQ_SMS -> {
                pendingSmsResult?.success(granted)
                pendingSmsResult = null
            }
            REQ_CONTACTS -> {
                pendingContactsResult?.success(granted)
                pendingContactsResult = null
            }
            REQ_INITIAL -> {
                pendingInitialResult?.success(
                    hasPermission(Manifest.permission.SEND_SMS) &&
                        hasPermission(Manifest.permission.READ_PHONE_STATE),
                )
                pendingInitialResult = null
            }
        }
    }

    // ---------------------------------- SMS --------------------------------

    private fun listSims(): List<Map<String, Any?>> {
        if (!hasPermission(Manifest.permission.READ_PHONE_STATE)) {
            return emptyList()
        }
        return try {
            val manager = getSystemService(SubscriptionManager::class.java)
            manager.activeSubscriptionInfoList?.map { info ->
                mapOf(
                    "subscriptionId" to info.subscriptionId,
                    "slotIndex" to info.simSlotIndex,
                    "label" to (info.displayName?.toString() ?: "SIM ${info.simSlotIndex + 1}"),
                    "number" to (info.number ?: ""),
                )
            } ?: emptyList()
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun sendSms(call: MethodCall, result: MethodChannel.Result) {
        val address = call.argument<String>("address")
        val body = call.argument<String>("body")
        val subscriptionId = call.argument<Int>("subscriptionId") ?: -1
        if (address.isNullOrBlank() || body.isNullOrBlank()) {
            result.error("bad_args", "Address and body are required.", null)
            return
        }
        if (!hasPermission(Manifest.permission.SEND_SMS)) {
            result.error("no_permission", "SMS permission was not granted.", null)
            return
        }
        try {
            val sms = if (subscriptionId >= 0) {
                SmsManager.getSmsManagerForSubscriptionId(subscriptionId)
            } else {
                SmsManager.getDefault()
            }
            val parts = sms.divideMessage(body)
            if (parts.size > 1) {
                sms.sendMultipartTextMessage(address, null, parts, null, null)
            } else {
                sms.sendTextMessage(address, null, body, null, null)
            }
            result.success(true)
        } catch (error: Exception) {
            result.error("send_failed", error.message ?: "SMS could not be queued.", null)
        }
    }

    private fun composeSms(call: MethodCall, result: MethodChannel.Result) {
        val address = call.argument<String>("address") ?: ""
        val body = call.argument<String>("body") ?: ""
        try {
            val intent = Intent(
                Intent.ACTION_SENDTO,
                Uri.parse("smsto:${Uri.encode(address)}"),
            )
            intent.putExtra("sms_body", body)
            startActivity(intent)
            result.success(true)
        } catch (error: Exception) {
            result.error("compose_failed", error.message ?: "No SMS app found.", null)
        }
    }

    // ------------------------------- Contacts ------------------------------

    private fun listContacts(result: MethodChannel.Result) {
        if (!hasPermission(Manifest.permission.READ_CONTACTS)) {
            result.error("no_permission", "Contacts permission was not granted.", null)
            return
        }
        Thread {
            try {
                val projection = arrayOf(
                    ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
                    ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    ContactsContract.CommonDataKinds.Phone.NUMBER,
                )
                val byContact = LinkedHashMap<String, MutableMap<String, Any?>>()
                contentResolver.query(
                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                    projection,
                    null,
                    null,
                    "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} ASC",
                )?.use { cursor ->
                    val idIndex = cursor.getColumnIndexOrThrow(
                        ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
                    )
                    val nameIndex = cursor.getColumnIndexOrThrow(
                        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                    )
                    val numberIndex = cursor.getColumnIndexOrThrow(
                        ContactsContract.CommonDataKinds.Phone.NUMBER,
                    )
                    while (cursor.moveToNext()) {
                        val id = cursor.getString(idIndex) ?: continue
                        val name = cursor.getString(nameIndex) ?: ""
                        val number = cursor.getString(numberIndex) ?: ""
                        if (number.isBlank()) continue
                        val entry = byContact.getOrPut(id) {
                            mutableMapOf(
                                "id" to id,
                                "name" to name,
                                "phones" to mutableListOf<String>(),
                            )
                        }
                        @Suppress("UNCHECKED_CAST")
                        val phones = entry["phones"] as MutableList<String>
                        if (!phones.contains(number)) phones.add(number)
                    }
                }
                val contacts = byContact.values.toList()
                runOnUiThread { result.success(contacts) }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error("contacts_failed", error.message ?: "Could not read contacts.", null)
                }
            }
        }.start()
    }

    // ------------------------------ Files (SAF) ----------------------------

    private fun exportTextFile(call: MethodCall, result: MethodChannel.Result) {
        val fileName = call.argument<String>("fileName") ?: "equb-backup.json"
        val mimeType = call.argument<String>("mimeType") ?: "application/json"
        val content = call.argument<String>("content")
        if (content == null) {
            result.error("bad_args", "Content is required.", null)
            return
        }
        if (pendingCreateResult != null) {
            result.error("busy", "A file picker is already open.", null)
            return
        }
        pendingCreateResult = result
        pendingCreateContent = content
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        startActivityForResult(intent, REQ_CREATE_FILE)
    }

    private fun importTextFile(call: MethodCall, result: MethodChannel.Result) {
        if (pendingOpenResult != null) {
            result.error("busy", "A file picker is already open.", null)
            return
        }
        pendingOpenResult = result
        val mimeType = call.argument<String>("mimeType") ?: "*/*"
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
        }
        startActivityForResult(intent, REQ_OPEN_FILE)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_CREATE_FILE -> {
                val pending = pendingCreateResult
                val content = pendingCreateContent
                pendingCreateResult = null
                pendingCreateContent = null
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    pending?.success(null)
                    return
                }
                try {
                    contentResolver.openOutputStream(data.data!!)?.use { stream ->
                        stream.write((content ?: "").toByteArray(Charsets.UTF_8))
                    }
                    pending?.success(data.data.toString())
                } catch (error: Exception) {
                    pending?.error("write_failed", error.message ?: "Could not write file.", null)
                }
            }
            REQ_OPEN_FILE -> {
                val pending = pendingOpenResult
                pendingOpenResult = null
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    pending?.success(null)
                    return
                }
                try {
                    val text = contentResolver.openInputStream(data.data!!)
                        ?.bufferedReader(Charsets.UTF_8)
                        ?.use { it.readText() }
                    pending?.success(text)
                } catch (error: Exception) {
                    pending?.error("read_failed", error.message ?: "Could not read file.", null)
                }
            }
        }
    }

    companion object {
        private const val REQ_SMS = 4101
        private const val REQ_CONTACTS = 4102
        private const val REQ_CREATE_FILE = 4103
        private const val REQ_OPEN_FILE = 4104
        private const val REQ_INITIAL = 4105
    }
}
