// 调用国内大模型（DeepSeek、通义千问都兼容 OpenAI 的接口格式）；
// 选了「本地大脑」或者没填 API Key 时，交给手机上的 Gemma 4（离线，慢一些）。
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/models.dart';
import '../guard/guard.dart';

class LlmException implements Exception {
  final String message;
  LlmException(this.message);
  @override
  String toString() => message;
}

Map<String, dynamic> parseJsonObject(String text) {
  final a = text.indexOf('{'), b = text.lastIndexOf('}');
  if (a < 0 || b <= a) throw LlmException('AI 返回的内容格式不对，请再试一次');
  final v = jsonDecode(text.substring(a, b + 1));
  if (v is! Map) throw LlmException('AI 返回的内容格式不对，请再试一次');
  return Map<String, dynamic>.from(v);
}

class Llm {
  /// 手机上的本地大脑能不能用来写东西（模型已经下载好）
  static Future<bool> localReady() async {
    if (!Guard.android) return false;
    final s = await Guard.brainStatus();
    final id = '${s['model'] ?? ''}';
    final ms = s['models'] is List ? s['models'] as List : const [];
    return ms.whereType<Map>().any((m) => m['id'] == id && m['downloaded'] == true);
  }

  static Future<Map<String, dynamic>> _local(String system, String user) async {
    try {
      final r = await Guard.brainChat(system, user, maxOut: 3000);
      if (r.isEmpty) throw LlmException('本地大脑没有给出结果，请再试一次');
      return r;
    } on LlmException {
      rethrow;
    } catch (e) {
      throw LlmException('本地大脑：${'$e'.replaceFirst('Exception: ', '')}');
    }
  }

  static Future<Map<String, dynamic>> chatJson(LlmConfig c, String system, String user,
      {Duration timeout = const Duration(seconds: 120)}) async {
    if (c.local) return _local(system, user);
    if (!c.ready) {
      if (await localReady()) return _local(system, user);
      throw LlmException('还没有在「我的 → AI 设置」里填好 API Key，也还没有下载本地大脑');
    }
    final base = c.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final body = {
      'model': c.model.trim(),
      'messages': [
        {'role': 'system', 'content': system},
        {'role': 'user', 'content': user},
      ],
      'temperature': 0.6,
      'response_format': {'type': 'json_object'},
      'stream': false,
    };
    http.Response r;
    try {
      r = await http
          .post(Uri.parse('$base/chat/completions'),
              headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${c.apiKey.trim()}'},
              body: jsonEncode(body))
          .timeout(timeout);
    } on TimeoutException {
      throw LlmException('AI 太久没回应，请检查网络后再试');
    } on SocketException {
      throw LlmException('连不上 AI 服务，请检查网络');
    } on FormatException {
      throw LlmException('接口地址格式不对，请检查 AI 设置');
    }
    final txt = utf8.decode(r.bodyBytes);
    if (r.statusCode == 401) throw LlmException('API Key 不对或已失效（401）');
    if (r.statusCode == 402) throw LlmException('AI 账户余额不足（402）');
    if (r.statusCode == 429) throw LlmException('请求太频繁，稍等一会儿再试（429）');
    if (r.statusCode != 200) {
      throw LlmException('AI 接口出错（${r.statusCode}）：${txt.length > 120 ? txt.substring(0, 120) : txt}');
    }
    try {
      final j = jsonDecode(txt) as Map;
      final content = (((j['choices'] as List).first as Map)['message'] as Map)['content'] as String? ?? '';
      return parseJsonObject(content);
    } on LlmException {
      rethrow;
    } catch (_) {
      throw LlmException('AI 返回的内容看不懂，请再试一次');
    }
  }

  /// 设置页「测试一下」
  static Future<String> test(LlmConfig c) async {
    if (c.local) {
      final j = await _local('你只输出 JSON。', '请输出 JSON：{"ok":true,"say":"用一句中文打个招呼"}');
      return '${j['say'] ?? '本地大脑可以用'}';
    }
    final j = await chatJson(c, '你只输出 JSON。', '请输出 JSON：{"ok":true,"say":"用一句中文打个招呼"}',
        timeout: const Duration(seconds: 40));
    return '${j['say'] ?? '连接成功'}';
  }
}
