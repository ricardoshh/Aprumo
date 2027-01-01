package com.ricardo.aprumo

import android.Manifest
import android.app.Activity
import android.app.KeyguardManager
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var permissao: MethodChannel.Result? = null
    private var arquivo: MethodChannel.Result? = null
    private var credencial: MethodChannel.Result? = null
    private var destino: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) destino = intent?.getStringExtra("ir")
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra("ir")?.let { destino = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aprumo/nativo")
            .setMethodCallHandler { c, r ->
                try {
                    tratar(c, r)
                } catch (e: Exception) {
                    r.error("nativo", e.message, null)
                }
            }
    }

    private fun tratar(c: MethodCall, r: MethodChannel.Result) {
        when (c.method) {
            "sincronizar" -> {
                val antes = Agenda.doDia(this)?.optInt("agua") ?: 0
                Agenda.prefs(this).edit()
                    .putBoolean("aguaAviso", c.argument<Boolean>("aguaAviso") ?: false)
                    .putInt("aguaDe", c.argument<Int>("aguaDe") ?: 480)
                    .putInt("aguaAte", c.argument<Int>("aguaAte") ?: 1320)
                    .putInt("aguaCada", c.argument<Int>("aguaCada") ?: 120)
                    .putBoolean("resumoSemana", c.argument<Boolean>("resumoSemana") ?: false)
                    .putString("semanaAte", c.argument<String>("semanaAte") ?: "")
                    .putString("semanaTexto", c.argument<String>("semanaTexto") ?: "")
                    .putString("agenda", c.argument<String>("agenda"))
                    .putBoolean("avisoFatura", c.argument<Boolean>("avisoFatura") ?: false)
                    .putInt("avisoFaturaMin", c.argument<Int>("avisoFaturaMin") ?: 540)
                    .putString("faturas", c.argument<String>("faturas") ?: "{}")
                    .putString("dinheiro", c.argument<String>("dinheiro") ?: "{}")
                    .putBoolean("lembrete", c.argument<Boolean>("lembrete") ?: false)
                    .putInt("minuto", c.argument<Int>("minuto") ?: 420)
                    .putString("repo", c.argument<String>("repo") ?: "")
                    .putBoolean("atualizar", c.argument<Boolean>("atualizar") ?: true)
                    .apply()
                if ((Agenda.doDia(this)?.optInt("agua") ?: 0) > antes)
                    Agenda.prefs(this).edit().putLong("aguaEm", System.currentTimeMillis()).apply()
                Agenda.agendar(this)
                WidgetTreino.atualizar(this)
                WidgetResumo.atualizar(this)
                Atualizador.agendar(applicationContext)
                r.success(null)
            }
            "fixarWidget" -> r.success(WidgetResumo.fixar(this))
            "aguaPendente" -> r.success(Agenda.tirarPendentes(this))
            "pedirNotificacao" ->
                if (Build.VERSION.SDK_INT < 33) r.success(true)
                else pedir(arrayOf(Manifest.permission.POST_NOTIFICATIONS), r)
            "backup" -> {
                val texto = c.argument<String>("texto") ?: ""
                val p = applicationContext
                Thread {
                    val ok = try { Backup.gravar(p, texto) } catch (e: Exception) { null }
                    runOnUiThread { r.success(ok) }
                }.start()
            }
            "abrirBackup" -> {
                arquivo?.success(null)
                arquivo = r
                val i = Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
                startActivityForResult(i, 71)
            }
            // Fora do backup do Google: as fotos não saem do aparelho.
            "pastaFotos" -> r.success(File(noBackupFilesDir, "fotos").apply { mkdirs() }.path)
            // "ok", "permissao", "aproximada" ou "desligado".
            "gpsSituacao" -> r.success(GpsServico.situacao(this))
            "gpsPermissao" ->
                if (GpsServico.permitido(this)) r.success(true)
                else pedir(
                    arrayOf(
                        Manifest.permission.ACCESS_FINE_LOCATION,
                        Manifest.permission.ACCESS_COARSE_LOCATION
                    ), r
                )
            "gpsIniciar" -> {
                GpsServico.zerar()
                val i = Intent(this, GpsServico::class.java)
                if (Build.VERSION.SDK_INT >= 26) startForegroundService(i) else startService(i)
                r.success(null)
            }
            "gpsZerar" -> {
                GpsServico.zerar(comSinal = true)
                r.success(null)
            }
            "ajustesGps" -> {
                startActivity(Intent(android.provider.Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                r.success(null)
            }
            "ajustesApp" -> {
                startActivity(
                    Intent(
                        android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", packageName, null)
                    )
                )
                r.success(null)
            }
            "foco" -> {
                Agenda.foco(
                    this, c.argument<Number>("inicio")?.toLong() ?: 0L,
                    c.argument<String>("nome") ?: ""
                )
                r.success(null)
            }
            "musica" -> {
                Musica.baixar(this, c.argument<Boolean>("baixar") ?: false)
                r.success(null)
            }
            "gpsPausar" -> {
                GpsServico.pausar(c.argument<Boolean>("pausado") ?: false)
                r.success(null)
            }
            "gpsEstado" -> r.success(GpsServico.estado())
            "gpsParar" -> {
                val e = GpsServico.estado()
                stopService(Intent(this, GpsServico::class.java))
                r.success(e)
            }
            "destino" -> {
                r.success(destino)
                destino = null
            }
            "autenticar" -> autenticar(r)
            "esconderRecentes" -> {
                if (Build.VERSION.SDK_INT >= 33)
                    setRecentsScreenshotEnabled(!(c.argument<Boolean>("ligado") ?: false))
                r.success(null)
            }
            "senhaBackup" -> {
                val s = c.argument<String>("senha")
                val p = applicationContext
                Thread {
                    val ok = try { Cofre.definir(p, s); true } catch (e: Exception) { false }
                    runOnUiThread { r.success(ok) }
                }.start()
            }
            "backupTemSenha" -> r.success(Cofre.ativo(this))
            "decifrar" -> segundoPlano(r) {
                Cofre.decifrar(c.argument<String>("texto") ?: "", c.argument<String>("senha") ?: "")
            }
            "versao" -> r.success(Atualizador.instalada(this))
            "podeInstalar" -> r.success(Atualizador.podeInstalar(this))
            "liberarInstalacao" -> {
                if (Build.VERSION.SDK_INT >= 26) startActivity(
                    Intent(
                        android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:$packageName")
                    )
                )
                r.success(null)
            }
            // "" = já está na última; null = não conseguiu consultar.
            "procurarVersao" -> segundoPlano(r) { Atualizador.procurar(it)?.versao ?: "" }
            "atualizar" -> segundoPlano(r) {
                val n = Atualizador.procurar(it)
                if (n == null) "" else {
                    Atualizador.instalar(it, Atualizador.baixar(it, n), n.versao, true)
                    n.versao
                }
            }
            else -> r.notImplemented()
        }
    }

    /** Usa a digital, o rosto ou a senha que a pessoa já tem no celular. */
    private fun autenticar(r: MethodChannel.Result) {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!km.isDeviceSecure) {
            r.success("sem")
            return
        }
        if (Build.VERSION.SDK_INT >= 30) {
            BiometricPrompt.Builder(this)
                .setTitle("Aprumo")
                .setSubtitle("Desbloqueie para ver seus dados")
                .setAllowedAuthenticators(
                    BiometricManager.Authenticators.BIOMETRIC_WEAK or
                        BiometricManager.Authenticators.DEVICE_CREDENTIAL
                )
                .build()
                .authenticate(CancellationSignal(), mainExecutor,
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(x: BiometricPrompt.AuthenticationResult?) {
                            r.success("ok")
                        }

                        override fun onAuthenticationError(codigo: Int, msg: CharSequence?) {
                            r.success("falhou")
                        }
                    })
            return
        }
        @Suppress("DEPRECATION")
        val i = km.createConfirmDeviceCredentialIntent("Aprumo", "Desbloqueie para ver seus dados")
        if (i == null) {
            r.success("sem")
            return
        }
        credencial?.success("falhou")
        credencial = r
        startActivityForResult(i, 72)
    }

    private fun segundoPlano(r: MethodChannel.Result, f: (Context) -> String?) {
        val c = applicationContext
        Thread {
            val v = try { f(c) } catch (e: Exception) { null }
            runOnUiThread { r.success(v) }
        }.start()
    }

    private fun pedir(p: Array<String>, r: MethodChannel.Result) {
        if (checkSelfPermission(p[0]) == PackageManager.PERMISSION_GRANTED) {
            r.success(true)
            return
        }
        permissao?.success(false)
        permissao = r
        requestPermissions(p, 70)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 70) return
        permissao?.success(
            grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        )
        permissao = null
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 72) {
            credencial?.success(if (resultCode == Activity.RESULT_OK) "ok" else "falhou")
            credencial = null
            return
        }
        if (requestCode != 71) return
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        val texto = try {
            uri?.let { u ->
                contentResolver.openInputStream(u)?.use { it.readBytes().toString(Charsets.UTF_8) }
            }
        } catch (e: Exception) {
            null
        }
        arquivo?.success(texto)
        arquivo = null
    }
}

