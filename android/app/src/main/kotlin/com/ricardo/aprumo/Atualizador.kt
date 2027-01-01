package com.ricardo.aprumo

import android.app.ActivityManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.os.Build
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

/**
 * Busca versões novas nas Releases do GitHub. O Android só aceita o arquivo
 * se ele tiver a mesma assinatura do app instalado.
 */
object Atualizador {
    class Nova(val versao: String, val url: String, val sha256: String, val notas: String)

    fun instalada(c: Context): String =
        c.packageManager.getPackageInfo(c.packageName, 0).versionName ?: "0"

    fun numeros(v: String): List<Int> =
        Regex("\\d+").findAll(v.substringBefore('+')).map { it.value.toIntOrNull() ?: 0 }.toList()

    fun maior(a: String, b: String): Boolean {
        val x = numeros(a)
        val y = numeros(b)
        for (i in 0 until maxOf(x.size, y.size)) {
            val d = (x.getOrNull(i) ?: 0) - (y.getOrNull(i) ?: 0)
            if (d != 0) return d > 0
        }
        return false
    }

    /** Null se já está na última. Lança erro se não conseguiu consultar. */
    fun procurar(c: Context): Nova? {
        val repo = Agenda.prefs(c).getString("repo", "") ?: ""
        if (repo.isEmpty()) return null
        val con = URL("https://api.github.com/repos/$repo/releases/latest")
            .openConnection() as HttpURLConnection
        con.connectTimeout = 15000
        con.readTimeout = 15000
        con.setRequestProperty("Accept", "application/vnd.github+json")
        con.setRequestProperty("User-Agent", "Aprumo")
        try {
            if (con.responseCode == 404) return null // ainda sem versão publicada
            if (con.responseCode != 200) throw Exception("resposta ${con.responseCode}")
            val j = JSONObject(con.inputStream.bufferedReader().readText())
            val v = j.getString("tag_name")
            if (!maior(v, instalada(c))) return null
            val a = j.getJSONArray("assets")
            val x = escolher((0 until a.length()).map { a.getJSONObject(it) }) ?: return null
            return Nova(
                v.trimStart('v'), x.getString("browser_download_url"),
                x.optString("digest").removePrefix("sha256:"), j.optString("body")
            )
        } finally {
            con.disconnect()
        }
    }

    /** O arquivo menor, só do tipo deste celular; senão, o que serve em todos. */
    private fun escolher(l: List<JSONObject>): JSONObject? {
        val apks = l.filter { it.getString("name").endsWith(".apk") }
        for (abi in Build.SUPPORTED_ABIS)
            apks.firstOrNull { it.getString("name").contains(abi) }?.let { return it }
        val tipos = listOf("arm64-v8a", "armeabi-v7a", "x86_64", "x86")
        return apks.firstOrNull { x -> tipos.none { x.getString("name").contains(it) } }
    }

    fun baixar(c: Context, n: Nova): File {
        val f = File(c.cacheDir, "atualizacao.apk")
        val con = URL(n.url).openConnection() as HttpURLConnection
        con.connectTimeout = 15000
        con.readTimeout = 30000
        val soma = MessageDigest.getInstance("SHA-256")
        try {
            if (con.responseCode != 200) throw Exception("download ${con.responseCode}")
            con.inputStream.use { de ->
                f.outputStream().use { para ->
                    val b = ByteArray(65536)
                    while (true) {
                        val q = de.read(b)
                        if (q < 0) break
                        soma.update(b, 0, q)
                        para.write(b, 0, q)
                    }
                }
            }
        } finally {
            con.disconnect()
        }
        val hex = soma.digest().joinToString("") { "%02x".format(it) }
        if (n.sha256.length == 64 && !hex.equals(n.sha256, true)) {
            f.delete()
            throw Exception("arquivo corrompido")
        }
        @Suppress("DEPRECATION")
        val info = c.packageManager.getPackageArchiveInfo(f.path, 0)
        if (info?.packageName != c.packageName) {
            f.delete()
            throw Exception("arquivo inesperado")
        }
        return f
    }

