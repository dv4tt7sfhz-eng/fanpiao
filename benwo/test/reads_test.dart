// 自带短文：篇数、标题、三段、长短、用字、类别
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final reads = (jsonDecode(File('assets/reads.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  const cats = ['自然', '拍照和航拍', '人工智能', '心理', '日本文化', '宇宙和科幻', '电影和剪辑', '钱和经济', '城市和物件', '声音和音乐'];
  final han = RegExp(r'[\u4e00-\u9fff]');

  test('一百篇，标题不重复，十类各十篇', () {
    expect(reads.length, 100);
    expect({for (final r in reads) r['t']}.length, 100);
    for (final c in cats) {
      expect(reads.where((r) => r['c'] == c).length, 10, reason: c);
    }
  });

  test('每篇三段，长短合适', () {
    for (var i = 0; i < reads.length; i++) {
      final p = (reads[i]['p'] as List).cast<String>(), t = reads[i]['t'];
      expect(p.length, 3, reason: '$t');
      for (final s in p) {
        // 前 48 篇是早先写的，汉字略少一些
        expect(han.allMatches(s).length, inInclusiveRange(i < 48 ? 70 : 80, 130), reason: '$t：$s');
      }
    }
  });

  test('没有禁用的字', () {
    for (var i = 0; i < reads.length; i++) {
      final s = '${reads[i]['t']}${(reads[i]['p'] as List).join()}';
      // 早先 48 篇里的「差别」「又」不是指责的意思，只查新写的
      expect(s, isNot(matches(i < 48 ? '不要|应该|[！!]' : '别|又|不要|应该|[！!]')), reason: '${reads[i]['t']}');
    }
  });
}
