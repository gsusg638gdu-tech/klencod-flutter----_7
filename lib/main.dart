import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'hijri_core.dart';

const gold = Color(0xFFD9B25F);
const cream = Color(0xFFFFE6A7);
const weekDays = ['الاثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت','الأحد'];
const hMonths = ['محرم','صفر','ربيع الأول','ربيع الآخر','جمادى الأولى','جمادى الآخرة',
  'رجب','شعبان','رمضان','شوال','ذو القعدة','ذو الحجة'];
const gMonths = ['يناير','فبراير','مارس','أبريل','مايو','يونيو',
  'يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
const methods = {'uq': 'أم القرى', 'civil': 'الحساب المدني', 'astro': 'الحساب الفلكي الجدولي'};
const monthColors = [
  Color(0xFF1F4E5F), Color(0xFF5D4E75), Color(0xFF2E6B4F), Color(0xFF386A72),
  Color(0xFF7A5230), Color(0xFF6B4A5E), Color(0xFF34568B), Color(0xFF4B5D8A),
  Color(0xFF2D1E6B), Color(0xFF8A5A14), Color(0xFF4F5B2A), Color(0xFF0F5C45),
];
const countries = [
  ('ليبيا','Africa/Tripoli',32.89,13.19), ('مصر','Africa/Cairo',30.04,31.24),
  ('تونس','Africa/Tunis',36.81,10.18), ('الجزائر','Africa/Algiers',36.75,3.06),
  ('المغرب','Africa/Casablanca',34.02,-6.84), ('موريتانيا','Africa/Nouakchott',18.09,-15.98),
  ('السودان','Africa/Khartoum',15.50,32.56), ('الصومال','Africa/Mogadishu',2.05,45.32),
  ('جيبوتي','Africa/Djibouti',11.59,43.15), ('جزر القمر','Indian/Comoro',-11.70,43.26),
  ('السعودية','Asia/Riyadh',24.71,46.68), ('اليمن','Asia/Aden',15.37,44.19),
  ('عُمان','Asia/Muscat',23.59,58.41), ('الإمارات','Asia/Dubai',24.45,54.38),
  ('قطر','Asia/Qatar',25.29,51.53), ('البحرين','Asia/Bahrain',26.23,50.59),
  ('الكويت','Asia/Kuwait',29.38,47.99), ('العراق','Asia/Baghdad',33.31,44.37),
  ('سوريا','Asia/Damascus',33.51,36.28), ('الأردن','Asia/Amman',31.95,35.93),
  ('لبنان','Asia/Beirut',33.89,35.50), ('فلسطين','Asia/Hebron',31.78,35.23),
];

// ===== الإعدادات =====
class Settings extends ChangeNotifier {
  late SharedPreferences p;
  HijriCal? _cal;
  String get method {
    final m = p.getString('method');
    return methods.containsKey(m) ? m! : 'uq';
  }
  int get country => (p.getInt('country') ?? 0).clamp(0, countries.length - 1).toInt();
  int get offset => (p.getInt('offset$country') ?? 0).clamp(-2, 2).toInt();
  int get theme => (p.getInt('theme') ?? 0).clamp(0, 2).toInt();
  int get tasbih => p.getInt('tasbih') ?? 0;

  HijriCal get cal {
    if (_cal == null || _cal!.method != method || _cal!.offset != offset) {
      _cal = HijriCal(method, offset, (g) {
        final h = HijriCalendar.fromDate(DateTime(g.year, g.month, g.day, 12));
        return HDate(h.hYear, h.hMonth, h.hDay);
      });
    }
    return _cal!;
  }

  Future<void> save(String key, Object value) async {
    final f = value is int ? p.setInt(key, value) : p.setString(key, '$value');
    notifyListeners();
    await f;
  }
}

final settings = Settings();

tz.TZDateTime nowThere() =>
    tz.TZDateTime.now(tz.getLocation(countries[settings.country].$2));
DateTime today() {
  final n = nowThere();
  return DateTime.utc(n.year, n.month, n.day);
}
HDate hijriOf(DateTime g) => settings.cal.of(g);
String hText(HDate h) => '${h.d} ${hMonths[h.m - 1]} ${h.y} هـ';
String gText(DateTime g) => '${g.day} ${gMonths[g.month - 1]} ${g.year} م';
String dayName(DateTime g) => weekDays[g.weekday - 1];
String two(int n) => n.toString().padLeft(2, '0');
String clock(double h) {
  final t = (h * 60).round();
  return '${t ~/ 60}:${two(t % 60)}';
}
String remaining(DateTime g) {
  final n = g.difference(today()).inDays;
  if (n < 0) return 'قبل ${-n} يوماً';
  return n == 0 ? 'اليوم' : n == 1 ? 'غداً' : 'بعد $n يوماً';
}

// ===== الزخرفة =====
class StarPattern extends CustomPainter {
  final Color color;
  const StarPattern(this.color);
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 1;
    const r = 17.0;
    for (var x = 0.0; x < s.width + 56; x += 56) {
      for (var y = 0.0; y < s.height + 56; y += 56) {
        for (final a in [0.0, pi / 4]) {
          c.save();
          c.translate(x, y);
          c.rotate(a);
          c.drawRect(Rect.fromCircle(center: Offset.zero, radius: r), p);
          c.restore();
        }
      }
    }
  }
  @override
  bool shouldRepaint(StarPattern o) => o.color != color;
}

