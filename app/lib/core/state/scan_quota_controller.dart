import 'package:material_ui/material_ui.dart';

import '../scan/scan_quota.dart';
import '../storage/app_prefs.dart';

/// 오늘 남은 영수증 스캔 횟수를 들고 있는 상태.
///
/// 배지(지출 추가 시트·검수 화면)가 이 값을 그리고, 스캔할 때마다 한 번씩 줄어든다.
/// 프록시가 응답하면 그 응답의 `rateLimit`이 기준이 되고(서버가 센 값), 응답이 없으면
/// 앱이 로컬에서 센 값을 쓴다. 저장은 [AppPrefs]가 맡아 날짜가 바뀌면 0회로 돌아간다.
class ScanQuotaController extends ChangeNotifier {
  ScanQuotaController({required this.prefs});

  /// 설정 저장소 — 오늘 사용량을 날짜와 함께 남긴다.
  final AppPrefs prefs;

  ScanQuota _quota = const ScanQuota();

  /// 오늘 남은 횟수.
  ///
  /// 처음 값을 읽기 전에도 [ScanQuota]를 돌려주도록 기본값(0/10)을 들고 시작하고,
  /// 앱이 뜰 때 [refresh]로 저장된 값을 읽는다.
  ScanQuota get quota => _quota;

  /// 저장된 값을 다시 읽는다 — 날짜가 바뀌었으면 0회가 된다.
  ///
  /// 부르는 쪽이 곧바로 다시 그리므로 여기서는 알리지 않는다(빌드 중 호출해도 안전).
  void refresh() {
    _quota = prefs.scanQuota;
  }

  /// 스캔 한 번을 로컬에서 셌다 — 프록시 응답이 오면 [syncFromServer]가 값을 덮어쓴다.
  Future<void> recordScan() => _save(_quota.usedOnce());

  /// 프록시가 알려 준 한도로 맞춘다 — 성공 응답과 429 응답 모두 `rateLimit`을 담고 있다.
  Future<void> syncFromServer({required int limit, required int remaining}) =>
      _save(ScanQuota.synced(limit: limit, remaining: remaining));

  Future<void> _save(ScanQuota next) async {
    if (next != _quota) {
      _quota = next;
      notifyListeners();
    }
    await prefs.setScanQuota(next);
  }
}