    fun podeInstalar(c: Context): Boolean =
        Build.VERSION.SDK_INT < 26 || c.packageManager.canRequestPackageInstalls()

    /** Do Android 12 em diante, atualizar a si mesmo dispensa confirmação. */
    fun instalar(c: Context, apk: File, versao: String, abrirTela: Boolean) {
        val pi = c.packageManager.packageInstaller
        val p = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        p.setAppPackageName(c.packageName)
        if (Build.VERSION.SDK_INT >= 31)
            p.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        val id = pi.createSession(p)
        pi.openSession(id).use { s ->
            s.openWrite("aprumo", 0, apk.length()).use { o ->
                apk.inputStream().use { it.copyTo(o) }
                s.fsync(o)
            }
            val i = Intent(c, Instalacao::class.java)
                .putExtra("versao", versao).putExtra("abrir", abrirTela)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
            s.commit(PendingIntent.getBroadcast(c, 78, i, flags).intentSender)
        }
    }

    fun avisar(c: Context, titulo: String, texto: String, toque: PendingIntent) {
        val n = Agenda.canal(c, "atualizacao", "Atualizações", NotificationManager.IMPORTANCE_DEFAULT)
            .setSmallIcon(R.drawable.ic_aprumo)
            .setContentTitle(titulo)
            .setContentText(texto)
            .setContentIntent(toque)
            .setAutoCancel(true)
            .build()
        (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(12, n)
    }

    /** Uma vez por dia, no Wi-Fi. */
    fun agendar(c: Context) {
        val js = c.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
        val p = Agenda.prefs(c)
        if (!p.getBoolean("atualizar", true) || p.getString("repo", "").isNullOrEmpty()) {
            js.cancel(77)
            return
        }
        if (js.allPendingJobs.any { it.id == 77 }) return
        js.schedule(
            JobInfo.Builder(77, ComponentName(c, BuscaDiaria::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_UNMETERED)
                .setPeriodic(24 * 60 * 60 * 1000L)
                .setPersisted(true)
                .build()
        )
    }
}

class BuscaDiaria : JobService() {
    override fun onStartJob(p: JobParameters): Boolean {
        val c = applicationContext
        Thread {
            try {
                val n = Atualizador.procurar(c)
                if (n != null) {
                    val e = ActivityManager.RunningAppProcessInfo()
                    ActivityManager.getMyMemoryState(e)
                    // Com o app aberto ou correndo com GPS, só avisa: instalar
                    // agora fecharia o treino no meio.
                    val emUso = GpsServico.ligado() || e.importance <=
                        ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND_SERVICE
                    if (emUso || !Atualizador.podeInstalar(c)) {
                        Atualizador.avisar(
                            c, "Aprumo ${n.versao} disponível",
                            "Abra Configurações e toque em Atualizações.", Agenda.abrirApp(c)
                        )
                    } else {
                        Atualizador.instalar(c, Atualizador.baixar(c, n), n.versao, false)
                    }
                }
            } catch (e: Exception) {
                // Sem internet ou GitHub fora do ar: tenta amanhã.
            }
            jobFinished(p, false)
        }.start()
        return true
    }

    override fun onStopJob(p: JobParameters): Boolean = true
}

class Instalacao : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val s = i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        if (s != PackageInstaller.STATUS_PENDING_USER_ACTION) return
        @Suppress("DEPRECATION")
        val tela = i.getParcelableExtra<Intent>(Intent.EXTRA_INTENT) ?: return
        tela.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (i.getBooleanExtra("abrir", false)) {
            c.startActivity(tela)
            return
        }
        Atualizador.avisar(
            c, "Atualização pronta", "Toque para instalar o Aprumo ${i.getStringExtra("versao")}.",
            PendingIntent.getActivity(
                c, 79, tela, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        )
    }
}