class Ornate extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Ornate({super.key, required this.child, this.onTap});
  @override
  Widget build(BuildContext context) {
    final base = monthColors[hijriOf(today()).m - 1];
    return Container(
      margin: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: gold, width: 1.5),
        gradient: LinearGradient(colors: [base, const Color(0xFF0B1630)],
            begin: Alignment.topRight, end: Alignment.bottomLeft),
        boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26)],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                textAlign: TextAlign.center, child: child),
          ),
        ),
      ),
    );
  }
}

Widget title(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 18, 12, 6),
    child: Text('❁  $t  ❁', textAlign: TextAlign.center,
        style: const TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)));

Widget row(IconData icon, String a, String b) => Row(children: [
      Icon(icon, color: cream),
      const SizedBox(width: 12),
      Expanded(child: Text(a, textAlign: TextAlign.start)),
      Text(b, style: const TextStyle(color: cream)),
    ]);

void showDay(BuildContext c, DateTime g) => showModalBottomSheet(
      context: c,
      builder: (_) => SafeArea(
        child: Ornate(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(dayName(g), style: const TextStyle(fontSize: 26)),
            Text(hText(hijriOf(g)), style: const TextStyle(fontSize: 22, color: cream)),
            Text(gText(g)),
            Text(remaining(g)),
          ]),
        ),
      ),
    );

// ===== التطبيق =====
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  settings.p = await SharedPreferences.getInstance();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
          seedColor: monthColors[hijriOf(today()).m - 1], brightness: b),
      scaffoldBackgroundColor:
          b == Brightness.light ? const Color(0xFFFBF5E8) : const Color(0xFF0A0F1F));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: settings,
        builder: (_, __) => MaterialApp(
          title: 'تاريخ الهجري',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: ThemeMode.values[settings.theme],
          home: const Shell(),
        ),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int tab = 0;
  Timer? timer;

  // تحديث مع بداية كل دقيقة
  void tick() {
    timer?.cancel();
    timer = Timer(Duration(seconds: 60 - DateTime.now().second), () {
      setState(() {});
      tick();
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tick();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      tick();
    } else if (state == AppLifecycleState.paused) {
      timer?.cancel();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: settings,
        builder: (_, __) => Scaffold(
          appBar: AppBar(
              backgroundColor: monthColors[hijriOf(today()).m - 1],
              foregroundColor: cream,
              centerTitle: true,
              title: Text('۞ تاريخ الهجري، ${countries[settings.country].$1} ۞')),
          body: CustomPaint(
            painter: StarPattern(gold.withAlpha(35)),
            child: [HomePage(), CalendarPage(), EventsPage(), MorePage(), SettingsPage()][tab],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.mosque_outlined), label: 'الرئيسية'),
              NavigationDestination(icon: Icon(Icons.calendar_month), label: 'التقويم'),
              NavigationDestination(icon: Icon(Icons.celebration_outlined), label: 'المناسبات'),
              NavigationDestination(icon: Icon(Icons.auto_awesome), label: 'المزيد'),
              NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'الإعدادات'),
            ],
          ),
        ),
      );
}

