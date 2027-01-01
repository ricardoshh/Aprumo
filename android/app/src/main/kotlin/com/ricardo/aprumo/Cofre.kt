package com.ricardo.aprumo

import android.content.Context
import android.util.Base64
import org.json.JSONObject
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * Cifra o arquivo de backup com AES-256-GCM. A chave sai da senha por
 * PBKDF2-HMAC-SHA256. A senha não fica guardada, só a chave derivada, dentro
 * da área privada do app.
 */
object Cofre {
    private const val VOLTAS = 210_000

    fun ativo(c: Context) = Agenda.prefs(c).contains("cofreChave")

    fun definir(c: Context, senha: String?) {
        val e = Agenda.prefs(c).edit()
        if (senha == null) {
            e.remove("cofreChave").remove("cofreSal").commit()
            return
        }
        val sal = ByteArray(16).also { SecureRandom().nextBytes(it) }
        e.putString("cofreChave", b64(derivar(senha, sal, VOLTAS)))
            .putString("cofreSal", b64(sal)).commit()
    }

    fun cifrar(c: Context, texto: String): String {
        val p = Agenda.prefs(c)
        val chave = p.getString("cofreChave", null) ?: return texto
        val x = Cipher.getInstance("AES/GCM/NoPadding")
        x.init(Cipher.ENCRYPT_MODE, SecretKeySpec(de64(chave), "AES"))
        return JSONObject()
            .put("aprumo", "cifrado").put("v", 1).put("voltas", VOLTAS)
            .put("sal", p.getString("cofreSal", ""))
            .put("iv", b64(x.iv))
            .put("dados", b64(x.doFinal(texto.toByteArray(Charsets.UTF_8))))
            .toString()
    }

    fun decifrar(texto: String, senha: String): String {
        val j = JSONObject(texto)
        val voltas = j.getInt("voltas")
        require(voltas in 1..2_000_000)
        val chave = derivar(senha, de64(j.getString("sal")), voltas)
        val x = Cipher.getInstance("AES/GCM/NoPadding")
        x.init(
            Cipher.DECRYPT_MODE, SecretKeySpec(chave, "AES"),
            GCMParameterSpec(128, de64(j.getString("iv")))
        )
        return String(x.doFinal(de64(j.getString("dados"))), Charsets.UTF_8)
    }

    /** PBKDF2 com um bloco de 32 bytes. Feito à mão por causa do Android 7. */
    private fun derivar(senha: String, sal: ByteArray, voltas: Int): ByteArray {
        val m = Mac.getInstance("HmacSHA256")
        m.init(SecretKeySpec(senha.toByteArray(Charsets.UTF_8), "HmacSHA256"))
        m.update(sal)
        var u = m.doFinal(byteArrayOf(0, 0, 0, 1))
        val t = u.copyOf()
        for (i in 1 until voltas) {
            u = m.doFinal(u)
            for (k in t.indices) t[k] = (t[k].toInt() xor u[k].toInt()).toByte()
        }
        return t
    }

    private fun b64(b: ByteArray) = Base64.encodeToString(b, Base64.NO_WRAP)
    private fun de64(s: String) = Base64.decode(s, Base64.NO_WRAP)
}
