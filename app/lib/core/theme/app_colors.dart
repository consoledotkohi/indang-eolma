import 'package:material_ui/material_ui.dart';

/// 인당얼마 색상 토큰.
///
/// 시안(`docs/DESIGN_SYSTEM.md`)에서 확정한 값만 담는다. 라이트 모드 전용이며
/// 다크 모드 토큰은 만들지 않는다(기획서 v1.1 「라이트 모드 고정」).
abstract final class AppColors {
  // 배경 / 표면
  static const Color bg = Color(0xFFF8F9FA);
  static const Color card = Color(0xFFFFFFFF);

  // 주액센트 — 버튼, 링크, 선택된 칩
  static const Color primary = Color(0xFF3182F6);
  static const Color primarySoft = Color(0xFFE8F3FF);
  static const Color primaryDeep = Color(0xFF1B64DA);

  // 주의 — 환율이 추정값일 때만
  static const Color amber = Color(0xFFF59E0B);
  static const Color amberBg = Color(0xFFFFF8E6);

  // 글자
  static const Color textPrimary = Color(0xFF191F28);
  static const Color textSecondary = Color(0xFF4E5968);
  static const Color textTertiary = Color(0xFF8B95A1);

  // 상태 — 정산 완료·받을 돈 / 부족·보낼 돈
  static const Color green = Color(0xFF00C471);
  static const Color red = Color(0xFFF04452);

  // ── 시안 보조 토큰 ──────────────────────────────────────────────
  /// 행 사이 구분선
  static const Color divider = Color(0xFFF2F4F6);

  /// 버튼·인풋 테두리
  static const Color border = Color(0xFFE5E8EB);

  /// 인원 칩 미선택 배경
  static const Color chipBg = Color(0xFFF2F4F6);

  /// 주액센트 연한 테두리 (초안 복구 배너)
  static const Color primaryLine = Color(0xFFCFE4FF);

  /// 주의 문구 테두리
  static const Color amberLine = Color(0xFFFBE3B0);

  /// 주의 문구 글자
  static const Color amberText = Color(0xFF8A6A16);

  /// 정산 완료 글자
  static const Color greenDeep = Color(0xFF0A9B62);

  /// 총무 왕관
  static const Color gold = Color(0xFFFFD24D);

  /// 카카오 공유 버튼 바탕
  static const Color kakaoYellow = Color(0xFFFEE500);

  /// 카카오 공유 버튼 글자
  static const Color kakaoInk = Color(0xFF3B1E1E);
}