// ===== السماء =====
class SkyPainter extends CustomPainter {
  final double now, rise, set;
  final int day;
  SkyPainter(this.now, this.rise, this.set, this.day);

  @override
  void paint(Canvas c, Size s) {
    final phase = skyPhase(now, rise, set);
    final colors = switch (phase) {
      SkyPhase.dawn => const [Color(0xFF3B3F78), Color(0xFFF2A07B)],
      SkyPhase.day => const [Color(0xFF1565C0), Color(0xFF64B5F6)],
      SkyPhase.dusk => const [Color(0xFF4A2A6A), Color(0xFFF2703F)],
      SkyPhase.night => const [Color(0xFF060B26), Color(0xFF1D2B5C)],
    };
    final rect = Offset.zero & s;
    c.drawRect(rect, Paint()..shader = LinearGradient(colors: colors,
        begin: Alignment.topCenter, end: Alignment.bottomCenter).createShader(rect));
    final light = Paint()..color = cream;
    if (phase == SkyPhase.night) {
      final r = Random(7);
      for (var i = 0; i < 70; i++) {
        c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height * .7),
            r.nextDouble() * 1.5, Paint()..color = Colors.white70);
      }
      const radius = 28.0;
      final f = (day - 1) / 29.5, k = cos(2 * pi * f), side = f < .5 ? 1.0 : -1.0;
      final pts = [
        for (var i = 0; i <= 40; i++)
          Offset(side * radius * cos(-pi / 2 + pi * i / 40), radius * sin(-pi / 2 + pi * i / 40)),
        for (var i = 0; i <= 40; i++)
          Offset(side * k * radius * cos(pi / 2 - pi * i / 40), radius * sin(pi / 2 - pi * i / 40)),
      ];
      c.drawPath(Path()..addPolygon([for (final p in pts) p + Offset(s.width * .18, 55)], true), light);
    } else if (now >= rise && now <= set) {
      final t = (now - rise) / (set - rise);
      final sun = Offset(s.width * (.9 - .8 * t), s.height * (.8 - .65 * sin(pi * t)));
      c.drawCircle(sun, 36, Paint()..color = Colors.amber.withAlpha(75));
      c.drawCircle(sun, 21, light);
    }
    // ظل مسجد وقباب
    final dark = Paint()..color = const Color(0xDD140C22);
    final w = s.width, h = s.height;
    c.drawRect(Rect.fromLTRB(0, h - 22, w, h), dark);
    c.drawRect(Rect.fromLTRB(w * .12, h - 50, w * .42, h), dark);
    c.drawCircle(Offset(w * .27, h - 50), w * .09, dark);
    for (final x in [.07, .47]) {
      c.drawRect(Rect.fromLTRB(w * x, h - 85, w * x + 9, h), dark);
      c.drawCircle(Offset(w * x + 4.5, h - 87), 7, dark);
    }
  }

  @override
  bool shouldRepaint(SkyPainter o) => true;
}

