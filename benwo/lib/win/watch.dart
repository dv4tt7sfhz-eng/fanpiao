// Windows 版的守护：一直看着前台窗口，该出现的时候把换路页整屏盖上去。
// 判断程序在 roads.dart / road_store.dart（和手机上一样），认软件和网站在 sense.dart。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/more_models.dart';
import '../guard/guard.dart' show AppInfo;
import 'cover_pages.dart';
import 'host.dart';
import 'rain.dart';
import 'road_flow.dart';
import 'road_store.dart';
import 'sense.dart';

class _Prefs implements KV {
  final SharedPreferences p;
  /// 自己放的书单独存一个文件：设置文件每写一次都是整个重写，书塞在里面每分钟要写几十 MB
  final File? book;
  _Prefs(this.p, this.book);
  @override
  String? get(String k) {
    final f = book;
    if (k == 'book_text' && f != null && f.existsSync()) {
      try {
        return f.readAsStringSync();
      } catch (_) {}
    }
    return p.getString('win.$k');
  }

  @override
  Future<void> set(String k, String v) async {
    final f = book;
    if (k == 'book_text' && f != null) {
      try {
        f.writeAsStringSync(v, flush: true);
        await p.remove('win.$k');
        return;
      } catch (_) {}
    }
    await p.setString('win.$k', v);
  }
}

const _scroll = {'shortvideo', 'feed', 'video', 'game'};
const _late = {'shopping', 'news'};

class Win {
  Win._();
  static final me = Win._();
  static final nav = GlobalKey<NavigatorState>();

  /// 测试时可以拨这只表
  static DateTime Function() clock = DateTime.now;

  late RoadStore roads;
  late SharedPreferences prefs;
  bool ready = false;
  bool demo = false; // 打包机器上截图用：多记几行，方便查
  Map conf = {};
  VoidCallback? onChange;
  void Function(String route)? onRoute;
  List tips = [], roadTips = [], reads = [];

  Snap snap = const Snap();
  Seen seen = Seen.none;
  int _prevHwnd = 0;
  String _prev = '', _title = '';
  bool _scrolled = false; // 上一眼是不是在刷
  DateTime _last = clock(), _since = clock();
  bool _busy = false, covering = false, _leaving = false;
  Route<void>? _coverRoute;
  String _coverApp = '';
  int _coverHwnd = 0, _grabs = 0;
  final _urls = <String, String>{};
  final _switches = <DateTime>[], _backs = <DateTime>[];
  int _screen = 0, _study = 0; // 连续用了几秒、连续学了几秒
  int _idle = 0, _ticks = 0, _ms = 0;
  Map<String, dynamic> _usage = {}, _apps = {};
  List _events = [];
  final names = <String, String>{}; // 程序文件名 → 名字

  ({String road, String app, DateTime until})? _pass;
  ({String road, String app, DateTime at, DateTime until, int turns, bool study})? _work;
  ({String road, DateTime at, Map<String, int> secs, bool self})? _studyRun;
  String route = '';
  String _remindDone = '';

  /// 出错时写进这个文件，方便发给我看：%APPDATA%\com.benwo\本我\log.txt
  static File? _log;
  Timer? _timer;
  static void log(String s) {
    final f = _log;
    if (f == null) return;
    try {
      if (f.existsSync() && f.lengthSync() > 200 * 1024) f.deleteSync();
      f.writeAsStringSync('${DateTime.now().toIso8601String().substring(0, 19)} $s\n', mode: FileMode.append);
    } catch (_) {}
  }

