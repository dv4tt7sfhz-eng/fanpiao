import 'package:benwo/guard/guard.dart';
import 'package:benwo/guard/voice.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const ch = MethodChannel('benwo/voice');
const ev = EventChannel('benwo/voice/events');

void main() {
  final calls = <String>[];
  final heard = <String>[], ends = <String>[];
  final levels = <double>[];
  MockStreamHandlerEventSink? sink;
  var able = 'device', reply = '';

  // 假原生要在测试里面装，装在 setUp 里的话回话不走测试的假时间
  void fake() {
    Guard.testPlatform = 'android';
    calls.clear();
    heard.clear();
    ends.clear();
    levels.clear();
    able = 'device';
    reply = '';
    final m = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    m.setMockMethodCallHandler(ch, (c) async {
      calls.add(c.method);
      if (c.method == 'able') return able;
      if (c.method == 'start') return reply;
      return null;
    });
    m.setMockStreamHandler(ev, MockStreamHandler.inline(onListen: (_, s) {
      sink = s;
    }));
  }

  void check(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (t) {
        fake();
        return body(t);
      });

  tearDown(() async {
    await Voice.cancel();
    Guard.testPlatform = null;
  });

  Future<String> start({bool online = false}) => Voice.start(online: online, onText: heard.add, onLevel: levels.add, onEnd: ends.add);

  Future<void> send(WidgetTester t, Map<String, Object> e) async {
    sink!.success(e);
    await t.pump();
  }

  check('Windows 上认不了，也不碰原生', (t) async {
    Guard.testPlatform = 'win';
    expect(await Voice.able(), 'none');
    expect(await start(), 'none');
    await Voice.stop();
    expect(calls, isEmpty);
  });

  check('没有原生部分时是 none', (t) async {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(ch, (_) async => throw MissingPluginException());
    expect(await Voice.able(), 'none');
    expect(await start(), 'none');
    expect(Voice.listening, false);
  });

  check('只能联网认：先问用户，同意了才开始', (t) async {
    able = 'online';
    expect(await start(), 'online');
    expect(calls, isNot(contains('start')));
    expect(Voice.listening, false);
    expect(await start(online: true), '');
    expect(Voice.listening, true);
  });

  check('没给权限', (t) async {
    reply = 'denied';
    expect(await start(), 'denied');
    expect(Voice.listening, false);
    expect(ends, isEmpty);
  });

  check('字、音量、结束只回一次', (t) async {
    expect(await start(), '');
    await send(t, {'kind': 'text', 'text': '今天'});
    await send(t, {'kind': 'level', 'level': 1.4});
    await send(t, {'kind': 'end', 'text': '今天很累'});
    expect(heard, ['今天']);
    expect(levels, [1.0]);
    expect(ends, ['今天很累']);
    expect(Voice.listening, false);
  });

  check('出错时用已经听到的字，没有就是空的', (t) async {
    await start();
    await send(t, {'kind': 'text', 'text': '想睡'});
    await send(t, {'kind': 'error', 'code': '7'});
    await start();
    await send(t, {'kind': 'error', 'code': 'online'});
    expect(ends, ['想睡', '']);
  });

  check('停下后原生不回话，3 秒后自己收尾', (t) async {
    await start();
    await send(t, {'kind': 'text', 'text': '好'});
    await Voice.stop();
    await t.pump(const Duration(seconds: 2));
    expect(ends, isEmpty);
    await t.pump(const Duration(seconds: 2));
    expect(ends, ['好']);
    expect(calls.sublist(calls.length - 2), ['stop', 'cancel']);
  });

  check('还没开始好就点了停：开始以后马上停', (t) async {
    final f = start();
    await Voice.stop();
    expect(await f, '');
    expect(calls, contains('stop'));
    await send(t, {'kind': 'end', 'text': ''});
    expect(ends, ['']);
  });

  check('不要了就不回调', (t) async {
    await start();
    await Voice.cancel();
    await t.pump(const Duration(seconds: 4));
    expect(Voice.listening, false);
    expect(ends, isEmpty);
    expect(calls.last, 'cancel');
  });
}
