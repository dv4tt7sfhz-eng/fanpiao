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

import '../ai/llm.dart';
import '../core/dates.dart' show ymd;
import '../core/models.dart' show LlmConfig;
import '../core/more_models.dart';
import '../guard/guard.dart' show AppInfo, categoryNames;
import 'cover_pages.dart';
import 'heal.dart';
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
const _slides = {'powerpnt.exe', 'wpp.exe', 'wps.exe'};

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
  final _urlMiss = <String, int>{}; // 这个分页读网址落空几次
  final _switches = <DateTime>[], _backs = <DateTime>[];
  int _screen = 0, _study = 0; // 连续用了几秒、连续学了几秒
  int _idle = 0, _ticks = 0, _ms = 0;
  Map<String, dynamic> _usage = {}, _apps = {};
  List _events = [], _analyses = [];
  DateTime? _awaySince, _shellAt; // 盖着的时候：别的窗口从什么时候起在最前面、什么时候经过了任务栏
  bool _analyzing = false;
  int _wipes = 0; // 删过几次记录：删之前发出去的分析回来了也不记
  String _reminded = ''; // 今天提醒过的任务
  String _tray = ''; // 托盘菜单里现在写的「下一件」
  final names = <String, String>{}; // 程序文件名 → 名字

  ({String road, String app, DateTime until})? _pass;
  ({String road, String app, DateTime at, DateTime until, int turns, bool study})? _work;
  ({String road, DateTime at, Map<String, int> secs, bool self})? _studyRun;
  String route = '';
  String _remindDone = '';
  String _bell = ''; // 专注到了哪一段，叫过了没有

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
      _analyses = jsonDecode(prefs.getString('win.analyses') ?? '[]') as List;
    } catch (_) {
      _analyses = [];
    }
    _reminded = prefs.getString('win.reminded') ?? '';
    _bell = prefs.getString('win.bell') ?? '';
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
          await RoadFlowPage.current?.keepNow();
          await _save();
        case 'quit':
          await RoadFlowPage.current?.keepNow();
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
    _switches.removeWhere((t) => now.difference(t).inMinutes.abs() >= 5);
    _backs.removeWhere((t) => now.difference(t).inMinutes.abs() >= 30);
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
      // 时间被往回拨：放行和「我来做事」不能跟着变长
      if (_pass != null && _pass!.until.difference(now).inMinutes > Roads.PASS_MIN) _pass = null;
      if (_work != null && _work!.until.difference(now).inMinutes > Roads.WORK_MIN) _work = null;
    }
    if (s.hwnd == 0) {
      seen = Seen.none;
      return;
    }

    if (covering) {
      // 盖着的时候，时间不算在下面那个软件上
      seen = const Seen('benwo', '本我', 'tool');
      if (s.own) {
        _awaySince = null;
        return;
      }
      final x = _look(s, '');
      // 桌面、任务栏、Alt+Tab 那一层：是你自己在换窗口。文件夹窗口也是 explorer，但算「别的窗口」
      // 任务管理器、系统设置也是真窗口：不让开的话，它们会一直压在下面看不见
      if (x.app.isEmpty && s.cls != 'CabinetWClass' && !const {'taskmgr.exe', 'systemsettings.exe', 'applicationframehost.exe'}.contains(exeName(s.exe))) {
        _shellAt = now;
        return;
      }
      // 另一块屏幕上也点开了刷的：先从这边让开，下一秒去盖那边
      if (s.hwnd != _coverHwnd && scrolls(x, now)) return _yield();
      // 你又点回那个窗口，就把它带回来；你去了别的窗口，就让开
      if (s.hwnd == _coverHwnd) {
        _awaySince = null;
        if (_grabs++ < 6) await WinHost.front();
        return;
      }
      // 微信来电这类弹窗会自己抢到最前面：不是你点过去的，等它占满 2 秒才算走开
      final since = _awaySince ??= now;
      final byYou = _shellAt != null && now.difference(_shellAt!).inSeconds < 3;
      if (byYou || now.difference(since).inMilliseconds >= 2000) await _yield();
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
    // 新标签页不问：你还在打字，地址栏自动补出来的不是你要去的地方
    if (x.ask && url.isEmpty && s.title.isNotEmpty && !RegExp(r'^(新标签页|新建标签页|新标签|新建 ?InPrivate|New [Tt]ab|about:blank)').hasMatch(s.title)) {
      url = await WinHost.url(s.hwnd);
      if (_urls.length > 200 || _urlMiss.length > 200) {
        _urls.clear();
        _urlMiss.clear();
      }
      // 浏览器头一次被读常常什么都不给（它这时才打开辅助功能）：落空 3 次才认了
      if (url.isNotEmpty) {
        _urls[key] = url;
      } else if ((_urlMiss[key] = (_urlMiss[key] ?? 0) + 1) >= 3) {
        _urls[key] = '-';
      }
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
    if (roads.isAllowed(x.app, now) || now.isBefore(_quiet) && _quiet.difference(now).inSeconds <= 8) return;
    if (!changed && _pass?.app == x.app) return;
    // 一直停在上面的只在整分钟看一次（观察期刚结束、安心刷刚过）
    if (!changed && !(now.second == 0 && now.difference(_since).inSeconds.abs() > 20)) return;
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
    _awaySince = _shellAt = null;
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
    if (_ticks % 30 == 0) roads.tick(now);
    bell(now);
    // 10 拍看一次：读网址卡住时会漏拍，30 拍一次可能整分钟都对不上。错开半拍，两个气泡不互相盖掉
    if (_ticks % 10 == 5) _remind(now);
    if (_ticks % 10 == 0) {
      _taskRemind(now);
      unawaited(_trayNext(now));
    }
    if (_ticks % 3600 == 0) unawaited(heal(onlyKeep: true)); // 顺手留一份备份
    if (_ticks % 60 == 0) {
      _save();
      unawaited(analyze(now).catchError((Object e) => log('分析出错：$e')));
    }
  }

  Future<void> _save() async {
    final cut = _day(clock().subtract(const Duration(days: 35)));
    _usage.removeWhere((k, _) => k.substring(0, 8).compareTo(cut) < 0);
    _apps.removeWhere((k, _) => k.compareTo(cut) < 0);
    // 没变就不写（每写一次是整个设置文件重写）
    for (final (k, v) in [('usage', _usage), ('apps', _apps), ('events', _events), ('names', names), ('analyses', _analyses)]) {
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
      if (h['time'] == hm && h['doneOn'] != ymd(now) && (h['days'] is! List || (h['days'] as List).contains(now.weekday))) say('h${h['id']}', '${h['name']}', '${h['cue']}'.isEmpty ? '到点了，做最小的那一点。' : '${h['cue']}之后就做。', 'now');
    }
  }

  /// 专注、见面、救大脑到点了，番茄钟换段了：人在别的窗口就叫一声，本我就在眼前不用叫。和安卓的 Notifier.kt 一样
  void bell([DateTime? at]) {
    final m = conf['session'], now = at ?? clock();
    if (m is! Map) return;
    final s = LockSession.fromJson(m), ms = now.millisecondsSinceEpoch;
    if (ms < s.start || ms - s.end > 15 * 60000) return;
    final over = ms >= s.end, ph = s.cycle && !over ? s.phase(ms) : null;
    if (!over && (ph == null || ph.round == 1 && !ph.resting)) return;
    final key = '${s.start}:${ph == null ? 'end' : '${ph.round}${ph.resting ? 'r' : 'w'}'}';
    if (_bell == key || _showing()) return;
    _bell = key;
    unawaited(prefs.setString('win.bell', key));
    if (snap.own && snap.visible && !covering) return;
    final (title, text) = ph == null
        ? switch (s.kind) {
            'save' => ('好了', '挑一件慢的事。'),
            'meet' => ('见面时间到了', '花 30 秒记下今天聊了什么。'),
            _ => ('专注结束了', '记一下做完了什么，然后起来走一走。'),
          }
        : ph.resting
            ? ('第 ${ph.round}/${s.rounds} 轮完成了', '休息 ${s.rest} 分钟，起来走一走，看看远处。')
            : ('回来专注：第 ${ph.round}/${s.rounds} 轮', s.title.isEmpty ? '继续刚才的事。' : s.title);
    WinHost.notify(title, text, 'focus');
  }

  /// 托盘菜单里的「下一件」。菜单里单个 & 会被吞掉，要写两个
  Future<void> _trayNext(DateTime now) async {
    var t = roads.next(now);
    if (t.runes.length > 24) t = '${String.fromCharCodes(t.runes.take(24))}…';
    t = t.replaceAll('&', '&&').replaceAll(RegExp(r'\s+'), ' ');
    final go = RoadStore.focusRoute(roads.nextOf(now));
    if ('$go $t' == _tray) return;
    _tray = '$go $t';
    await WinHost.next(t, go);
  }

  /// 任务到点提醒一次。睡醒以后只补最近 30 分钟的
  void _taskRemind(DateTime now) {
    if (covering) return;
    final list = roads.today(now);
    if (list == null) return;
    final m = conf['session'], ms = now.millisecondsSinceEpoch;
    var doing = '';
    if (m is Map) {
      final s = LockSession.fromJson(m);
      if (ms >= s.start && ms < s.end) return; // 专注中（休息那几分钟也算）
      if (ms < s.end + 1800000) doing = s.taskId; // 刚专注完的就是它，不再叫
    }
    if (_showing()) return;
    final asleep = Roads.asleep(roads.sig(now)); // 睡觉那段不响；自己定在那时候的照他说的
    final day = _day(now), nowMin = now.hour * 60 + now.minute;
    if (!_reminded.startsWith('$day;')) _reminded = '$day;';
    for (final k in list) {
      // 带着时间：挪到晚一点再做的，到新的时间再叫一次
      final key = '${k.id.isEmpty ? k.t : k.id}@${k.at}';
      if (k.done || k.at.isEmpty || asleep && !k.own || k.id.isNotEmpty && k.id == doing || _reminded.contains(';$key;')) continue;
      final late = nowMin - (int.parse(k.at.substring(0, 2)) * 60 + int.parse(k.at.substring(3)));
      if (late < 0 || late > 30) continue;
      _reminded += '$key;';
      unawaited(prefs.setString('win.reminded', _reminded));
      WinHost.notify('该${k.t}了', k.cue.isNotEmpty ? k.cue : (k.min > 0 ? '${k.min} 分钟就好。' : '现在开始就好。'), RoadStore.focusRoute(k));
      return; // 气泡一次只放得下一个，下一件过几秒再发
    }
  }

  /// 全屏游戏、全屏看课、放 PPT：这时候不弹
  bool _showing() {
    final s = snap;
    if (!s.full || s.own || s.cls == 'Progman' || s.cls == 'WorkerW') return false;
    return _slides.contains(exeName(s.exe)) || (seen.cat != 'tool' && seen.cat != 'chat');
  }

  // ---------------- 每小时分析（和安卓 Analyzer.kt 一样的格式） ----------------

  static const _system = '你是一个温和、懂脑科学的数字健康教练，帮用户把「不舒服就刷手机」换成小小的新习惯。你只输出 JSON。';

  /// 上一个整点小时的汇总发给你填的 AI。只有类别分钟数、三条路次数、目标和今天完成几个
  Future<void> analyze(DateTime now) async {
    final from = DateTime(now.year, now.month, now.day, now.hour - 1);
    final key = '${_day(from)}${'${from.hour}'.padLeft(2, '0')}';
    if (_analyzing || prefs.getString('win.analyzed') == key) return;
    final llm = conf['llm'] is Map ? LlmConfig.fromJson(conf['llm'] as Map) : null;
    if (llm == null || !llm.ready) return;
    final cats = _usage[key] as Map? ?? const {};
    if (cats.values.fold<num>(0, (a, b) => a + (b as num)) < 300) return;
    _analyzing = true;
    final wipes = _wipes;
    try {
      await prefs.setString('win.analyzed', key);
      var good = 0, junk = 0;
      final parts = <String>[];
      for (final e in cats.entries) {
        final c = '${e.key}', min = (e.value as num) ~/ 60;
        if (c == 'adult' || min == 0) continue;
        if (c == 'study' || c == 'reading') good += min;
        if (_scroll.contains(c) || c == 'shopping') junk += min;
        parts.add('${categoryNames[c] ?? '其他'} $min 分钟');
      }
      final ms = now.millisecondsSinceEpoch;
      final three = [
        for (final r in roads.state.roads.values)
          () {
            final w = Roads.week(r, ms);
            return '${Roads.NAMES[r.id]}：自己走 ${w[Roads.SELF]} 次、拦下后走新路 ${w[Roads.NEW]} 次、直接离开 ${w[Roads.LEFT]} 次、进去刷了 ${w[Roads.OLD]} 次';
          }()
      ].join('；');
      final g = conf['goal'] is Map ? conf['goal'] as Map : const {};
      final today = roads.today(now);
      final done = today?.where((k) => k.done).length ?? g['todayDone'] ?? 0, total = today?.length ?? g['todayTotal'] ?? 0;
      final user = '''这是用户过去一小时的电脑使用汇总：
- 各类别：${parts.isEmpty ? '几乎没用电脑' : parts.join('、')}
- 这一周的三条路：$three
- 用户的目标：${g['title'] ?? '未设置'}；今天任务完成 $done/$total
「本我」帮用户把「不舒服就刷手机」换成三个小的新习惯：累了休息、无聊了读一页、躲事了先写 2 分钟。请判断这一小时的状态，给一句建议。只说可以做什么，不说「别」「不要」，不批评人。
只输出 JSON：{"summary":"一句话总结这一小时（不超过40字）","risk":0到100的整数,"advice":"一句温和、具体的建议（不超过40字）"}''';
      String cut(Object? v) => String.fromCharCodes('${v ?? ''}'.runes.take(80));
      Map<String, dynamic> res;
      try {
        final j = await Llm.chatJson(llm, _system, user);
        final risk = j['risk'];
        res = {'summary': cut(j['summary']), 'risk': (risk is num ? risk.toInt() : 50).clamp(0, 100), 'advice': cut(j['advice'])};
      } catch (_) {
        res = {
          'summary': '这一小时：学习和阅读 $good 分钟，刷了 $junk 分钟。',
          'risk': (junk * 2).clamp(0, 100),
          'advice': junk >= 30 ? '起来走一走，喝口水，再决定接下来做什么。' : (junk >= 15 ? '想伸手的时候，先呼一口气。' : '挺平稳，照这样就好。'),
          'note': 'AI 没连上，这次按规则判断',
        };
      }
      if (wipes != _wipes) return;
      _analyses.add({...res, 'good': good, 'junk': junk, 't': clock().millisecondsSinceEpoch});
      if (_analyses.length > 72) _analyses = _analyses.sublist(_analyses.length - 72);
      await _save();
    } finally {
      _analyzing = false;
    }
  }

  /// 「删除全部记录」：电脑上记的用时和分析也清掉。设置、锁机、名单不动
  Future<void> _wipe() async {
    _wipes++;
    _usage.clear();
    _apps.clear();
    _events = [];
    _analyses = [];
    names.clear();
    _urls.clear();
    _urlMiss.clear();
    _list = null;
    _switches.clear();
    _backs.clear();
    _screen = _study = 0;
    // 日志里有什么时候打开了什么
    try {
      final f = _log;
      if (f != null && f.existsSync()) f.deleteSync();
    } catch (_) {}
    await _save();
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
        await _trayNext(now);
        return null;
      case 'roads':
        return jsonEncode(roads.snapshot(now));
      case 'roadsDo':
        final op = jsonDecode('$arg') as Map;
        // 救大脑：刚才放行的先收回来
        if (op['op'] == 'stopPass') {
          _pass = null;
          _work = null;
          roads.stopAllow();
          return '';
        }
        final r = roads.apply(op, now);
        if (op['op'] == 'clear') await _wipe();
        return r;
      case 'apps':
        return jsonEncode([for (final a in await apps()) {'pkg': a.pkg, 'label': a.label, 'cat': a.category}]);
      case 'data':
        await _save();
        return jsonEncode({'usage': _usage, 'apps': _apps, 'events': _events, 'analyses': _analyses, 'brainLog': [], 'endedLocks': {}});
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
