package xyz.blackoutroyale.wallet

import android.app.Activity
import android.net.Uri
import android.util.Base64
import android.view.View
import androidx.activity.ComponentActivity
import com.solana.mobilewalletadapter.clientlib.ActivityResultSender
import com.solana.mobilewalletadapter.clientlib.ConnectionIdentity
import com.solana.mobilewalletadapter.clientlib.MobileWalletAdapter
import com.solana.mobilewalletadapter.clientlib.Solana
import com.solana.mobilewalletadapter.clientlib.TransactionResult
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * The phone wallet for BLACKOUT (Godot): Solana Mobile's Mobile Wallet Adapter opens Phantom,
 * Solflare or Seed Vault, the player approves, and the result comes back to the game as a signal.
 * Devnet in this build.
 */
class BlackoutWallet(godot: Godot) : GodotPlugin(godot) {
    private var sender: ActivityResultSender? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val adapter = MobileWalletAdapter(
        connectionIdentity = ConnectionIdentity(
            identityUri = Uri.parse("https://github.com/Anshv784/blackout-royale"),
            iconUri = Uri.parse("favicon.svg"),
            identityName = "BLACKOUT",
        ),
    )
    private var address = ""

    override fun getPluginName() = "BlackoutWallet"

    override fun getPluginSignals() = setOf(
        SignalInfo("connected", String::class.java),
        SignalInfo("signed_message", String::class.java),
        SignalInfo("signed_transaction", String::class.java),
        SignalInfo("failed", String::class.java),
    )

    // the result launcher has to be registered while the activity is being created, which is
    // when Godot builds its plugins
    init {
        (activity as? ComponentActivity)?.let { sender = ActivityResultSender(it) }
    }

    private fun base58(bytes: ByteArray): String {
        val alpha = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
        var n = java.math.BigInteger(1, bytes)
        val sb = StringBuilder()
        val b58 = java.math.BigInteger.valueOf(58)
        while (n > java.math.BigInteger.ZERO) {
            val qr = n.divideAndRemainder(b58)
            sb.append(alpha[qr[1].toInt()])
            n = qr[0]
        }
        for (b in bytes) { if (b.toInt() == 0) sb.append('1') else break }
        return sb.reverse().toString()
    }

    private fun fail(msg: String?) = emitSignal("failed", msg ?: "Wallet error")

    @UsedByGodot
    fun connect_wallet(cluster: String) {
        val s = sender ?: return fail("Wallet isn't ready yet")
        adapter.blockchain = if (cluster == "mainnet") Solana.Mainnet else Solana.Devnet
        scope.launch {
            when (val r = adapter.connect(s)) {
                is TransactionResult.Success -> {
                    address = base58(r.authResult.accounts.first().publicKey)
                    emitSignal("connected", address)
                }
                is TransactionResult.NoWalletFound -> fail("No Solana wallet on this phone. Install Phantom or Solflare.")
                is TransactionResult.Failure -> fail(r.e.message)
            }
        }
    }

    /** sign a plain message (proves the wallet is yours; no fee); emits signed_message(base58 sig) */
    @UsedByGodot
    fun sign_message(text: String) {
        val s = sender ?: return fail("Wallet isn't ready yet")
        scope.launch {
            val r = adapter.transact(s) { auth ->
                signMessagesDetached(arrayOf(text.toByteArray()), arrayOf(auth.accounts.first().publicKey))
            }
            when (r) {
                is TransactionResult.Success -> {
                    val sig = r.payload.messages.firstOrNull()?.signatures?.firstOrNull()
                    if (sig != null) emitSignal("signed_message", base58(sig)) else fail("No signature")
                }
                is TransactionResult.NoWalletFound -> fail("No Solana wallet on this phone")
                is TransactionResult.Failure -> fail(r.e.message)
            }
        }
    }

    /** sign a transaction the game built (base64); emits signed_transaction(base64). The game sends it. */
    @UsedByGodot
    fun sign_transaction(b64: String) {
        val s = sender ?: return fail("Wallet isn't ready yet")
        val bytes = Base64.decode(b64, Base64.NO_WRAP)
        scope.launch {
            val r = adapter.transact(s) { signTransactions(arrayOf(bytes)) }
            when (r) {
                is TransactionResult.Success -> {
                    val signed = r.payload.signedPayloads.firstOrNull()
                    if (signed != null) emitSignal("signed_transaction", Base64.encodeToString(signed, Base64.NO_WRAP)) else fail("Not signed")
                }
                is TransactionResult.NoWalletFound -> fail("No Solana wallet on this phone")
                is TransactionResult.Failure -> fail(r.e.message)
            }
        }
    }

    @UsedByGodot
    fun disconnect_wallet() {
        val s = sender ?: return
        scope.launch { adapter.disconnect(s); address = "" }
    }
}