  Future<void> start({bool demo = false}) async {
    this.demo = demo;
    prefs = await SharedPreferences.getInstance();
    File? book;
    try {
      final dir = (await getApplicationSupportDirectory()).path;
      book = File('$dir\\book.txt');
      _log = File('$dir\\log.txt');
      final old = FlutterError.onError;
      FlutterError.onError = (d) {
        log('界面出错：${d.exceptionAsString()}\n${d.stack.toString().split('\n').take(8).join('\n')}');
        old?.call(d);
      };
      PlatformDispatcher.instance.onError = (e, st) {
        log('出错：$e\n${st.toString().split('\n').take(8).join('\n')}');
        return true;
      };
      log('启动');
    } catch (_) {}
    roads = RoadStore(_Prefs(prefs, book), activity: _activity, label: label, onStart: _self, onTry: () {}, reads: () => reads);
    Map m(String k) {
      try {
        return jsonDecode(prefs.getString('win.$k') ?? '{}') as Map;
      } catch (_) {
        return {};
      }
    }

    _usage = Map<String, dynamic>.from(m('usage'));
    _apps = Map<String, dynamic>.from(m('apps'));
    names.addAll({for (final e in m('names').entries) '${e.key}': '${e.value}'});
    try {
      _events = jsonDecode(prefs.getString('win.events') ?? '[]') as List;
    } catch (_) {}
    try {
      tips = jsonDecode(await rootBundle.loadString('assets/tips.json')) as List;
      roadTips = (jsonDecode(await rootBundle.loadString('assets/road_tips.json')) as Map)['tips'] as List;
      final r = jsonDecode(await rootBundle.loadString('assets/reads.json'));
      reads = r is List ? r : (r as Map).values.whereType<List>().first;
    } catch (_) {}
    if (demo) {
      final t = clock().subtract(const Duration(days: 5)).millisecondsSinceEpoch;
      roads.edit((s) {
        s.started = t;
        for (final r in s.roads.values) {
          r.stage = 1;
        }
      });
    }
    _quiet = DateTime(2000);
    ready = true;
    if (!demo && prefs.getBool('win.autostartAsked') != true) {
      await prefs.setBool('win.autostartAsked', true);
      await WinHost.autostart(true);
    }
    WinHost.ch.setMethodCallHandler((c) async {
      switch (c.method) {
        case 'front':
          _check();
        case 'route':
          route = '${c.arguments}';
          if (covering) {
            // 从托盘或通知点进来的：先把盖着的那页收掉，再去要去的地方
            await _yield();
            await WinHost.show();
          }
          onRoute?.call(route);
        case 'shown':
          onChange?.call();
        case 'close':
          // Alt+F4：专注锁页这些也要能收掉
          final page = RoadFlowPage.current;
          if (page != null && page.widget.cover) {
            page.esc();
          } else {
            await uncover(away: true);
          }
        case 'hidden':
          if (prefs.getBool('win.hiddenTold') != true) {
            await prefs.setBool('win.hiddenTold', true);
            await WinHost.notify('它还在守着', '收在右下角的小图标里。点一下就出来，右键可以退出。');
          }
        case 'save':
          await _save();
        case 'quit':
          await _save();
          await WinHost.quit();
      }
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _check(tick: true));
    unawaited(rain());
  }

  // ---------------- 名字和类别 ----------------

  String label(String app) => knownOf(app)?.label ?? names[app.replaceFirst('exe:', '')] ?? app.replaceFirst('exe:', '').replaceAll('.exe', '');

  String catOf(String app) => knownOf(app)?.cat ?? 'other';

  bool scrolls(Seen s, DateTime now) {
    if (s.app.isEmpty || s.cat == 'study') return false;
    if ((conf['skipApps'] as List? ?? const []).contains(s.app)) return false;
    if ((conf['packages'] as List? ?? const []).contains(s.app)) return true;
    if (_scroll.contains(s.cat)) return true;
    return _late.contains(s.cat) && Roads.asleep(roads.sig(now));
  }

  Activity _activity(DateTime now) {
    _switches.removeWhere((t) => now.difference(t).inMinutes >= 5);
    _backs.removeWhere((t) => now.difference(t).inMinutes >= 30);
    return (screen: _screen ~/ 60, study: _study ~/ 60, switches5: _switches.length, pickups30: _backs.length);
  }

  // ---------------- 每一秒 ----------------

  Future<void> _check({bool tick = false}) async {
    if (_busy || !ready) return;
    _busy = true;
    try {
      await _step(tick);
    } catch (e, st) {
      log('守护出错：$e\n${st.toString().split('\n').take(6).join('\n')}');
    } finally {
      _busy = false;
    }
  }

  Future<void> _step(bool tick) async {
    final s = await WinHost.snap();
    final now = clock();
    snap = s;
    if (tick) {
      _account(now);
      await _quitLock(now);
      // 过了很久的「放行到点」不再问
      if (_pass != null && now.difference(_pass!.until).inMinutes >= 10) _pass = null;
    }
    if (s.hwnd == 0) {
      seen = Seen.none;
      return;
    }

    if (covering) {
      // 盖着的时候，时间不算在下面那个软件上
      seen = const Seen('benwo', '本我', 'tool');
      if (s.own) return;
      final x = _look(s, '');
      if (x.app.isEmpty) return;
      // 你又点回那个窗口，就把它带回来；你去了别的窗口，就让开
      if (s.hwnd == _coverHwnd || scrolls(x, now)) {
        if (_grabs++ < 6) await WinHost.front();
      } else {
        await _yield();
      }
      return;
    }
    if (s.own) {
      seen = const Seen('benwo', '本我', 'tool');
      _prev = 'benwo';
      return;
    }

    var url = '';
    final web = browsers.contains(exeName(s.exe));
    final key = '${s.hwnd}|${s.title}';
    if (web) url = _urls[key] ?? '';
    var x = _look(s, url);
    if (x.ask && url.isEmpty && s.title.isNotEmpty) {
      url = await WinHost.url(s.hwnd);
      if (_urls.length > 200) _urls.clear();
      _urls[key] = url.isEmpty ? '-' : url;
      x = _look(s, url);
      // 读网址可能花一两秒：这中间你已经换了窗口或分页，就不能按刚才那个盖
      final n = await WinHost.snap();
      if (n.hwnd != s.hwnd || n.title != s.title) return;
    }
    // 窗口标题和网址不写进日志
    if (demo && s.title != _title) log('看到 ${exeName(s.exe)} → ${x.app}/${x.cat} 刷=${scrolls(x, now)}');
    if (x.app.isEmpty) {
      // 桌面、任务栏：不记在上一个软件上。最小化以后再点回来，要重新看一次
      seen = Seen.none;
      _scrolled = false;
      return;
    }
    if (x.app.startsWith('exe:')) names.putIfAbsent(exeName(s.exe), () => x.label);

    final off = scrolls(x, now), moved = x.app != _prev;
    // 同一个网站从网课点到了娱乐，也算刚开始刷
    final changed = moved || off && (!_scrolled || web && s.hwnd != _prevHwnd);
    final turned = !changed && s.title != _title; // 同一个网站里换了一条：相当于往下划了一下
    if (moved && _prev.isNotEmpty) _switches.add(now);
    _scrolled = off;
    seen = x;
    _title = s.title;
    _prevHwnd = s.hwnd;
    final was = _prev;
    _prev = x.app;
    if (moved) _left(was, now);

    if (x.cat == 'adult' && conf['adultBlock'] != false) return _adult(s);
    if (await _locked(s, x, now)) return;
    // 选的学习软件可能是个网站（算「刷」的那种），放行着的时候也要记
    if (tick && (!off || roads.isAllowed(x.app, now))) _runStudy(x, s, now);
    if (!off) {
      if (_work?.app == x.app && x.cat == 'study') _work = (road: _work!.road, app: x.app, at: _work!.at, until: _work!.until, turns: 0, study: true);
      return;
    }
    await _gate(s, x, now, changed: changed, turned: turned);
  }

  Seen _look(Snap s, String url) => judge(s.exe, s.title, url: url == '-' ? '' : url, desc: s.desc, extra: {
        for (final p in (conf['packages'] as List? ?? const []))
          if ('$p'.startsWith('exe:')) '$p'.substring(4): '${(conf['labels'] as Map? ?? const {})[p] ?? label('$p')}'
      });

  /// 切走了：「我来做事」没有在刷，就算真的做了事
  void _left(String was, DateTime now) {
    final w = _work;
    if (w != null && w.app == was) {
      _work = null;
      if (w.study || w.turns < 4) roads.workDone(w.app, w.at, false, now);
    }
  }

  Future<void> _gate(Snap s, Seen x, DateTime now, {required bool changed, required bool turned}) async {
    final ms = now.millisecondsSinceEpoch;
    final calm = Roads.calmNow(roads.state, ms) != null;
    // 放行到点：等你换下一条的时候再问，最多多等 3 分钟
    final p = _pass;
    if (p != null && !now.isBefore(p.until)) {
      final late = now.difference(p.until).inMinutes;
      if (calm || (p.app != x.app && late >= 10)) {
        _pass = null;
      } else if (p.app == x.app) {
        if (!turned && late < 3) return;
        _pass = null;
        return cover(roads.worthAsk(p.road, x.app), s, x);
      }
    }
    if (!calm && roads.calmDue(now) && !roads.isAllowed(x.app, now) && (changed || turned || now.second == 0)) return cover(roads.calmAsk(x.app, now), s, x);
    final w = _work;
    if (w != null && w.app == x.app) {
      if (turned) _work = (road: w.road, app: w.app, at: w.at, until: w.until, turns: w.turns + 1, study: w.study);
      if (now.isBefore(w.until) || !turned) return;
      _work = null;
      if (w.turns >= 4 && !w.study) roads.workDone(w.app, w.at, true, now);
      final r = roads.reach(x.app, now);
      if (r != null) return cover(r, s, x);
      return;
    }
    if (roads.isAllowed(x.app, now) || now.isBefore(_quiet)) return;
    if (!changed && _pass?.app == x.app) return;
    // 一直停在上面的只在整分钟看一次（观察期刚结束、安心刷刚过）
    if (!changed && !(now.second == 0 && now.difference(_since).inSeconds > 20)) return;
    _since = now;
    final r = roads.reach(x.app, now, changed: changed);
    if (r != null) await cover(r, s, x);
  }

  // ---------------- 整屏盖上 ----------------

  /// 把一页整屏盖在那个窗口上。页面自己关掉时要叫 [uncover]
  Future<void> _show(Widget page, Snap s, String app, {bool minimize = false}) async {
    final n = nav.currentState;
    if (n == null || covering) return;
    covering = true;
    _coverApp = app;
    _coverHwnd = s.hwnd;
    _grabs = 0;
    final route = PageRouteBuilder<void>(pageBuilder: (_, _, _) => page, transitionDuration: Duration.zero, reverseTransitionDuration: Duration.zero, settings: const RouteSettings(name: 'cover'));
    _coverRoute = route;
    unawaited(n.push(route));
    await WinHost.cover(s.hwnd, minimize: minimize);
    // 画好两帧再露出来
    final b = WidgetsBinding.instance..scheduleFrame();
    await b.endOfFrame.timeout(const Duration(milliseconds: 500), onTimeout: () {});
    b.scheduleFrame();
    await b.endOfFrame.timeout(const Duration(milliseconds: 300), onTimeout: () {});
    await WinHost.reveal();
  }

  Future<void> cover(Reach r, Snap s, Seen x) async {
    log('换路页：${x.app} ${r.road} ${r.mode}');
    _event(x, 'road', r.road);
    await _show(RoadFlowPage(reach: r, label: x.label, cover: true), s, x.app, minimize: x.cat == 'game' && s.full);
  }

  /// 盖着的页关了。
  /// away：把那个窗口收起来。stay：你已经去了别处，只把自己收掉，前面是谁不动。都不是：回到那个窗口。
  Future<void> uncover({bool away = false, bool stay = false, String next = ''}) async {
    if (!covering || _leaving) return;
    _leaving = true;
    try {
      final r = _coverRoute;
      _coverRoute = null;
      if (r != null && r.isActive) nav.currentState?.removeRoute(r);
      await WinHost.uncover(minimize: away ? _coverHwnd : 0, back: away || stay ? 0 : _coverHwnd, stay: stay);
    } finally {
      covering = _leaving = false;
    }
    if (away || stay) _prev = '';
    onChange?.call();
    if (next.isNotEmpty) {
      route = next;
      await WinHost.show();
      onRoute?.call(next);
    }
  }

  /// 你去了别的窗口：不管盖着的是哪一页，都让开
  Future<void> _yield() async {
    final p = RoadFlowPage.current;
    if (p != null && p.widget.cover) {
      await p.away();
    } else {
      await uncover(stay: true);
    }
  }

  /// 专注结束、番茄钟到了休息：让开，再按平时的规矩看那个窗口
  Future<void> lockOver() async {
    await uncover();
    _prev = '';
  }

  void passed(String road) => _pass = (road: road, app: _coverApp, until: clock().add(const Duration(minutes: Roads.PASS_MIN)));
  void working(String road) => _work = (road: road, app: _coverApp, at: clock(), until: clock().add(const Duration(minutes: Roads.WORK_MIN)), turns: 0, study: false);

  Future<void> _adult(Snap s) async {
    _event(seen, 'adult', '');
    await _show(const AdultCover(), s, 'adult', minimize: true);
  }

  // ---------------- 专注、定时锁机 ----------------

  LockSession? get session {
    final m = conf['session'];
    if (m is! Map) return null;
    final s = LockSession.fromJson(m);
    final now = clock().millisecondsSinceEpoch;
    if (now < s.start || now >= s.end || (s.cycle && s.phase(now).resting)) return null;
    return s;
  }

  LockSchedule? scheduleAt(DateTime n) =>
      [for (final m in (conf['schedules'] as List? ?? const []).whereType<Map>()) LockSchedule.fromJson(m)].where((x) => x.activeUntil(n) != null).firstOrNull;

  /// 严格的专注（休息那几分钟也算）和严格的定时锁机里，托盘上不能退出
  bool _strict(DateTime now) {
    final m = conf['session'];
    if (m is Map) {
      final s = LockSession.fromJson(m), ms = now.millisecondsSinceEpoch;
      if (s.strict && ms >= s.start && ms < s.end) return true;
    }
    return [for (final m in (conf['schedules'] as List? ?? const []).whereType<Map>()) LockSchedule.fromJson(m)].any((x) => x.strict && x.activeUntil(now) != null);
  }

  bool? _canQuit;
  Future<void> _quitLock(DateTime now, {bool force = false}) async {
    final can = !_strict(now);
    if (can == _canQuit && !force) return;
    _canQuit = can;
    await WinHost.canQuit(can);
  }

  Future<bool> _locked(Snap s, Seen x, DateTime now) async {
    final a = session, b = a == null ? scheduleAt(now) : null;
    if (a == null && b == null) return false;
    final allow = a?.allow ?? b!.allow;
    if (allow.contains(x.app)) return false;
    final off = scrolls(x, now) || _late.contains(x.cat);
    if (!off || roads.isAllowed('lock:${x.app}', now)) return false;
    _event(x, 'lock', '');
    await _show(LockCover(session: a, schedule: b, label: x.label), s, x.app, minimize: x.cat == 'game' && s.full);
    return true;
  }

  // ---------------- 去学习软件 ----------------

  Future<String> openStudy(Reach r) async {
    final p = r.openStudyApp(clock());
    if (!await launch(p)) return '打不开，换一个试试。';
    _quiet = clock().add(const Duration(seconds: 8)); // 等它打开的这几秒，别的窗口露一下不算
    follow(r);
    return '';
  }
  DateTime _quiet = DateTime(2000);

  /// 去别的软件里做这件事：在同一个软件里用满 2 分钟就记上
  void follow(Reach r) {
    r.settled = true;
    _studyRun = (road: r.road, at: clock(), secs: {}, self: r.mode == 'self');
  }

  /// 每个软件分开数：刚点完时最前面常常是别的窗口（启动画面、桌面后面那个），不能认死第一个
  void _runStudy(Seen x, Snap s, DateTime now) {
    final r = _studyRun;
    if (r == null) return;
    final secs = s.idle < 120 ? r.secs[x.app] = (r.secs[x.app] ?? 0) + 1 : 0;
    if (secs >= 120) {
      _studyRun = null;
      roads.record(r.road, r.self ? Roads.SELF : Roads.NEW, x.app, now);
    } else if (now.difference(r.at).inMinutes >= 15) {
      _studyRun = null;
      if (!r.self) roads.record(r.road, Roads.LEFT, '', now);
    }
  }

  // ---------------- 记用了多久 ----------------

  static String _day(DateTime d) => '${d.year}${'${d.month}'.padLeft(2, '0')}${'${d.day}'.padLeft(2, '0')}';

  void _account(DateTime now) {
    // 电脑睡了一觉：之前「连续用了多久」不算了
    if (now.difference(_last).inMinutes >= 5) {
      _screen = _study = 0;
      _backs.add(now);
    }
    // 定时器会早一点晚一点，按毫秒攒，够一秒再记
    _ms += now.difference(_last).inMilliseconds.clamp(0, 5000);
    _last = now;
    _ticks++;
    final dt = _ms ~/ 1000;
    _ms %= 1000;
    final watching = seen.cat == 'video' || seen.cat == 'shortvideo' || seen.cat == 'study';
    final idle = snap.idle;
    // 离开 5 分钟又回来，算一次「回到电脑」
    if (_idle >= 300 && idle < 5) _backs.add(now);
    _idle = idle;
    final here = idle < 120 || (watching && idle < 3600);
    if (!here || seen.app.isEmpty) {
      if (idle > 300 && !watching) _screen = _study = 0;
    } else {
      _screen += dt;
      _study = seen.cat == 'study' || seen.cat == 'reading' ? _study + dt : (_scroll.contains(seen.cat) ? 0 : _study);
      if (!snap.own) {
        final h = '${_day(now)}${'${now.hour}'.padLeft(2, '0')}';
        final u = _usage.putIfAbsent(h, () => <String, dynamic>{}) as Map;
        u[seen.cat] = (u[seen.cat] ?? 0) + dt;
        final a = _apps.putIfAbsent(_day(now), () => <String, dynamic>{}) as Map;
        a[seen.app] = (a[seen.app] ?? 0) + dt;
      }
    }
    if (_ticks % 30 == 0) {
      roads.tick(now);
      _remind(now);
    }
    if (_ticks % 60 == 0) _save();
  }

  Future<void> _save() async {
    final cut = _day(clock().subtract(const Duration(days: 35)));
    _usage.removeWhere((k, _) => k.substring(0, 8).compareTo(cut) < 0);
    _apps.removeWhere((k, _) => k.compareTo(cut) < 0);
    // 没变就不写（每写一次是整个设置文件重写）
    for (final (k, v) in [('usage', _usage), ('apps', _apps), ('events', _events), ('names', names)]) {
      final j = jsonEncode(v);
      if (prefs.getString('win.$k') != j) await prefs.setString('win.$k', j);
    }
    await roads.flush();
  }

  void _event(Seen x, String kind, String road) {
    _events.add({'t': clock().millisecondsSinceEpoch, 'p': x.app, 'label': x.label, 'kind': kind, 'road': road});
    if (_events.length > 200) _events = _events.sublist(_events.length - 200);
  }

  /// 该复盘、该打卡了
  void _remind(DateTime now) {
    final r = conf['remind'];
    if (r is! Map || covering || session != null) return;
    final hm = '${'${now.hour}'.padLeft(2, '0')}:${'${now.minute}'.padLeft(2, '0')}', today = _day(now);
    void say(String id, String title, String text, String go) {
      if (_remindDone.contains('$today$id;')) return;
      _remindDone += '$today$id;';
      WinHost.notify(title, text, go);
    }

    if ('${r['reviewAt']}' == hm && '${r['reviewDone']}'.isEmpty) say('review', '今天过得怎么样？', '写两句复盘，1 分钟。', 'review');
    for (final h in (r['habits'] as List? ?? const []).whereType<Map>()) {
      if (h['time'] == hm && h['done'] != true) say('h${h['id']}', '${h['name']}', '${h['cue']}'.isEmpty ? '到点了，做最小的那一点。' : '${h['cue']}之后就做。', 'now');
    }
  }

  // ---------------- 声音 ----------------

  String noise = 'off';
  Future<String> rain([String kind = 'rain']) async {
    final d = await getApplicationSupportDirectory();
    final f = File('${d.path}\\$kind.wav');
    if (!f.existsSync() || f.lengthSync() < 1000) {
      final b = await compute(_make, kind);
      await f.writeAsBytes(b, flush: true);
    }
    return f.path;
  }

  Future<void> play(String kind) async {
    noise = kind;
    if (kind == 'off') return WinHost.sound('');
    final p = await rain(kind);
    if (noise == kind) await WinHost.sound(p);
  }

  // ---------------- 装了哪些软件 ----------------

  List<AppInfo>? _list;
  final _links = <String, String>{}; // exe:文件名 → 快捷方式
  Future<List<AppInfo>> apps() async {
    if (_list != null) return _list!;
    final out = <String, AppInfo>{for (final k in knownApps) if (k.cat != 'tool' || k.id == 'ai') k.id: AppInfo(k.id, k.label, k.cat)};
    final known = {for (final k in knownApps) for (final e in k.exe) e: k.id};
    final links = <String>[];
    for (final root in [Platform.environment['APPDATA'], Platform.environment['ProgramData']]) {
      if (root == null) continue;
      final d = Directory('$root\\Microsoft\\Windows\\Start Menu\\Programs');
      try {
        await for (final f in d.list(recursive: true, followLinks: false)) {
          if (f.path.toLowerCase().endsWith('.lnk')) links.add(f.path);
        }
      } catch (_) {}
    }
    final to = await WinHost.resolve(links);
    for (final e in to.entries) {
      final exe = exeName(e.value);
      if (!exe.endsWith('.exe') || browsers.contains(exe) || systemExe.contains(exe)) continue;
      final name = e.key.split('\\').last.replaceAll(RegExp(r'\.lnk$', caseSensitive: false), '');
      if (RegExp('卸载|uninstall|帮助|help|readme|官网|修复|更新|反馈', caseSensitive: false).hasMatch(name)) continue;
      final id = known[exe] ?? 'exe:$exe';
      _links.putIfAbsent(id, () => e.key);
      if (known[exe] == null) {
        names.putIfAbsent(exe, () => name);
        out.putIfAbsent(id, () => AppInfo(id, name, 'other'));
      }
    }
    for (final e in names.entries) {
      if (known[e.key] == null) out.putIfAbsent('exe:${e.key}', () => AppInfo('exe:${e.key}', e.value, 'other'));
    }
    return _list = out.values.toList();
  }

  Future<bool> launch(String app) async {
    await apps();
    final l = _links[app];
    if (l != null) return WinHost.open(l);
    final u = knownOf(app)?.url ?? '';
    return u.isNotEmpty && await WinHost.open(u);
  }

  // ---------------- 界面要的数据（和手机上的原生接口一样） ----------------

  void _self(String road) {
    final n = nav.currentState;
    n?.push(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => RoadFlowPage(reach: roads.self(road), label: ''),
        transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c)));
  }

  Future<dynamic> call(String m, dynamic arg) async {
    if (!ready) return null;
    final now = clock();
    switch (m) {
      case 'status':
        return {'platform': 'windows', 'watching': true, 'autostart': await WinHost.autostart(), 'app': seen.label, 'cat': seen.cat};
      case 'setConfig':
        conf = jsonDecode('$arg') as Map;
        roads.setConfig(conf);
        await _quitLock(now, force: true);
        return null;
      case 'roads':
        return jsonEncode(roads.snapshot(now));
      case 'roadsDo':
        final r = roads.apply(jsonDecode('$arg') as Map, now);
        return r;
      case 'apps':
        return jsonEncode([for (final a in await apps()) {'pkg': a.pkg, 'label': a.label, 'cat': a.category}]);
      case 'data':
        await _save();
        return jsonEncode({'usage': _usage, 'apps': _apps, 'events': _events, 'analyses': [], 'brainLog': [], 'endedLocks': {}});
      case 'usageDaily':
        return jsonEncode(daily(arg is int ? arg : 7, now));
      case 'usagePeaks':
        return jsonEncode(peaks(now));
      case 'takeRoute':
        final r = route;
        route = '';
        return r;
      case 'launch':
        return launch('$arg');
      case 'open':
        if (arg == 'autostart') await WinHost.autostart(true);
        return null;
      case 'autostart':
        return WinHost.autostart(arg == true);
      case 'pickBook':
        final p = await WinHost.pick('txt');
        if (p.isEmpty) return '';
        final f = File(p);
        if (await f.length() > 8 * 1024 * 1024) return '这本书太大了，选 8 MB 以内的。';
        final t = await WinHost.decode(await f.readAsBytes());
        if (t.trim().length < 50) return '这个文件里没有多少字。';
        return roads.apply({'op': 'book', 'title': p.split('\\').last.replaceAll(RegExp(r'\.txt$', caseSensitive: false), ''), 'text': t}, now);
      case 'noise':
        await play('$arg');
        return noise;
      case 'noiseType':
        return noise;
      case 'backupSave':
        final a = arg as Map;
        final d = Directory('${(await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory()).path}\\本我');
        await d.create(recursive: true);
        final f = File('${d.path}\\${a['name']}');
        await f.writeAsString('${a['json']}', flush: true);
        return f.path;
      case 'backupPick':
        final p = await WinHost.pick('json');
        return p.isEmpty ? null : File(p).readAsString();
    }
    return null;
  }

  Map<String, dynamic> daily(int days, DateTime now) => {
        'granted': true,
        'days': [
          for (var i = days - 1; i >= 0; i--)
            () {
              final d = DateTime(now.year, now.month, now.day - i);
              final m = (_apps[_day(d)] as Map? ?? const {});
              final top = m.entries.toList()..sort((a, b) => (b.value as num).compareTo(a.value as num));
              final total = m.values.fold<num>(0, (a, b) => a + (b as num));
              return {
                'date': '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}',
                'total': total ~/ 60,
                'pickups': 0,
                'top': [for (final e in top.take(12)) if ((e.value as num) >= 60) {'pkg': e.key, 'label': label('${e.key}'), 'min': (e.value as num) ~/ 60, 'cat': catOf('${e.key}')}],
              };
            }()
        ],
      };

  Map<String, dynamic> peaks(DateTime now) {
    final by = List.filled(24, 0);
    final days = <String>{};
    for (final e in _usage.entries) {
      if (e.key.startsWith(_day(now))) continue;
      final v = (e.value as Map).entries.where((x) => _scroll.contains(x.key)).fold<num>(0, (a, b) => a + (b.value as num));
      days.add(e.key.substring(0, 8));
      by[int.parse(e.key.substring(8, 10))] += v.toInt();
    }
    final n = days.isEmpty ? 1 : days.length;
    final l = [for (var h = 0; h < 24; h++) if (by[h] ~/ 60 ~/ n > 0) {'h': h, 'min': by[h] ~/ 60 ~/ n}]..sort((a, b) => b['min']!.compareTo(a['min']!));
    return {'granted': true, 'peaks': l.take(5).toList()};
  }
}

Uint8List _make(String kind) => noiseWav(kind);
