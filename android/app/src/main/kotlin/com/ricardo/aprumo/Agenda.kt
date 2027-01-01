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
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/** O que o app deixou anotado para os próximos dias, para o lembrete e o widget. */
object Agenda {
    fun prefs(c: Context): SharedPreferences =
        c.getSharedPreferences("aprumo_nativo", Context.MODE_PRIVATE)

    fun hoje(): String = chave(Calendar.getInstance())

    private fun chave(k: Calendar): String {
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
        c, when (ir) { null -> 1; "semana" -> 4; "agua" -> 5; "financas" -> 6; "treino" -> 10; else -> 3 },
        Intent(c, MainActivity::class.java)
            .apply { if (ir != null) putExtra("ir", ir) }
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun alarme(c: Context, codigo: Int, acao: String, quando: Calendar?, exato: Boolean) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            c, codigo, Intent(c, Lembrete::class.java).setAction(acao),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(pi)
        val t = quando?.timeInMillis ?: return
        if (exato && (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()))
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
        else am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
    }

    private fun noMinuto(minuto: Int): Calendar = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, minuto / 60)
        set(Calendar.MINUTE, minuto % 60)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }

    /** Próximo horário de água dentro da janela do dia, ou o primeiro de amanhã. */
    private fun proximaAgua(c: Context): Calendar? {
        val p = prefs(c)
        if (!p.getBoolean("aguaAviso", false)) return null
        val de = p.getInt("aguaDe", 480)
        val ate = p.getInt("aguaAte", 1320)
        val cada = maxOf(30, p.getInt("aguaCada", 120))
        val agora = System.currentTimeMillis()
        var m = de + cada
        while (m <= ate) {
            val k = noMinuto(m)
            if (k.timeInMillis > agora) return k
            m += cada
        }
        return noMinuto(minOf(de + cada, ate)).apply { add(Calendar.DAY_OF_MONTH, 1) }
    }

    /** O Android pode atrasar o alarme: tarde da noite não avisa. */
    fun horaDeAgua(c: Context): Boolean {
        val k = Calendar.getInstance()
        val m = k.get(Calendar.HOUR_OF_DAY) * 60 + k.get(Calendar.MINUTE)
        return m in prefs(c).getInt("aguaDe", 480)..(prefs(c).getInt("aguaAte", 1320) + 15)
    }

    private fun faturas(c: Context): JSONObject = try {
        JSONObject(prefs(c).getString("faturas", "{}") ?: "{}")
    } catch (e: Exception) {
        JSONObject()
    }

    /** Aviso de cartão de hoje, ou null se não há ou está desligado. */
    fun faturaHoje(c: Context): JSONObject? =
        if (prefs(c).getBoolean("avisoFatura", false)) faturas(c).optJSONObject(hoje()) else null

    /** Próximo dia com algo a dizer sobre cartão. */
    private fun proximaFatura(c: Context): Calendar? {
        if (!prefs(c).getBoolean("avisoFatura", false)) return null
        val l = faturas(c)
        val k = noMinuto(prefs(c).getInt("avisoFaturaMin", 540))
        for (i in 0..36) {
            if (k.timeInMillis > System.currentTimeMillis() && l.has(chave(k))) return k
            k.add(Calendar.DAY_OF_MONTH, 1)
        }
        return null
    }

    /** Domingo no fim da tarde. */
    private fun proximoDomingo(c: Context): Calendar? {
        if (!prefs(c).getBoolean("resumoSemana", false)) return null
        val k = noMinuto(18 * 60 + 30)
        while (k.get(Calendar.DAY_OF_WEEK) != Calendar.SUNDAY ||
            k.timeInMillis <= System.currentTimeMillis()
        ) k.add(Calendar.DAY_OF_MONTH, 1)
        return k
    }

    /** Água de hoje: o que o app anotou e o que foi tocado no aviso. */
    fun agua(c: Context): Int {
        val k = hoje()
        var total = doDia(c)?.optInt("agua") ?: 0
        val l = pendentes(c)
        for (i in 0 until l.length()) {
            val x = l.getJSONObject(i)
            if (x.optString("dia") == k) total += x.optInt("ml")
        }
        return total
    }

    private fun pendentes(c: Context): JSONArray = try {
        JSONArray(prefs(c).getString("aguaPendente", "[]") ?: "[]")
    } catch (e: Exception) {
        JSONArray()
    }

    @Synchronized
    fun beber(c: Context, ml: Int) {
        val l = pendentes(c).put(JSONObject().put("dia", hoje()).put("ml", ml))
        prefs(c).edit().putString("aguaPendente", l.toString())
            .putLong("aguaEm", System.currentTimeMillis()).commit()
    }

    /** Entrega ao app o que foi anotado pelo aviso, uma vez só. */
    @Synchronized
    fun tirarPendentes(c: Context): String {
        val l = pendentes(c).toString()
        prefs(c).edit().remove("aguaPendente").commit()
        return l
    }

    private const val BLOCO = 25 * 60 * 1000L
    private const val CICLO = 30 * 60 * 1000L

    /** Modo foco 25/5 contando desde [inicio]; 0 para. */
    fun foco(c: Context, inicio: Long, nome: String) {
        prefs(c).edit().putLong("focoInicio", inicio).putString("focoNome", nome).apply()
        if (inicio <= 0)
            (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(15)
        alarme(c, 8, "aprumo.FOCO", proximoBloco(c), true)
    }

    /** Quanto do ciclo de 30 minutos já passou, ou -1 se não há foco contando. */
    private fun noCiclo(c: Context): Long {
        val inicio = prefs(c).getLong("focoInicio", 0)
        val passou = System.currentTimeMillis() - inicio
        // Cronômetro esquecido ligado: depois de 4 horas não avisa mais.
        if (inicio <= 0 || passou < 0 || passou > 8 * CICLO + 60000) return -1
        return passou % CICLO
    }

    private fun proximoBloco(c: Context): Calendar? {
        val r = noCiclo(c)
        if (r < 0) return null
        val falta = (if (r < BLOCO) BLOCO else CICLO) - r
        return Calendar.getInstance().apply { timeInMillis = System.currentTimeMillis() + falta }
    }

    /** true = descanso, false = estudo, null = sem foco. */
    fun descansando(c: Context): Boolean? {
        val r = noCiclo(c)
        return if (r < 0) null else r >= BLOCO
    }

    /** Logo depois da meia-noite, só se há o widget de resumo na tela. */
    private fun viradaDoDia(c: Context): Calendar? =
        if (!WidgetResumo.existe(c)) null
        else noMinuto(1).apply { add(Calendar.DAY_OF_MONTH, 1) }

    fun agendar(c: Context) {
        alarme(c, 10, "aprumo.DIA", viradaDoDia(c), false)
        alarme(c, 8, "aprumo.FOCO", proximoBloco(c), true)
        alarme(c, 6, "aprumo.AGUA", proximaAgua(c), false)
        alarme(c, 7, "aprumo.SEMANA", proximoDomingo(c), false)
        alarme(c, 9, "aprumo.FATURA", proximaFatura(c), true)
        var diario: Calendar? = null
        if (prefs(c).getBoolean("lembrete", false)) {
            diario = noMinuto(prefs(c).getInt("minuto", 420))
            if (diario.timeInMillis <= System.currentTimeMillis()) diario.add(Calendar.DAY_OF_MONTH, 1)
        }
        alarme(c, 2, "aprumo.LEMBRAR", diario, true)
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
        when (i.action) {
            "aprumo.LEMBRAR" -> avisar(c)
            "aprumo.AGUA" -> if (Agenda.horaDeAgua(c)) agua(c)
            "aprumo.SEMANA" -> semana(c)
            "aprumo.FOCO" -> foco(c)
            "aprumo.FATURA" -> fatura(c)
            "aprumo.BEBER" -> {
                Agenda.beber(c, i.getIntExtra("ml", 300))
                agua(c, respondeu = true)
            }
            // No widget o número já muda na hora: não precisa de aviso.
            "aprumo.BEBER_WIDGET" -> {
                Agenda.beber(c, i.getIntExtra("ml", 300))
                gerente(c).cancel(13)
            }
        }
        Agenda.agendar(c)
        WidgetTreino.atualizar(c)
        WidgetResumo.atualizar(c)
    }

    private fun gerente(c: Context) =
        c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private fun agua(c: Context, respondeu: Boolean = false) {
        val d = Agenda.doDia(c)
        val meta = d?.optInt("meta") ?: 0
        val tem = Agenda.agua(c)
        if (meta > 0 && tem >= meta) {
            gerente(c).cancel(13)
            return
        }
        // Bebeu há pouco: não incomoda.
        val faz = System.currentTimeMillis() - Agenda.prefs(c).getLong("aguaEm", 0)
        if (!respondeu && faz in 0..(40 * 60 * 1000L)) return
        val b = Agenda.canal(c, "agua", "Lembretes de água", NotificationManager.IMPORTANCE_DEFAULT)
            .setSmallIcon(R.drawable.ic_aprumo)
            .setContentTitle(if (respondeu) "Anotado" else "Hora de beber água")
            .setContentText(
                if (meta > 0) "$tem de $meta ml hoje. Faltam ${meta - tem} ml."
                else "Anote quanto bebeu."
            )
            .setContentIntent(Agenda.abrirApp(c, "agua"))
            .setOnlyAlertOnce(respondeu)
            .setAutoCancel(true)
        if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(if (respondeu) 8000L else 2 * 60 * 60 * 1000L)
        for (ml in intArrayOf(200, 300, 500)) {
            val pi = PendingIntent.getBroadcast(
                c, 1000 + ml,
                Intent(c, Lembrete::class.java).setAction("aprumo.BEBER").putExtra("ml", ml),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            @Suppress("DEPRECATION")
            b.addAction(Notification.Action.Builder(0, "+$ml ml", pi).build())
        }
        gerente(c).notify(13, b.build())
    }

    private fun foco(c: Context) {
        val descanso = Agenda.descansando(c) ?: return
        val nome = Agenda.prefs(c).getString("focoNome", "") ?: ""
        val n = Agenda.canal(c, "foco", "Modo foco", NotificationManager.IMPORTANCE_HIGH)
            .setSmallIcon(R.drawable.ic_aprumo)
            .setContentTitle(if (descanso) "Hora de descansar" else "Volte ao estudo")
            .setContentText(
                if (descanso) "25 minutos feitos. Descanse 5."
                else if (nome.isEmpty()) "Mais 25 minutos." else "Mais 25 minutos de $nome."
            )
            .setContentIntent(Agenda.abrirApp(c))
            .setAutoCancel(true)
            .build()
        gerente(c).notify(15, n)
    }

    private fun fatura(c: Context) {
        val d = Agenda.faturaHoje(c) ?: return
        val texto = d.optString("x")
        val n = Agenda.canal(c, "fatura", "Fatura do cartão", NotificationManager.IMPORTANCE_HIGH)
            .setSmallIcon(R.drawable.ic_aprumo)
            .setContentTitle(d.optString("t"))
            .setContentText(texto)
            .setStyle(Notification.BigTextStyle().bigText(texto))
            .setContentIntent(Agenda.abrirApp(c, "financas"))
            .setAutoCancel(true)
            .build()
        gerente(c).notify(16, n)
    }

    private fun semana(c: Context) {
        val p = Agenda.prefs(c)
        // O texto só vale se foi calculado nesta semana.
        val texto = if (p.getString("semanaAte", "") == Agenda.hoje()) p.getString("semanaTexto", "") else ""
        val n = Agenda.canal(c, "semana", "Resumo da semana", NotificationManager.IMPORTANCE_DEFAULT)
            .setSmallIcon(R.drawable.ic_aprumo)
            .setContentTitle("Como foi sua semana")
            .setContentText(if (texto.isNullOrEmpty()) "Toque para ver o resumo." else texto)
            .setStyle(
                Notification.BigTextStyle()
                    .bigText(if (texto.isNullOrEmpty()) "Toque para ver o resumo." else texto)
            )
            .setContentIntent(Agenda.abrirApp(c, "semana"))
            .setAutoCancel(true)
            .build()
        gerente(c).notify(14, n)
    }

    private fun avisar(c: Context) {
        val d = Agenda.doDia(c)
        val treino = d?.optString("treino") ?: ""
        val feito = d?.optBoolean("feito") ?: false
        val tarefas = d?.optInt("tarefas") ?: 0
        val contas = d?.optInt("contas") ?: 0
        val revisoes = d?.optInt("revisoes") ?: 0
        val prova = d?.optString("prova") ?: ""
        // Dia conhecido e sem nada a fazer: não incomoda.
        if (d != null && (treino.isEmpty() || feito) && tarefas == 0 && contas == 0 &&
            revisoes == 0 && prova.isEmpty()
        ) return
        // Só há fatura, e ela já tem aviso próprio hoje.
        if (d != null && (treino.isEmpty() || feito) && tarefas == 0 && revisoes == 0 &&
            prova.isEmpty() && contas <= d.optInt("faturas") && Agenda.faturaHoje(c) != null
        ) return
        val titulo = when {
            d == null -> "Hora do treino"
            treino.isNotEmpty() && !feito -> "Hoje: $treino"
            prova.isNotEmpty() -> prova.replaceFirstChar { it.uppercase() }
            tarefas > 0 -> "Suas tarefas de hoje"
            revisoes > 0 -> "Hora de revisar"
            else -> "Contas para pagar"
        }
        val partes = ArrayList<String>()
        if (prova.isNotEmpty() && treino.isNotEmpty() && !feito) partes.add(prova)
        if (tarefas > 0) partes.add(if (tarefas == 1) "1 tarefa" else "$tarefas tarefas")
        if (contas > 0) partes.add(if (contas == 1) "1 conta a pagar" else "$contas contas a pagar")
        if (revisoes > 0) partes.add(if (revisoes == 1) "1 revisão" else "$revisoes revisões")
        val lista = if (partes.size < 2) partes.joinToString()
        else partes.dropLast(1).joinToString(", ") + " e " + partes.last()
        val texto = when {
            d == null -> "Abra o Aprumo para ver o treino de hoje."
            partes.isNotEmpty() -> "Hoje também: $lista."
            treino.isEmpty() || feito -> "Toque para abrir."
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
