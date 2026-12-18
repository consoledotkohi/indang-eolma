import 'package:flutter/services.dart';

import '../../platform/app_platform.dart';
import '../toss/toss_bridge.dart';

/// 글자를 클립보드에 복사한다 — 성공하면 true.
///
/// 토스 미니앱 빌드(`PLATFORM=toss`)에서는 토스 SDK(`Clipboard.setText`)를 먼저 타서
/// 토스 앱의 권한 동의 흐름을 거치게 하고, 못 쓰거나 거부되면 브라우저·앱 기본
/// 클립보드([Clipboard.setData])로 한 번 더 시도한다.
Future<bool> copyTextToClipboard(
  String text, {
  AppPlatform? platform,
  TossBridge? bridge,
}) async {
  final AppPlatform target = platform ?? AppPlatform.fromEnvironment;
  if (target.isToss) {
    try {
      final bool copied = await (bridge ?? createTossBridge()).copyText(text);
      if (copied) {
        return true;
      }
    } on Object {
      // 권한 거부·브리지 오류는 기본 클립보드로 다시 시도한다.
    }
  }
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  } on Object {
    return false;
  }
}

/// 클립보드의 글자를 읽는다 — 없으면 빈 문자열.
///
/// 토스 미니앱 빌드에서는 토스 SDK(`Clipboard.getText`)를 먼저 타고, 못 읽으면 기본
/// 클립보드([Clipboard.getData])로 넘어간다.
Future<String> readTextFromClipboard({
  AppPlatform? platform,
  TossBridge? bridge,
}) async {
  final AppPlatform target = platform ?? AppPlatform.fromEnvironment;
  if (target.isToss) {
    try {
      final String? text = await (bridge ?? createTossBridge()).readText();
      if (text != null) {
        return text;
      }
    } on Object {
      // 권한 거부·브리지 오류는 기본 클립보드로 다시 시도한다.
    }
  }
  try {
    final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text ?? '';
  } on Object {
    return '';
  }
}
