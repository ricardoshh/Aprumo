package com.ricardo.aprumo

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import org.json.JSONObject
import java.util.Calendar

/** O que o app deixou anotado para os próximos dias, para o lembrete e o widget. */
object Agenda {
    fun prefs(c: Context): SharedPreferences =
        c.getSharedPreferences("aprumo_nativo", Context.MODE_PRIVATE)

    fun hoje(): String {
        val k = Calendar.getInstance()
        return "%04d-%02d-%02d".format(
            java.util.Locale.US,
            k.get(Calendar.YEAR), k.get(Calendar.MONTH) + 1, k.get(Calendar.DAY_OF_MONTH)
        )
    }

    /** Dia de hoje: treino, feito, tarefas, sequencia. Null se não há nada anotado. */
    fun doDia(c: Context): JSONObject? = try {
        JSONObject(prefs(c).getString("agenda", "{}") ?: "{}").optJSONObject(hoje())
    } catch (e: Exception) {
        null
    }

    fun abrirApp(c: Context, ir: String? = null): PendingIntent = PendingIntent.getActivity(
        c, if (ir == null) 1 else 3,
        Intent(c, MainActivity::class.java)
            .apply { if (ir != null) putExtra("ir", ir) }
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun agendar(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            c, 2, Intent(c, Lembrete::class.java).setAction("aprumo.LEMBRAR"),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(pi)
        if (!prefs(c).getBoolean("lembrete", false)) return
        val m = prefs(c).getInt("minuto", 420)
        val k = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, m / 60)
            set(Calendar.MINUTE, m % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis()) add(Calendar.DAY_OF_MONTH, 1)
        }
        val exato = Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()
        if (exato) am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, k.timeInMillis, pi)
        else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, k.timeInMillis, pi)
    }

    fun canal(c: Context, id: String, nome: String, importancia: Int): Notification.Builder {
        if (Build.VERSION.SDK_INT < 26) {
            @Suppress("DEPRECATION")
            return Notification.Builder(c)
        }
        (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
            .createNotificationChannel(NotificationChannel(id, nome, importancia))
        return Notification.Builder(c, id)
    }
}

class Lembrete : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (i.action == "aprumo.LEMBRAR") avisar(c)
        Agenda.agendar(c)
        WidgetTreino.atualizar(c)
    }

    private fun avisar(c: Context) {
        val d = Agenda.doDia(c)
        val treino = d?.optString("treino") ?: ""
        val feito = d?.optBoolean("feito") ?: false
        val tarefas = d?.optInt("tarefas") ?: 0
        val contas = d?.optInt("contas") ?: 0
        // Dia conhecido e sem nada a fazer: não incomoda.
        if (d != null && (treino.isEmpty() || feito) && tarefas == 0 && contas == 0) return
        val titulo = when {
            d == null -> "Hora do treino"
            treino.isNotEmpty() && !feito -> "Hoje: $treino"
            tarefas > 0 -> "Suas tarefas de hoje"
            else -> "Contas para pagar"
        }
        val partes = ArrayList<String>()
        if (tarefas > 0) partes.add(if (tarefas == 1) "1 tarefa" else "$tarefas tarefas")
        if (contas > 0) partes.add(if (contas == 1) "1 conta a pagar" else "$contas contas a pagar")
        val texto = when {
            d == null -> "Abra o Aprumo para ver o treino de hoje."
            partes.isNotEmpty() -> "Hoje também: " + partes.joinToString(" e ") + "."
            else -> "Toque para começar."
        }
        val n = Agenda.canal(c, "lembrete", "Lembrete diário", NotificationManager.IMPORTANCE_HIGH)
            .setSmallIcon(R.drawable.ic_aprumo)
            .setContentTitle(titulo)
            .setContentText(texto)
            .setContentIntent(Agenda.abrirApp(c))
            .setAutoCancel(true)
            .build()
        (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(10, n)
    }
}
