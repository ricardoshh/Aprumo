package com.ricardo.aprumo

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var permissao: MethodChannel.Result? = null
    private var arquivo: MethodChannel.Result? = null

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
                Agenda.prefs(this).edit()
                    .putString("agenda", c.argument<String>("agenda"))
                    .putBoolean("lembrete", c.argument<Boolean>("lembrete") ?: false)
                    .putInt("minuto", c.argument<Int>("minuto") ?: 420)
                    .putString("repo", c.argument<String>("repo") ?: "")
                    .putBoolean("atualizar", c.argument<Boolean>("atualizar") ?: true)
                    .apply()
                Agenda.agendar(this)
                WidgetTreino.atualizar(this)
                Atualizador.agendar(applicationContext)
                r.success(null)
            }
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

/** Um arquivo em Downloads/Aprumo, sempre regravado. Sobrevive à desinstalação. */
object Backup {
    private const val NOME = "Aprumo-backup.json"

    @Synchronized
    fun gravar(c: Context, texto: String): String? {
        val bytes = texto.toByteArray(Charsets.UTF_8)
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
