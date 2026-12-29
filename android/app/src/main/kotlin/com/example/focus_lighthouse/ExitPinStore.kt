package com.example.focus_lighthouse

import android.content.Context
import android.content.SharedPreferences
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import java.security.MessageDigest
import java.util.concurrent.Executors
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey

/** One device-wide PIN for the settings screen and the native foreground service.
 * The verifier in preferences is useless without the device's Keystore key.
 */
internal object ExitPinStore {
    private const val LEGACY = "exitPassword"
    private const val TAG = "exitPinHmacV1"
    private const val ALIAS = "focus_lighthouse.exit_pin.v1"
    private const val STORE = "AndroidKeyStore"
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    private fun tag(key: SecretKey, pin: String): ByteArray =
        Mac.getInstance("HmacSHA256").run {
            init(key)
            doFinal(pin.toByteArray(Charsets.UTF_8))
        }

    private fun createKey(): SecretKey =
        KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_HMAC_SHA256, STORE).run {
            init(KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN)
                .setKeySize(256)
                .setDigests(KeyProperties.DIGEST_SHA256)
                .build())
            generateKey()
        }

    private fun save(prefs: SharedPreferences, verifier: ByteArray) {
        // Replace the old plaintext and write the tag in the same disk commit.
        check(prefs.edit().putString(TAG, Base64.encodeToString(verifier, Base64.NO_WRAP))
            .remove(LEGACY).commit())
    }

    fun migrate(context: Context) {
        val app = context.applicationContext
        worker.execute {
            try {
                val prefs = app.getSharedPreferences("fortress_exit", Context.MODE_PRIVATE)
                if (prefs.contains(LEGACY)) checkPin(prefs, null, null)
            } catch (_: Exception) {
                // Retried by the next verification. Never log the credential.
                android.util.Log.w("Fortress", "Exit PIN migration deferred")
            }
        }
    }

    // Null means storage is unavailable. Never treat that as a first install.
    fun verify(context: Context, input: String, replacement: String? = null,
               callback: (Boolean?) -> Unit) {
        val app = context.applicationContext
        worker.execute {
            val result = try {
                checkPin(app.getSharedPreferences("fortress_exit", Context.MODE_PRIVATE),
                    input, replacement)
            } catch (_: Exception) {
                null
            }
            main.post { callback(result) }
        }
    }

    private fun checkPin(prefs: SharedPreferences, input: String?, replacement: String?): Boolean {
        require(replacement == null || replacement.matches(Regex("[0-9]{4}")))
        val store = KeyStore.getInstance(STORE).apply { load(null) }
        var key = store.getKey(ALIAS, null) as SecretKey?
        val saved = prefs.getString(TAG, null)
        val legacy = prefs.getString(LEGACY, null)
        val expected = when {
            saved != null -> {
                check(key != null)
                val bytes = Base64.decode(saved, Base64.NO_WRAP)
                check(bytes.size == 32)
                if (legacy != null) save(prefs, bytes)
                bytes
            }
            legacy != null -> {
                check(legacy.length == 4)
                if (key == null) key = createKey()
                tag(key, legacy).also { save(prefs, it) }
            }
            else -> {
                check(key == null && !store.containsAlias(ALIAS))
                null
            }
        }
        if (input == null || input.length != 4) return false
        val matches = if (expected == null) input == "0000"
            else MessageDigest.isEqual(expected, tag(checkNotNull(key), input))
        if (matches && replacement != null) {
            save(prefs, tag(key ?: createKey(), replacement))
        }
        return matches
    }
}