// ===== الرئيسية =====
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Widget strip(BuildContext c, int dir) => SizedBox(
        height: 140,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: 90,
          itemBuilder: (c, i) {
            final g = addDays(today(), dir * (i + 1)), h = hijriOf(g);
            return SizedBox(
              width: 112,
              child: Ornate(
                onTap: () => showDay(c, g),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(children: [
                    Text(dayName(g)),
                    Text('${h.d}', style: const TextStyle(fontSize: 26, color: cream)),
                    Text(hMonths[h.m - 1]),
                    Text('${g.day} ${gMonths[g.month - 1]}'),
                  ]),
                ),
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final g = today(), h = hijriOf(g), len = settings.cal.monthLength(h.y, h.m);
    final n = nowThere(), now = n.hour + n.minute / 60;
    final spot = countries[settings.country];
    final sun = sunTimes(g, spot.$3, spot.$4, n.timeZoneOffset);
    final (rise, set) = sun ?? (6.0, 18.0);
    final next = upcomingEvents(settings.cal, g).first;
    final left = ((set - now) * 60).round();
    const shadow = TextStyle(color: Colors.white,
        shadows: [Shadow(blurRadius: 6, color: Colors.black87)]);
    return ListView(padding: const EdgeInsets.all(8), children: [
      Container(
        decoration: BoxDecoration(
            border: Border.all(color: gold, width: 3),
            borderRadius: BorderRadius.circular(32)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(29),
          child: CustomPaint(
            painter: SkyPainter(now, rise, set, h.d),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 95),
              child: DefaultTextStyle.merge(
                style: shadow,
                child: Column(children: [
                  Text('${two(n.hour)}:${two(n.minute)}',
                      style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w200)),
                  Text(dayName(g), style: const TextStyle(fontSize: 24)),
                  Text('${h.d} ${hMonths[h.m - 1]} ${h.y} هـ', style: const TextStyle(
                      fontSize: 28, color: cream, fontWeight: FontWeight.bold)),
                  Text(gText(g)),
                  if (now >= set) Text('دخلت ليلة ${hText(hijriOf(addDays(g, 1)))}'),
                ]),
              ),
            ),
          ),
        ),
      ),
      Ornate(
        child: Column(children: [
          Text('اليوم ${h.d} من $len'),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: h.d / len, minHeight: 8,
              color: cream, backgroundColor: Colors.white24),
        ]),
      ),
      if (sun != null)
        Ornate(child: Column(children: [
          row(Icons.wb_sunny, 'الشروق (تقريبي)', clock(rise)),
          row(Icons.wb_twilight, 'الغروب (تقريبي)', clock(set)),
          if (left > 0 && now >= rise)
            row(Icons.timer, h.m == 9 ? 'باقي على الإفطار' : 'باقي على الغروب',
                '${left ~/ 60} س ${left % 60} د'),
        ])),
      Ornate(onTap: () => showDay(context, next.$2),
          child: row(Icons.celebration, next.$1, remaining(next.$2))),
      if (g.weekday == DateTime.friday)
        Ornate(child: row(Icons.menu_book, 'جمعة مباركة', 'سورة الكهف')),
      title('الأيام القادمة'),
      strip(context, 1),
      title('الأيام الماضية'),
      strip(context, -1),
    ]);
  }
}

// ===== التقويم =====
class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarState();
}

class _CalendarState extends State<CalendarPage> {
  late int y = hijriOf(today()).y, m = hijriOf(today()).m;

  void move(int step) {
    final i = y * 12 + m - 1 + step;
    if (i ~/ 12 < firstYear || i ~/ 12 > lastYear) return;
    setState(() {
      y = i ~/ 12;
      m = i % 12 + 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final first = settings.cal.dateOf(HDate(y, m, 1))!;
    final len = settings.cal.monthLength(y, m);
    final last = addDays(first, len - 1), lead = (first.weekday + 1) % 7;
    Widget nav(IconData i, int s) =>
        IconButton(color: cream, icon: Icon(i), onPressed: () => move(s));
    return ListView(padding: const EdgeInsets.all(6), children: [
      Ornate(
        child: Row(children: [
          nav(Icons.keyboard_double_arrow_right, -12),
          nav(Icons.chevron_right, -1),
          Expanded(child: Text('${hMonths[m - 1]}\n$y هـ',
              style: const TextStyle(fontSize: 20, color: cream))),
          nav(Icons.chevron_left, 1),
          nav(Icons.keyboard_double_arrow_left, 12),
        ]),
      ),
      Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
        for (var i = 0; i < 12; i++)
          ChoiceChip(label: Text(hMonths[i]), selected: m == i + 1,
              onSelected: (_) => setState(() => m = i + 1)),
      ]),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        childAspectRatio: .75,
        children: [
          for (final d in ['سبت','أحد','اثنين','ثلاثاء','أربعاء','خميس','جمعة'])
            Center(child: FittedBox(child: Text(d,
                style: const TextStyle(color: gold, fontWeight: FontWeight.bold)))),
          for (var i = 0; i < lead; i++) const SizedBox(),
          for (var d = 1; d <= len; d++) cell(context, addDays(first, d - 1), HDate(y, m, d)),
        ],
      ),
      Ornate(child: Column(children: [
        Text('أول الشهر: ${dayName(first)} ${gText(first)}'),
        Text('آخر الشهر: ${dayName(last)} ${gText(last)}'),
      ])),
    ]);
  }

  Widget cell(BuildContext context, DateTime g, HDate h) {
    final now = g == today();
    return InkWell(
      onTap: () => showDay(context, g),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: now ? gold : isWhite(h) ? gold.withAlpha(70) : null,
          border: Border.all(color: gold.withAlpha(120)),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('${h.d}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold,
              color: now ? Colors.black : null)),
          Text('${g.day}/${g.month}',
              style: TextStyle(fontSize: 10, color: now ? Colors.black : null)),
        ]),
      ),
    );
  }
}

