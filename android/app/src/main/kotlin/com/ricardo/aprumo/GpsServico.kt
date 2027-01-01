package com.ricardo.aprumo

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.os.PowerManager
import android.os.SystemClock
import java.util.Locale

/** Mede a corrida com a tela apagada. */
class GpsServico : Service(), LocationListener {
    companion object {
        private val trava = Any()
        private var ativo = false
        private var provedor = true
        private var pausado = false
        private var metros = 0.0
        private var precisao = -1f
        private var ultimo: Location? = null
        private var descartes = 0
        private var inicio = 0L
        private var pausaEm = 0L
        private var parado = 0L
        private var marcoKm = 0L
        private var marcoPonto = 0.0
        private val parciais = ArrayList<Int>()
        private val pontos = StringBuilder()
        private val recentes = ArrayDeque<Pair<Long, Double>>()

        fun permitido(c: Context) =
            c.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED

        /** Confere tudo o que impede a medição, antes de começar. */
        fun situacao(c: Context): String {
            if (!permitido(c)) return if (
                c.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
                PackageManager.PERMISSION_GRANTED
            ) "aproximada" else "permissao"
            return if (gpsLigado(c)) "ok" else "desligado"
        }

        private fun gpsLigado(c: Context) = try {
            (c.getSystemService(Context.LOCATION_SERVICE) as LocationManager)
                .isProviderEnabled(LocationManager.GPS_PROVIDER)
        } catch (e: Exception) {
            false
        }

        fun ligado(): Boolean = synchronized(trava) { ativo }

        /** Milissegundos de corrida, sem contar pausas. */
        private fun agora(): Long {
            val t = if (pausado) pausaEm else SystemClock.elapsedRealtime()
            return t - inicio - parado
        }

        fun zerar(comSinal: Boolean = false) = synchronized(trava) {
            if (!comSinal) precisao = -1f
            metros = 0.0; ultimo = null; descartes = 0
            inicio = SystemClock.elapsedRealtime(); parado = 0; pausado = false
            marcoKm = 0; marcoPonto = 0.0
            parciais.clear(); pontos.setLength(0); recentes.clear()
        }

        fun pausar(p: Boolean) = synchronized(trava) {
            if (p != pausado) {
                val t = SystemClock.elapsedRealtime()
                if (p) pausaEm = t else parado += t - pausaEm
                pausado = p
                ultimo = null
                recentes.clear()
            }
        }

        fun estado(): Map<String, Any> = synchronized(trava) {
            // Ritmo dos últimos segundos, em segundos por quilômetro.
            val a = recentes.firstOrNull()
            val b = recentes.lastOrNull()
            val ritmo = if (a != null && b != null && b.second - a.second > 15)
                (b.first - a.first) / 1000.0 / ((b.second - a.second) / 1000.0) else 0.0
            mapOf(
                "ativo" to ativo, "ligado" to provedor, "metros" to metros, "precisao" to precisao.toDouble(),
                "ritmo" to ritmo, "parciais" to ArrayList(parciais), "pontos" to pontos.toString()
            )
        }

        private fun somar(l: Location) {
            precisao = l.accuracy
            if (pausado || l.accuracy > 30f) return
            val u = ultimo
            if (u == null) {
                ultimo = l
                if (pontos.isEmpty()) ponto(l)
                return
            }
            val dist = u.distanceTo(l).toDouble()
            val seg = (l.elapsedRealtimeNanos - u.elapsedRealtimeNanos) / 1e9
            if (seg <= 0) return
            // Movimento menor que o erro do GPS é ruído de quem está parado.
            if (dist < maxOf(4.0, l.accuracy * 0.4)) return
            if (dist / seg > 9.0) {
                // Salto impossível para quem corre a pé.
                if (++descartes >= 4) { ultimo = l; descartes = 0 }
                return
            }
            descartes = 0
            ultimo = l
            metros += dist
            val t = agora()
            recentes.addLast(t to metros)
            while (recentes.size > 2 && t - recentes.first().first > 30000) recentes.removeFirst()
            if (metros >= (parciais.size + 1) * 1000.0) {
                parciais.add(((t - marcoKm) / 1000).toInt())
                marcoKm = t
            }
            if (metros - marcoPonto >= 25) ponto(l)
        }

        private fun ponto(l: Location) {
            marcoPonto = metros
            if (pontos.isNotEmpty()) pontos.append(';')
            pontos.append(String.format(Locale.US, "%.5f,%.5f", l.latitude, l.longitude))
        }
    }

    private var cpu: PowerManager.WakeLock? = null

    override fun onBind(i: Intent?): IBinder? = null

    @SuppressLint("MissingPermission")
    override fun onStartCommand(i: Intent?, flags: Int, id: Int): Int {
        val n = Agenda.canal(this, "corrida", "Corrida em andamento", NotificationManager.IMPORTANCE_LOW)
            .setSmallIcon(R.drawable.ic_aprumo)
            .setContentTitle("Corrida em andamento")
            .setContentText("Medindo distância e ritmo.")
            .setContentIntent(Agenda.abrirApp(this))
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 29)
            startForeground(11, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
        else startForeground(11, n)
        if (!permitido(this)) { stopSelf(); return START_NOT_STICKY }
        synchronized(trava) { ativo = true; provedor = gpsLigado(this) }
        cpu = (getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "aprumo:corrida")
            .apply { acquire(4 * 60 * 60 * 1000L) }
        val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        try {
            lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 0f, this, mainLooper)
        } catch (e: Exception) {
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onLocationChanged(l: Location) = synchronized(trava) { somar(l) }

    // Android antigo chama estes; sem eles o app fecha.
    override fun onProviderEnabled(p: String) = synchronized(trava) { provedor = true }
    override fun onProviderDisabled(p: String) = synchronized(trava) { provedor = false; precisao = -1f }
    @Deprecated("Deprecated in Java")
    override fun onStatusChanged(p: String?, s: Int, e: Bundle?) {}

    override fun onDestroy() {
        (getSystemService(Context.LOCATION_SERVICE) as LocationManager).removeUpdates(this)
        cpu?.let { if (it.isHeld) it.release() }
        synchronized(trava) { ativo = false }
        super.onDestroy()
    }

    override fun onTaskRemoved(i: Intent?) {
        stopSelf()
        super.onTaskRemoved(i)
    }
}
