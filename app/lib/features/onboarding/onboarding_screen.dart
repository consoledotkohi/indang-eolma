import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';

/// 최초 실행 가이드 — 3장을 옆으로 넘기며 보는 온보딩.
///
/// 첫 장은 차수별 인원, 둘째는 메모 복붙·영수증 검수, 셋째는 해외 환율·카톡 공유다.
/// 상단 `건너뛰기`, 페이지 도트, 하단 `다음` / 마지막 장 `인당얼마 시작하기` CTA로
/// 구성하고, 마지막에 무엇을 할지는 [onDone]이 정한다(첫 실행이면 홈으로,
/// 설정에서 다시 볼 때는 화면을 닫는다).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.onDone});

  /// `건너뛰기`·마지막 장 CTA에서 부른다. 없으면 화면을 닫는다.
  final VoidCallback? onDone;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<_OnboardingPage> _pages = <_OnboardingPage>[
    _OnboardingPage(
      title: '차수별 인원 출입,\n터치 한 번',
      body: '2차에 빠진 사람은 그 차수에서만 빼면 돼요. 총 지출은 그대로 두고 1인당 정산이 바로 다시 계산됩니다.',
      points: <String>['차수마다 참석자만 고르면 끝', '빠진 사람 몫은 나머지가 나눠 냄'],
      visual: _RoundsVisual(),
    ),
    _OnboardingPage(
      title: '메모 복붙 &\n영수증 검수',
      body: '카톡·메모장에 적어 둔 지출을 그대로 붙여 넣으면 한 줄이 지출 1건으로 바뀝니다. 영수증 사진은 품목만 확인하고 저장해요.',
      points: <String>['여러 줄을 한 번에 붙여넣기', '쓰던 내용은 자동 임시 저장'],
      visual: _MemoVisual(),
    ),
    _OnboardingPage(
      title: '해외 환율 &\n카톡 공유 영수증',
      body: '결제일·정산일·직접 입력 중 하나를 고르면 그 환율로 계산됩니다. 정산 결과는 톱니 영수증 PNG로 카톡에 그대로 붙여요.',
      points: <String>['환율 3모드 · 추정이면 추정 태그', '영수증 PNG 저장 · 정산 문구 복사'],
      visual: _RateVisual(),
    ),
  ];

  final PageController _controller = PageController();
  int _index = 0;

  bool get _isLast => _index >= _pages.length - 1;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_isLast) {
      _done();
      return;
    }
    _controller.nextPage(
      duration: AppTheme.sheetDuration,
      curve: AppTheme.motionCurve,
    );
  }

  /// 가이드를 끝냈다 — 첫 실행이면 홈으로 넘기고, 다시 보기면 화면을 닫는다.
  void _done() {
    final VoidCallback? onDone = widget.onDone;
    if (onDone != null) {
      onDone();
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('onboarding-screen'),
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            SizedBox(
              height: 44,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: TextButton(
                    key: const Key('onboarding-skip'),
                    onPressed: _done,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textTertiary,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    child: Text(
                      '건너뛰기',
                      style: AppTypography.label.copyWith(
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _pages.length,
                onPageChanged: (int index) {
                  setState(() => _index = index);
                },
                itemBuilder: (BuildContext context, int index) {
                  return _PageBody(page: _pages[index], index: index);
                },
              ),
            ),
            _PageDots(count: _pages.length, index: _index),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: SizedBox(
                height: 54,
                width: double.infinity,
                child: FilledButton(
                  key: Key(_isLast ? 'onboarding-start' : 'onboarding-next'),
                  onPressed: _next,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: Text(
                    _isLast ? '인당얼마 시작하기' : '다음',
                    style: AppTypography.button,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 한 장의 내용 — 그림 영역 + 제목 + 설명 + 짧은 특징 두 줄.
class _PageBody extends StatelessWidget {
  const _PageBody({required this.page, required this.index});

  final _OnboardingPage page;
  final int index;

  @override
  Widget build(BuildContext context) {
    // 내용이 짧은 장은 위아래 빈 공간에 그대로 두지 않고 화면 가운데에 둔다.
    // 화면이 짧아 내용이 넘치면 그때만 스크롤된다.
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double minHeight = constraints.maxHeight > 12
            ? constraints.maxHeight - 12
            : 0;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${index + 1} / 3',
                  key: Key('onboarding-step-$index'),
                  style: AppTypography.captionSm.copyWith(
                    color: AppColors.textTertiary,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 14),
                page.visual,
                const SizedBox(height: 28),
                Text(
                  page.title,
                  key: Key('onboarding-title-$index'),
                  style: AppTypography.titleLg.copyWith(
                    fontSize: 23,
                    height: 1.34,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  page.body,
                  style: AppTypography.body.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.62,
                  ),
                ),
                const SizedBox(height: 16),
                for (final String point in page.points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 7),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            point,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.textSecondary,
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 페이지 도트 — 지금 장만 폭이 긴 `primary` 알약.
class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < count; i++)
          AnimatedContainer(
            key: Key('onboarding-dot-$i'),
            duration: AppTheme.tapDuration,
            curve: AppTheme.motionCurve,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: i == index ? AppColors.primary : AppColors.border,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
      ],
    );
  }
}

/// 온보딩 한 장의 문구와 그림.
class _OnboardingPage {
  const _OnboardingPage({
    required this.title,
    required this.body,
    required this.points,
    required this.visual,
  });

  final String title;
  final String body;
  final List<String> points;
  final Widget visual;
}

/// 1장 그림 — 차수마다 참석 인원이 달라지는 모습.
class _RoundsVisual extends StatelessWidget {
  const _RoundsVisual();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        children: <Widget>[
          _RoundRow(label: '1차', members: '4명 참석', dropped: false),
          const SizedBox(height: 8),
          _RoundRow(label: '2차', members: '3명 참석', dropped: true),
          const Divider(height: 22, thickness: 1, color: AppColors.divider),
          Row(
            children: <Widget>[
              Text(
                '1인당',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const Spacer(),
              Text(
                '12,000원',
                style: AppTypography.money.copyWith(fontSize: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundRow extends StatelessWidget {
  const _RoundRow({
    required this.label,
    required this.members,
    required this.dropped,
  });

  final String label;
  final String members;
  final bool dropped;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.captionSm.copyWith(
              color: AppColors.primaryDeep,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          members,
          style: AppTypography.bodyStrong.copyWith(
            color: AppColors.textPrimary,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: dropped ? AppColors.chipBg : AppColors.primarySoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            dropped ? '나갔다가 다시 계산' : '전원 참석',
            style: AppTypography.captionSm.copyWith(
              fontSize: 10.5,
              color: dropped ? AppColors.textTertiary : AppColors.primaryDeep,
            ),
          ),
        ),
      ],
    );
  }
}

/// 2장 그림 — 붙여넣은 메모가 지출 줄로 바뀌는 모습.
class _MemoVisual extends StatelessWidget {
  const _MemoVisual();

  static const List<String> _lines = <String>[
    '1차 회식 96,000',
    '2차 노래방 48,000',
    '택시 23,400',
  ];

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '메모 붙여넣기',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '자동 임시 저장',
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.primaryDeep,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (int i = 0; i < _lines.length; i++) ...<Widget>[
            if (i > 0)
              const Divider(height: 16, thickness: 1, color: AppColors.divider),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _lines[i],
                    style: AppTypography.body.copyWith(
                      color: AppColors.textPrimary,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                ),
                Text(
                  '지출 ${i + 1}',
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// 3장 그림 — 브랜드 캐릭터와 해외 환율 배지.
class _RateVisual extends StatelessWidget {
  const _RateVisual();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 92,
            height: 66,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  right: 62,
                  bottom: 46,
                  child: SvgPicture.asset(
                    'assets/icons/spark.svg',
                    width: 16,
                    height: 16,
                  ),
                ),
                Positioned(
                  left: 6,
                  bottom: 0,
                  child: SvgPicture.asset(
                    'assets/icons/coin_character.svg',
                    width: 46,
                    height: 46,
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 0,
                  child: SvgPicture.asset(
                    'assets/icons/receipt_character.svg',
                    width: 42,
                    height: 48,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '결제일 환율',
                  style: AppTypography.captionSm.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '100 CNY = 19,540원',
                  style: AppTypography.bodyStrong.copyWith(
                    color: AppColors.textPrimary,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '확정',
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 10.5,
                          color: AppColors.primaryDeep,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.chipBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '톱니 영수증 PNG',
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 10.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
