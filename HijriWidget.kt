package hshev.gdhvv.com

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.icu.util.Calendar
import android.icu.util.IslamicCalendar
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews

class HijriWidget : AppWidgetProvider() {
    private val months = arrayOf("محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى",
        "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة")
    private val days = arrayOf("الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت")

    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(c, m, it) }
    }

    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, o: Bundle) {
        render(c, m, id)
    }

    private fun hijri(c: Context, plus: Int): IslamicCalendar {
        val p = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val country = p.getLong("flutter.country", 0L)
        val offset = p.getLong("flutter.offset$country", 0L).toInt()
        val cal = IslamicCalendar()
        cal.calculationType = when (p.getString("flutter.method", "uq")) {
            "civil" -> IslamicCalendar.CalculationType.ISLAMIC_CIVIL
            "astro" -> IslamicCalendar.CalculationType.ISLAMIC_TBLA
            else -> IslamicCalendar.CalculationType.ISLAMIC_UMALQURA
        }
        val now = java.util.Calendar.getInstance()
        now.set(java.util.Calendar.HOUR_OF_DAY, 12)
        now.add(java.util.Calendar.DATE, plus + offset)
        cal.timeInMillis = now.timeInMillis
        return cal
    }

    private fun text(h: IslamicCalendar) =
        "${h.get(Calendar.DAY_OF_MONTH)} ${months[h.get(Calendar.MONTH)]}"

    private fun render(c: Context, m: AppWidgetManager, id: Int) {
        val v = RemoteViews(c.packageName, R.layout.hijri_widget)
        val h = hijri(c, 0)
        v.setTextViewText(R.id.hijri, "${text(h)} ${h.get(Calendar.YEAR)} هـ")

        val now = java.util.Calendar.getInstance()
        val bg = when (now.get(java.util.Calendar.HOUR_OF_DAY)) {
            in 6..16 -> R.drawable.bg_day
            in 17..19 -> R.drawable.bg_sunset
            else -> R.drawable.bg_night
        }
        v.setInt(R.id.root, "setBackgroundResource", bg)

        val today = now.get(java.util.Calendar.DAY_OF_WEEK) - 1
        v.setTextViewText(R.id.next, (1..3).joinToString("  ❁  ") {
            "${days[(today + it) % 7]} ${text(hijri(c, it))}"
        })

        val height = m.getAppWidgetOptions(id)
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110)
        v.setViewVisibility(R.id.greg, if (height < 100) View.GONE else View.VISIBLE)
        v.setViewVisibility(R.id.next, if (height < 170) View.GONE else View.VISIBLE)

        c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
            v.setOnClickPendingIntent(R.id.root,
                PendingIntent.getActivity(c, 0, it, PendingIntent.FLAG_IMMUTABLE))
        }
        m.updateAppWidget(id, v)
    }
}