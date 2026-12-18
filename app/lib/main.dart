import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/license/app_licenses.dart';
import 'core/scan/receipt_image_picker.dart';
import 'core/scan/receipt_proxy_client.dart';
import 'core/share/settlement_share_scope.dart';
import 'core/share/settlement_sharer.dart';
import 'core/state/party_controller.dart';
import 'core/state/party_scope.dart';
import 'core/state/receipt_image_picker_scope.dart';
import 'core/state/receipt_proxy_scope.dart';
import 'core/state/scan_quota_controller.dart';
import 'core/state/scan_quota_scope.dart';
import 'core/storage/app_prefs.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_gate.dart';
import 'platform/app_services.dart';

/// 앱 진입점 — 저장소는 플랫폼에 맞게 `platform/app_services.dart`가 고른다.
///
/// 저장 폴더(모바일)와 `localStorage`(웹) 중 어느 쪽도 실패로 앱을 막지 않는다:
/// 저장소는 메모리로 물러나고 화면은 그대로 뜬다.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 번들 폰트(Pretendard) 라이선스를 Flutter 라이선스 목록에 더한다.
  AppLicenses.register();
  // 카카오 SDK는 첫 공유 때도 초기화되지만, 버튼을 누른 순간 기다리지 않도록
  // 여기서 미리 깨워 둔다(실패해도 앱 시작을 막지 않는다).
  unawaited(ensureKakaoSdkReady());
  final AppServices services = await createAppServices();
  runApp(
    IndangEolmaApp(controller: services.controller, prefs: services.prefs),
  );
}

/// 인당얼마 — 총무 모임 정산·더치페이.
class IndangEolmaApp extends StatefulWidget {
  const IndangEolmaApp({
    super.key,
    required this.controller,
    required this.prefs,
    this.scanQuota,
    this.imagePicker,
    this.receiptClient,
    this.settlementSharer,
  });

  /// 모임 목록 상태(저장소 포함).
  final PartyController controller;

  /// 앱 설정 — 첫 실행 가이드를 이미 봤는지, 오늘 스캔을 몇 번 썼는지.
  final AppPrefs prefs;

  /// 오늘 남은 스캔 횟수 상태(테스트 주입용). 없으면 [prefs]로 만든다.
  final ScanQuotaController? scanQuota;

  /// 영수증 사진 선택기(테스트 주입용). 없으면 기기 카메라·앨범을 연다.
  final ReceiptImagePicker? imagePicker;

  /// 영수증 프록시 클라이언트(테스트 주입용). 없으면 빌드 환경 변수를 읽는다.
  final ReceiptProxyClient? receiptClient;

  /// 정산 공유 구현(테스트 주입용). 없으면 카카오 SDK 공유를 쓴다.
  final SettlementSharer? settlementSharer;

  @override
  State<IndangEolmaApp> createState() => _IndangEolmaAppState();
}

class _IndangEolmaAppState extends State<IndangEolmaApp> {
  late final ScanQuotaController _scanQuota =
      widget.scanQuota ?? ScanQuotaController(prefs: widget.prefs);

  /// 영수증 사진 선택기 — 주입이 없으면 실제 카메라·앨범을 연다.
  late final ReceiptImagePicker _imagePicker =
      widget.imagePicker ?? PlatformReceiptImagePicker();

  /// 영수증 프록시 클라이언트 — 주입이 없으면 빌드 때 넣은 주소를 쓴다.
  late final ReceiptProxyClient _receiptClient =
      widget.receiptClient ?? ReceiptProxyClient.fromEnvironment();

  @override
  void initState() {
    super.initState();
    // 저장된 오늘 사용량을 한 번 읽어 둔다(날짜가 바뀌었으면 0회).
    _scanQuota.refresh();
  }

  @override
  void dispose() {
    if (widget.scanQuota == null) {
      _scanQuota.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PartyScope(
      controller: widget.controller,
      child: ScanQuotaScope(
        controller: _scanQuota,
        child: ReceiptImagePickerScope(
          picker: _imagePicker,
          child: ReceiptProxyScope(
            client: _receiptClient,
            child: SettlementShareScope(
              sharer: widget.settlementSharer ?? const KakaoSettlementSharer(),
              child: MaterialApp(
                title: '인당얼마',
                debugShowCheckedModeBanner: false,
                // 기획서 v1.1: 라이트 모드 고정. 기기 다크 모드 설정을 따르지 않는다.
                theme: AppTheme.light,
                themeMode: ThemeMode.light,
                home: OnboardingGate(prefs: widget.prefs),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