/** Abaixa a música de outros apps enquanto a voz fala. Ela não para. */
object Musica {
    private var pedido: AudioFocusRequest? = null

    fun baixar(c: Context, sim: Boolean) {
        val am = c.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION")
            if (sim) am.requestAudioFocus(
                null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK
            ) else am.abandonAudioFocus(null)
            return
        }
        if (!sim) {
            pedido?.let { am.abandonAudioFocusRequest(it) }
            pedido = null
            return
        }
        if (pedido != null) return
        val p = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            .build()
        pedido = p
        am.requestAudioFocus(p)
    }
}

/** Um arquivo em Downloads/Aprumo, sempre regravado. Sobrevive à desinstalação. */
object Backup {
    private const val NOME = "Aprumo-backup.json"

    @Synchronized
    fun gravar(c: Context, texto: String): String? {
        val bytes = Cofre.cifrar(c, texto).toByteArray(Charsets.UTF_8)
        if (Build.VERSION.SDK_INT < 29) {
            val f = File(c.getExternalFilesDir(null), NOME)
            f.writeBytes(bytes)
            return f.path
        }
        val p = Agenda.prefs(c)
        val tabela = MediaStore.Downloads.EXTERNAL_CONTENT_URI
        val antigo = p.getLong("backupId", -1)
        if (antigo >= 0) {
            try {
                c.contentResolver.openOutputStream(ContentUris.withAppendedId(tabela, antigo), "wt")
                    ?.use { it.write(bytes); return "Downloads/Aprumo/$NOME" }
            } catch (e: Exception) {
                // O arquivo foi apagado: cria outro.
            }
        }
        val v = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, NOME)
            put(MediaStore.Downloads.MIME_TYPE, "application/json")
            put(MediaStore.Downloads.RELATIVE_PATH, "Download/Aprumo")
        }
        val uri: Uri = c.contentResolver.insert(tabela, v) ?: return null
        c.contentResolver.openOutputStream(uri, "wt")?.use { it.write(bytes) } ?: return null
        p.edit().putLong("backupId", ContentUris.parseId(uri)).apply()
        return "Downloads/Aprumo/$NOME"
    }
}
