import 'dart:math';

const firstYear = 1357, lastYear = 1498;

class HDate {
  final int y, m, d;
  const HDate(this.y, this.m, this.d);
  int get key => y * 10000 + m * 100 + d;
  @override
  bool operator ==(Object other) => other is HDate && other.key == key;
  @override
  int get hashCode => key;
}

/// محوّل أم القرى يُمرَّر من الواجهة (مكتبة hijri)
typedef UqConverter = HDate Function(DateTime g);

/// كل التواريخ الميلادية هنا DateTime.utc بدون ساعات
DateTime dateOnly(DateTime g) => DateTime.utc(g.year, g.month, g.day);
DateTime addDays(DateTime g, int n) => DateTime.utc(g.year, g.month, g.day + n);

class HijriCal {
  final String method; // uq | civil | astro
  final int offset; // -2..2
  final UqConverter uq;
  final _toH = <DateTime, HDate>{};
  final _toG = <HDate, DateTime?>{};
  HijriCal(this.method, this.offset, this.uq);

  int get _epoch => method == 'astro' ? 1948439 : 1948440;

  int _jdn(int y, int m, int d) =>
      d + (29.5 * (m - 1)).ceil() + (y - 1) * 354 + (3 + 11 * y) ~/ 30 + _epoch - 1;

  HDate of(DateTime g) => _toH[dateOnly(g)] ??= _convert(addDays(g, offset));

  HDate _convert(DateTime g) {
    if (method == 'uq') return uq(g);
    final jd = g.millisecondsSinceEpoch ~/ 86400000 +
        2440588 -
        (g.millisecondsSinceEpoch < 0 && g.millisecondsSinceEpoch % 86400000 != 0 ? 1 : 0);
    final y = (30 * (jd - _epoch) + 10646) ~/ 10631;
    final m = min(12, ((jd - (29 + _jdn(y, 1, 1))) / 29.5).ceil() + 1);
    return HDate(y, m, jd - _jdn(y, m, 1) + 1);
  }

  /// يرجع null إذا كان التاريخ غير موجود (مثل 30 في شهر من 29)
  DateTime? dateOf(HDate h) => _toG.putIfAbsent(h, () {
        var g = addDays(DateTime.utc(1970), _jdn(h.y, h.m, h.d) - 2440588 - offset);
        // بحث محدود: الفرق بين الطرق أيام قليلة فقط
        for (var i = 0; i < 10; i++) {
          final k = of(g).key;
          if (k == h.key) return g;
          g = addDays(g, k < h.key ? 1 : -1);
        }
        return null;
      });

  int monthLength(int y, int m) {
    final next = m == 12 ? HDate(y + 1, 1, 1) : HDate(y, m + 1, 1);
    return dateOf(next)!.difference(dateOf(HDate(y, m, 1))!).inDays;
  }

  /// العمر بالسنوات الهجرية، أو null لتاريخ مستقبلي
  int? age(DateTime birth, DateTime today) {
    if (birth.isAfter(today)) return null;
    final b = of(birth), t = of(today);
    return t.y - b.y - (t.m * 100 + t.d < b.m * 100 + b.d ? 1 : 0);
  }
}

bool isWhite(HDate h) => h.d >= 13 && h.d <= 15 && !(h.m == 12 && h.d == 13);

const _occasions = [
  ('رأس السنة الهجرية', 1, 1), ('عاشوراء', 1, 10), ('المولد النبوي', 3, 12),
  ('بداية رمضان', 9, 1), ('عيد الفطر', 10, 1), ('يوم عرفة', 12, 9),
  ('عيد الأضحى', 12, 10),
];

/// أقرب موعد لكل مناسبة، مرتبة حسب التاريخ دون تكرار
List<(String, DateTime)> upcomingEvents(HijriCal cal, DateTime today) {
  final year = cal.of(today).y;
  final list = <(String, DateTime)>[];
  for (final (name, m, d) in _occasions) {
    for (var y = year; y <= year + 1; y++) {
      final g = cal.dateOf(HDate(y, m, d));
      if (g != null && !g.isBefore(today)) {
        list.add((name, g));
        break;
      }
    }
  }
  for (var i = 0; i < 60; i++) {
    final g = addDays(today, i);
    if (isWhite(cal.of(g))) {
      list.add(('الأيام البيض', g));
      break;
    }
  }
  return list..sort((a, b) => a.$2.compareTo(b.$2));
}

/// شروق وغروب تقريبيان (معادلات NOAA) بالساعات المحلية، أو null إن لم يوجدا
(double, double)? sunTimes(DateTime day, double lat, double lon, Duration utcOffset) {
  const rad = pi / 180;
  final n = dateOnly(day).difference(DateTime.utc(day.year)).inDays;
  final g = 2 * pi * n / 365;
  final eot = 229.18 *
      (0.000075 + 0.001868 * cos(g) - 0.032077 * sin(g) -
          0.014615 * cos(2 * g) - 0.040849 * sin(2 * g));
  final decl = 0.006918 - 0.399912 * cos(g) + 0.070257 * sin(g) -
      0.006758 * cos(2 * g) + 0.000907 * sin(2 * g) -
      0.002697 * cos(3 * g) + 0.00148 * sin(3 * g);
  final c = (cos(90.833 * rad) - sin(lat * rad) * sin(decl)) /
      (cos(lat * rad) * cos(decl));
  if (!c.isFinite || c.abs() > 1) return null;
  final half = acos(c) / rad / 15;
  final noon = 12 - lon / 15 - eot / 60 + utcOffset.inMinutes / 60;
  return (noon - half, noon + half);
}

enum SkyPhase { dawn, day, dusk, night }

SkyPhase skyPhase(double now, double rise, double set) {
  if (now >= rise - 1 && now < rise + .5) return SkyPhase.dawn;
  if (now >= set - .75 && now < set + .75) return SkyPhase.dusk;
  return now >= rise && now < set ? SkyPhase.day : SkyPhase.night;
}