// ===== المناسبات =====
class EventsPage extends StatelessWidget {
  const EventsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(8), children: [
        for (final e in upcomingEvents(settings.cal, today()))
          Ornate(
            onTap: () => showDay(context, e.$2),
            child: Column(children: [
              Text('۞ ${e.$1}', style: const TextStyle(fontSize: 20, color: cream)),
              Text('${dayName(e.$2)} ${hText(hijriOf(e.$2))}'),
              Text(gText(e.$2)),
              Text(remaining(e.$2), style: const TextStyle(color: gold)),
            ]),
          ),
        const Padding(padding: EdgeInsets.all(12),
            child: Text('المواعيد حسابية وليست رسمية، وقد تختلف حسب رؤية الهلال.')),
      ]);
}

// ===== المزيد =====
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  Future<void> convert(BuildContext context) async {
    final d = await showDatePicker(context: context, initialDate: DateTime(2000),
        firstDate: DateTime(1940), lastDate: DateTime(2075));
    if (d == null || !context.mounted) return;
    final g = DateTime.utc(d.year, d.month, d.day);
    final age = settings.cal.age(g, today());
    showDialog(context: context, builder: (_) => AlertDialog(
        title: Text(hText(hijriOf(g))),
        content: Text('${dayName(g)} ${gText(g)}'
            '${age == null ? '' : '\nالعمر الهجري: $age سنة'}')));
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(12), children: [
        Ornate(onTap: () => convert(context),
            child: row(Icons.cake, 'حوّل تاريخاً واعرف عمرك الهجري', '❁')),
        title('المسبحة'),
        Center(
          child: SizedBox(
            width: 220,
            child: Ornate(
              onTap: () {
                HapticFeedback.lightImpact();
                settings.save('tasbih', settings.tasbih + 1);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 50),
                child: Text('${settings.tasbih}',
                    style: const TextStyle(fontSize: 56, color: cream)),
              ),
            ),
          ),
        ),
        TextButton(onPressed: () => settings.save('tasbih', 0), child: const Text('تصفير')),
      ]);
}

// ===== الإعدادات =====
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
        title('الدولة'),
        DropdownButton<int>(
          isExpanded: true,
          value: settings.country,
          items: [for (var i = 0; i < countries.length; i++)
            DropdownMenuItem(value: i, child: Text(countries[i].$1))],
          onChanged: (v) => settings.save('country', v!),
        ),
        title('طريقة الحساب'),
        DropdownButton<String>(
          isExpanded: true,
          value: settings.method,
          items: [for (final e in methods.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value))],
          onChanged: (v) => settings.save('method', v!),
        ),
        title('تصحيح الهلال لهذه الدولة'),
        SegmentedButton<int>(
          segments: [for (var i = -2; i <= 2; i++)
            ButtonSegment(value: i, label: Text(i > 0 ? '+$i' : '$i'))],
          selected: {settings.offset},
          onSelectionChanged: (v) => settings.save('offset${settings.country}', v.first),
        ),
        title('المظهر'),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('تلقائي')),
            ButtonSegment(value: 1, label: Text('نهاري')),
            ButtonSegment(value: 2, label: Text('ليلي')),
          ],
          selected: {settings.theme},
          onSelectionChanged: (v) => settings.save('theme', v.first),
        ),
      ]);
}