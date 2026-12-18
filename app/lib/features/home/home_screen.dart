import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/license/app_licenses.dart';
import '../../core/links/app_links.dart';
import '../../core/models/models.dart';
import '../../core/state/party_controller.dart';
import '../../core/state/party_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_card.dart';
import '../ledger/ledger_screen.dart';
import '../memo_import/memo_import_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../scan_review/receipt_scan_flow.dart';
import '../scan_review/scan_review_screen.dart';
import 'new_party_sheet.dart';
import 'party_summary_card.dart';

/// ① 홈 / 모임 목록 — 시안 `indang-design-1-home.png`.
///
/// 위에서부터 캐치프레이즈 배너 · 진행 중 모임 카드(정산 엔진으로 실시간 총 지출/내 정산)
/// · 완료 목록 · 퀵바 순이고, 우측 아래 `+ 새 모임` FAB이 바텀시트를 연다.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final PartyController controller = PartyScope.of(context);
    final List<Party> inProgress = controller.inProgress;
    final List<Party> settled = controller.settled;
    final bool isEmpty = controller.parties.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            _HomeTopBar(onSettings: () => _showSettings(context)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 120),
                children: <Widget>[
                  const _CatchphraseBanner(),
                  const SizedBox(height: 16),
                  _SectionHeader(
                    title: '진행 중',
                    count: inProgress.length,
                    trailing: '완료 ${settled.length}',
                  ),
                  const SizedBox(height: 10),
                  if (isEmpty)
                    _EmptyParties(
                      onRestoreSamples: () => _restoreSamples(context),
                    )
                  else
                    for (final Party party in inProgress)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: RepaintBoundary(
                          child: PartySummaryCard(
                            key: Key('home-party-card-${party.id}'),
                            party: party,
                            onTap: () => _openParty(context, party),
                          ),
                        ),
                      ),
                  if (settled.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    _SectionHeader(
                      title: '완료',
                      count: settled.length,
                      trailing: '최근 정산순',
                    ),
                    const SizedBox(height: 8),
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: <Widget>[
                          for (int i = 0; i < settled.length; i++)
                            Column(
                              children: <Widget>[
                                if (i > 0)
                                  const Divider(
                                    height: 1,
                                    thickness: 1,
                                    color: AppColors.divider,
                                  ),
                                RepaintBoundary(
                                  child: SettledPartyRow(
                                    key: Key(
                                      'home-settled-row-${settled[i].id}',
                                    ),
                                    party: settled[i],
                                    onTap: () =>
                                        _openParty(context, settled[i]),
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  _QuickBar(
                    onTap: (String label) => _onQuickAction(context, label),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('home-new-party'),
        onPressed: () => _createParty(context),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        extendedPadding: const EdgeInsets.only(
          left: 16,
          right: 20,
          top: 16,
          bottom: 16,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('새 모임', style: AppTypography.button),
      ),
    );
  }

  void _openParty(BuildContext context, Party party) {
    Navigator.of(context).push(LedgerScreen.route(party.id));
  }

  Future<void> _createParty(BuildContext context) async {
    final PartyController controller = PartyScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NewPartyDraft? draft = await NewPartySheet.show(context);
    if (draft == null) {
      return;
    }
    await controller.createParty(
      title: draft.title,
      memberNames: draft.memberNames,
      pooledFundKrw: draft.pooledFundKrw,
      leaderIndex: draft.leaderIndex,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${draft.title} 모임을 만들었어요'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _restoreSamples(BuildContext context) async {
    final PartyController controller = PartyScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await controller.restoreSamples();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('체험용 샘플 데이터를 불러왔어요'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// 퀵바 — `영수증 스캔`은 검수 화면, `메모·문자`는 일괄 추가 화면으로 보내고,
  /// 나머지는 아직 안내만 띄운다.
  Future<void> _onQuickAction(BuildContext context, String label) async {
    if (label == '메모·문자') {
      await _openMemoImport(context);
      return;
    }
    if (label != '영수증 스캔') {
      _comingSoon(context, label);
      return;
    }
    await _scanReceipt(context);
  }

  /// 홈에서 메모 일괄 추가 — 진행 중 모임이 하나면 바로, 여럿이면 고르게 한다.
  ///
  /// 저장은 일괄 추가 화면이 하므로 여기서는 추가된 건수만 스낵바로 알린다.
  Future<void> _openMemoImport(BuildContext context) async {
    final PartyController controller = PartyScope.of(context);
    final List<Party> parties = controller.inProgress;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    if (parties.isEmpty) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('진행 중인 모임이 없어요 · 새 모임을 먼저 만들어 주세요'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final Party? party = parties.length == 1
        ? parties.first
        : await showMemoImportPartyPicker(context, parties);
    if (party == null || !context.mounted) {
      return;
    }

    final int? added = await Navigator.of(context)
        .push(MemoImportScreen.route(party.id));
    if (added == null) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$added건 지출을 추가했어요'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// 홈에서 영수증 스캔 — 진행 중 모임이 하나면 바로, 여럿이면 고르게 한다.
  ///
  /// 고른 모임에 지출이 저장되면 스낵바로 알린다(저장은 검수 화면이 한다).
  /// 사진 선택·전송은 [startReceiptScan]이 맡는다.
  Future<void> _scanReceipt(BuildContext context) async {
    final PartyController controller = PartyScope.of(context);
    final List<Party> parties = controller.inProgress;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    // 한도를 다 썼으면 모임을 고르기 전에 막는다.
    if (showScanQuotaBlocked(context)) {
      return;
    }
    if (parties.isEmpty) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('진행 중인 모임이 없어요 · 새 모임을 먼저 만들어 주세요'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final Party? party = parties.length == 1
        ? parties.first
        : await showScanPartyPicker(context, parties);
    if (party == null || !context.mounted) {
      return;
    }

    final Expense? added = await startReceiptScan(context, party);
    if (added == null) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${added.title} 지출을 추가했어요'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _comingSoon(BuildContext context, String label) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$label은 다음 업데이트에서 붙습니다'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _showSettings(BuildContext context) async {
    final PartyController controller = PartyScope.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE5E8EB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('설정', style: AppTypography.title),
                const SizedBox(height: 8),
                // 최초 실행 가이드를 다시 보고 싶을 때 — 저장된 완료 여부와 상관없이
                // 시트를 닫고 온보딩을 한 번 더 띄운다(끝나면 이 화면으로 돌아온다).
                InkWell(
                  key: const Key('settings-replay-onboarding'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (BuildContext routeContext) =>
                            const OnboardingScreen(),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '사용 가이드 다시 보기',
                                style: AppTypography.bodyStrong,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '3장으로 보는 정산 방법',
                                style: AppTypography.captionSm.copyWith(
                                  color: AppColors.textTertiary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.divider,
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    final bool? confirmed = await showDialog<bool>(
                      context: sheetContext,
                      builder: (BuildContext dialogContext) => AlertDialog(
                        backgroundColor: AppColors.card,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        title: Text(
                          '체험용 샘플 데이터를 불러올까요?',
                          style: AppTypography.title,
                        ),
                        content: Text(
                          '지금 목록이 예시 모임으로 바뀝니다. 지금까지 만든 모임은 사라져요.',
                          style: AppTypography.body.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        actions: <Widget>[
                          TextButton(
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(false),
                            child: const Text('취소'),
                          ),
                          TextButton(
                            key: const Key('settings-restore-confirm'),
                            onPressed: () =>
                                Navigator.of(dialogContext).pop(true),
                            child: const Text('불러오기'),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true) {
                      return;
                    }
                    await controller.restoreSamples();
                    if (sheetContext.mounted) {
                      Navigator.of(sheetContext).pop();
                    }
                    messenger
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text('체험용 샘플 데이터를 불러왔어요'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '체험용 샘플 데이터 불러오기',
                                style: AppTypography.bodyStrong,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '예시 모임을 목록에 불러와요',
                                style: AppTypography.captionSm.copyWith(
                                  color: AppColors.textTertiary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.divider,
                ),
                // 번들 폰트(Pretendard)와 pub 패키지의 라이선스 고지 — 시트를 닫고
                // Flutter 기본 라이선스 화면을 앱 라이트 테마 그대로 띄운다.
                InkWell(
                  key: const Key('settings-open-source-licenses'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    showLicensePage(
                      context: context,
                      applicationName: AppLicenses.appName,
                      applicationVersion: AppLicenses.appVersion,
                      applicationLegalese: AppLicenses.appLegalese,
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '오픈소스 라이선스',
                                style: AppTypography.bodyStrong,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Pretendard 폰트 등 라이선스 고지',
                                style: AppTypography.captionSm.copyWith(
                                  color: AppColors.textTertiary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.divider,
                ),
                // 개인정보처리방침(앱 밖 기본 브라우저로 공개 페이지를 연다).
                InkWell(
                  key: const Key('settings-privacy-policy'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    final bool opened = await AppLinks.openPrivacyPolicy();
                    if (!opened) {
                      messenger
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text(
                              '개인정보처리방침을 열지 못했어요 · consoledotkohi.github.io/indang-eolma/privacy.html',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '개인정보처리방침',
                                style: AppTypography.bodyStrong,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '인당얼마가 정보를 다루는 방법',
                                style: AppTypography.captionSm.copyWith(
                                  color: AppColors.textTertiary,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textTertiary,
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: AppColors.divider,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text('앱 정보', style: AppTypography.bodyStrong),
                      ),
                      Text(
                        '${AppLicenses.appName} ${AppLicenses.appVersion}',
                        style: AppTypography.captionSm.copyWith(
                          color: AppColors.textTertiary,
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

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: <Widget>[
            Text('인당얼마', style: AppTypography.titleLg),
            const Spacer(),
            IconButton(
              onPressed: onSettings,
              tooltip: '설정',
              icon: const Icon(
                Icons.settings_outlined,
                size: 23,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 캐치프레이즈 배너 — 캐릭터 SVG 두 개를 겹쳐 놓은 히어로.
class _CatchphraseBanner extends StatelessWidget {
  const _CatchphraseBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFE9F2FF),
            Color(0xFFF3F8FF),
            Color(0xFFEEF4FF),
          ],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '모임 정산, 한 번에',
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11,
                    letterSpacing: 0.2,
                    color: const Color(0xFF4B7BC7),
                  ),
                ),
                const SizedBox(height: 5),
                Text.rich(
                  TextSpan(
                    children: <InlineSpan>[
                      const TextSpan(text: '차수별 인원부터 '),
                      TextSpan(
                        text: '해외 환율',
                        style: AppTypography.titleSm.copyWith(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.66,
                          color: AppColors.primaryDeep,
                        ),
                      ),
                      const TextSpan(text: '까지'),
                    ],
                  ),
                  style: AppTypography.titleSm.copyWith(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.66,
                    height: 1.32,
                    color: const Color(0xFF123A6E),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '헷갈리지 않는 정산',
                  style: AppTypography.caption.copyWith(
                    color: const Color(0xFF5C7FA8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 98,
            height: 80,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  right: 70,
                  bottom: 58,
                  child: SvgPicture.asset(
                    'assets/icons/spark.svg',
                    width: 18,
                    height: 18,
                  ),
                ),
                Positioned(
                  right: 40,
                  bottom: 4,
                  child: SvgPicture.asset(
                    'assets/icons/coin_character.svg',
                    width: 46,
                    height: 46,
                  ),
                ),
                Positioned(
                  right: 0,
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
        ],
      ),
    );
  }
}

/// 섹션 헤더 — 왼쪽 14/700 제목 + 개수(파랑), 오른쪽 보조 문구.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.trailing,
  });

  final String title;
  final int count;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(
            title,
            style: AppTypography.bodyStrong.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '$count',
            style: AppTypography.bodyStrong.copyWith(color: AppColors.primary),
          ),
          const Spacer(),
          Text(
            trailing,
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyParties extends StatelessWidget {
  const _EmptyParties({required this.onRestoreSamples});

  final VoidCallback onRestoreSamples;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('아직 모임이 없어요', style: AppTypography.titleSm),
          const SizedBox(height: 4),
          Text(
            '아래 + 새 모임으로 정산을 시작하세요',
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: onRestoreSamples,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              foregroundColor: AppColors.primary,
            ),
            child: Text(
              '체험용 샘플 데이터 불러오기',
              style: AppTypography.label.copyWith(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// 하단 퀵바 — Commit 4·5에서 붙을 기능은 안내 스낵바로만 연결한다.
class _QuickBar extends StatelessWidget {
  const _QuickBar({required this.onTap});

  final ValueChanged<String> onTap;

  static const List<(IconData, String, String)> _items =
      <(IconData, String, String)>[
        (Icons.receipt_long_outlined, '영수증 스캔', 'scan'),
        (Icons.edit_note_outlined, '메모·문자', 'memo'),
        (Icons.call_split, '1/N 계산', 'split'),
      ];

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 11),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < _items.length; i++) ...<Widget>[
            if (i > 0)
              Container(width: 1, height: 42, color: AppColors.divider),
            Expanded(
              child: InkWell(
                key: Key('home-quick-${_items[i].$3}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => onTap(_items[i].$2),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    children: <Widget>[
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF5FF),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          _items[i].$1,
                          size: 17,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _items[i].$2,
                        style: AppTypography.captionSm.copyWith(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          letterSpacing: -0.33,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
