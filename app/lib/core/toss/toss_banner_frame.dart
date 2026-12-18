import 'package:material_ui/material_ui.dart';

import 'toss_banner_controller.dart';

/// 토스 미니앱 빌드에서만 화면 맨 아래에 배너 광고 자리(88px + 안전영역)를 잡는 틀.
///
/// - 토스 빌드가 아니면([TossBannerController.enabled] false) [child]를 그대로 돌려준다 —
///   일반 웹 데모(`gh-pages`)·앱 빌드에는 광고 여백도 위젯도 없다.
/// - 토스 빌드에서는 [MaterialApp.builder] 안쪽 앱을 아래 자리만큼 줄여, 홈 FAB·스낵바·
///   원장/정산 하단 버튼이 배너 위에서 끝나게 한다. 아래 안전영역은 배너가 차지하므로
///   안쪽 앱의 bottom SafeArea 여백은 0으로 넘긴다(여백을 두 번 먹지 않게).
/// - 실제 배너는 JS 브리지가 붙인 DOM 컨테이너(`position: fixed; bottom: 0`)가 이 자리
///   위에 덮는다. Flutter는 자리 배경만 그려 둔다.
class TossBannerFrame extends StatefulWidget {
  const TossBannerFrame({
    super.key,
    required this.controller,
    required this.child,
  });

  /// 배너 슬롯 상태.
  final TossBannerController controller;

  /// 안쪽 앱(내비게이터 이하 전체).
  final Widget child;

  @override
  State<TossBannerFrame> createState() => _TossBannerFrameState();
}

class _TossBannerFrameState extends State<TossBannerFrame> {
  bool _attachScheduled = false;
  double? _reportedInset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final TossBannerController controller = widget.controller;
    if (!controller.enabled) {
      return;
    }
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    if (!_attachScheduled) {
      _attachScheduled = true;
      _reportedInset = bottomInset;
      // 첫 프레임 뒤에 붙여, Flutter 화면 표시가 광고 초기화를 기다리지 않게 한다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.controller.attach(bottomInset);
        }
      });
      return;
    }
    if (_reportedInset != bottomInset) {
      _reportedInset = bottomInset;
      controller.updateBottomInset(bottomInset);
    }
  }

  @override
  void dispose() {
    widget.controller.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TossBannerController controller = widget.controller;
    if (!controller.enabled) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final MediaQueryData media = MediaQuery.of(context);
        final double bottomInset = media.viewPadding.bottom;
        // 자판이 올라와 있으면 배너는 자판 뒤로 가려지므로 자리를 접는다.
        final bool showSlot =
            controller.reservesSlot && media.viewInsets.bottom == 0;
        if (!showSlot) {
          return child ?? const SizedBox.shrink();
        }
        final MediaQueryData inner = media.copyWith(
          padding: media.padding.copyWith(bottom: 0),
          viewPadding: media.viewPadding.copyWith(bottom: 0),
        );
        return Column(
          children: <Widget>[
            Expanded(
              child: MediaQuery(
                data: inner,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            // 예약 영역 — 위 88px가 광고, 아래 bottomInset은 홈 인디케이터 안전영역.
            // JS 브리지의 DOM 배너 컨테이너가 이 높이와 정확히 겹친다.
            SizedBox(
              key: const Key('toss-banner-slot'),
              width: double.infinity,
              height: TossBannerConfig.bannerHeight + bottomInset,
              child: Column(
                children: <Widget>[
                  Container(
                    height: TossBannerConfig.bannerHeight,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(top: BorderSide(color: Color(0xFFE5E8EB))),
                    ),
                  ),
                  Container(height: bottomInset, color: Colors.white),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
