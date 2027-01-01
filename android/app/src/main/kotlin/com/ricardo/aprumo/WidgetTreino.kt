package com.ricardo.aprumo

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.widget.RemoteViews

class WidgetTreino : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        for (id in ids) m.updateAppWidget(id, montar(c))
    }

    companion object {
        fun atualizar(c: Context) {
            val m = AppWidgetManager.getInstance(c)
            val ids = m.getAppWidgetIds(ComponentName(c, WidgetTreino::class.java))
            if (ids.isNotEmpty()) for (id in ids) m.updateAppWidget(id, montar(c))
        }

        private fun montar(c: Context): RemoteViews {
            val d = Agenda.doDia(c)
            val treino = d?.optString("treino") ?: ""
            val feito = d?.optBoolean("feito") ?: false
            val tarefas = d?.optInt("tarefas") ?: 0
            val seq = d?.optInt("sequencia") ?: 0
            val v = RemoteViews(c.packageName, R.layout.widget_treino)
            v.setTextViewText(R.id.titulo, when {
                d == null -> "Aprumo"
                treino.isEmpty() -> "Dia de descanso"
                feito -> "Treino feito"
                else -> treino
            })
            val partes = ArrayList<String>()
            if (d == null) partes.add("Toque para ver o treino de hoje")
            if (seq > 0) partes.add(if (seq == 1) "1 dia seguido" else "$seq dias seguidos")
            if (tarefas > 0) partes.add(if (tarefas == 1) "1 tarefa" else "$tarefas tarefas")
            val contas = d?.optInt("contas") ?: 0
            if (contas > 0) partes.add(if (contas == 1) "1 conta" else "$contas contas")
            if (partes.isEmpty()) partes.add("Toque para abrir")
            v.setTextViewText(R.id.detalhe, partes.joinToString("  |  "))
            v.setOnClickPendingIntent(R.id.raiz, Agenda.abrirApp(c))
            v.setOnClickPendingIntent(R.id.gasto, Agenda.abrirApp(c, "gasto"))
            return v
        }
    }
}
