package com.ricardo.aprumo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Locale

/** Treino, água e dinheiro do dia num widget só. */
class WidgetResumo : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) m.updateAppWidget(id, montar(c, m, id))
        // Liga a virada do dia assim que o primeiro é colocado na tela.
        Agenda.agendar(c)
    }

    override fun onAppWidgetOptionsChanged(
        c: Context, m: AppWidgetManager, id: Int, opcoes: Bundle?
    ) {
        m.updateAppWidget(id, montar(c, m, id))
    }

    companion object {
        private fun ids(c: Context) = AppWidgetManager.getInstance(c)
            .getAppWidgetIds(ComponentName(c, WidgetResumo::class.java))

        fun existe(c: Context): Boolean = ids(c).isNotEmpty()

        fun atualizar(c: Context) {
            val m = AppWidgetManager.getInstance(c)
            for (id in ids(c)) m.updateAppWidget(id, montar(c, m, id))
        }

        /** Pede ao Android para colocar na tela inicial. False se não dá. */
        fun fixar(c: Context): Boolean {
            if (Build.VERSION.SDK_INT < 26) return false
            val m = AppWidgetManager.getInstance(c)
            return m.isRequestPinAppWidgetSupported &&
                m.requestPinAppWidget(ComponentName(c, WidgetResumo::class.java), null, null)
        }

        private fun milhar(v: Int): String =
            String.format(Locale.US, "%,d", v).replace(',', '.')

        /** Altura em dp, ou 0 se a tela inicial não informou. */
        private fun altura(c: Context, m: AppWidgetManager, id: Int): Int {
            val deitado = c.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
            return m.getAppWidgetOptions(id).getInt(
                if (deitado) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT
                else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT
            )
        }

        private fun montar(c: Context, m: AppWidgetManager, id: Int): RemoteViews {
            val v = RemoteViews(c.packageName, R.layout.widget_resumo)
            val d = Agenda.doDia(c)
            treino(c, v, d)
            agua(c, v, d)
            dinheiro(c, v)
            // Sem espaço, some a última linha em vez de cortar o texto.
            val a = altura(c, m, id)
            val letra = maxOf(1f, c.resources.configuration.fontScale)
            v.setViewVisibility(
                R.id.dinheiro, if (a in 1 until (160 * letra).toInt()) View.GONE else View.VISIBLE
            )
            return v
        }

        private fun treino(c: Context, v: RemoteViews, d: JSONObject?) {
            val nome = d?.optString("treino") ?: ""
            val titulo = when {
                d == null -> "Abra o Aprumo"
                nome.isEmpty() -> "Dia de descanso"
                d.optBoolean("feito") -> "Treino feito"
                else -> nome
            }
            v.setTextViewText(R.id.treino_texto, titulo)
            v.setContentDescription(R.id.treino, "Treino de hoje: $titulo")
            v.setOnClickPendingIntent(R.id.treino, Agenda.abrirApp(c, "treino"))
        }

        private fun agua(c: Context, v: RemoteViews, d: JSONObject?) {
            val meta = d?.optInt("meta") ?: 0
            val tem = Agenda.agua(c)
            val texto = if (meta > 0) "${milhar(tem)} de ${milhar(meta)} ml" else "${milhar(tem)} ml"
            v.setTextViewText(R.id.agua_texto, texto)
            v.setProgressBar(R.id.agua_barra, maxOf(meta, 1), if (meta > 0) minOf(tem, meta) else 0, false)
            v.setContentDescription(R.id.agua, "Água de hoje: $texto")
            v.setOnClickPendingIntent(R.id.agua, Agenda.abrirApp(c, "agua"))
            v.setOnClickPendingIntent(
                R.id.beber,
                PendingIntent.getBroadcast(
                    c, 1100,
                    Intent(c, Lembrete::class.java).setAction("aprumo.BEBER_WIDGET").putExtra("ml", 300),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
        }

        private fun dinheiro(c: Context, v: RemoteViews) {
            val j = try {
                JSONObject(Agenda.prefs(c).getString("dinheiro", "{}") ?: "{}")
            } catch (e: Exception) {
                JSONObject()
            }
            val dia = j.optString("dia")
            val hoje = Agenda.hoje()
            val escondido = "R\$ ••••"
            var nome = "Saldo agora"
            var saldo = j.optString("saldo")
            var nomeFim = j.optString("nomeFim")
            var fim = j.optString("fim")
            when {
                dia.length != 10 || j.optString("estado") == "vazio" -> {
                    nome = "Finanças"; saldo = "Toque para abrir"; nomeFim = ""; fim = ""
                }
                j.optString("estado") != "valores" -> {
                    saldo = escondido
                    fim = escondido
                    if (dia.take(7) != hoje.take(7)) nomeFim = "Fim do mês"
                }
                else -> {
                    // O app não abriu hoje: diz de que dia é o saldo.
                    if (dia != hoje) nome = "Saldo em ${dia.substring(8)}/${dia.substring(5, 7)}"
                    if (dia.take(7) != hoje.take(7)) { nomeFim = ""; fim = "" }
                }
            }
            v.setTextViewText(R.id.saldo_nome, nome)
            v.setTextViewText(R.id.saldo, saldo)
            v.setTextViewText(R.id.fim_nome, nomeFim)
            v.setTextViewText(R.id.fim, fim)
            v.setViewVisibility(R.id.fim_bloco, if (fim.isEmpty()) View.GONE else View.VISIBLE)
            v.setContentDescription(
                R.id.dinheiro,
                when {
                    saldo == escondido -> "Finanças. Valores escondidos."
                    fim.isEmpty() -> "$nome: $saldo"
                    else -> "$nome: $saldo. $nomeFim: $fim"
                }
            )
            v.setOnClickPendingIntent(R.id.dinheiro, Agenda.abrirApp(c, "financas"))
        }
    }
}
