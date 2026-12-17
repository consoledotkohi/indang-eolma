import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/scan/receipt_proxy_client.dart';
import '../../core/scan/receipt_scan_result.dart';
import '../../core/scan/scan_draft.dart';
import '../../core/scan/scan_presets.dart';
import '../../core/scan/scan_quota.dart';
import '../../core/state/party_controller.dart';
import '../../core/state/party_scope.dart';
import '../../core/state/receipt_proxy_scope.dart';
import '../../core/state/scan_quota_controller.dart';
import '../../core/state/scan_quota_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/expense_utils.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/draft_restore_banner.dart';
import '../../core/widgets/scan_quota_badge.dart';
import 'scan_review_sheets.dart';
import 'scan_review_widgets.dart';

/// ③-b 영수증 스캔 검수 — 시안 `indang-design-3-scan-review.png`.
///
/// 프록시가 읽은 영수증을 **저장 전에** 사람이 확인하는 화면이다.
/// - 위: 영수증 미리보기(가게명·품목 수·전송 배지)
/// - 필수 안내 배너(인식 결과는 틀릴 수 있다)
/// - 품목 목록: 이름·수량·금액 인라인 수정, 품목별 참여자, 추가·삭제
/// - 합계·환율·1인 금액, 결제자·차수·참여
/// - 아래: `취소` / `확인 · 이 내역 추가`(누르면 2단계 확인 시트 → 저장)
///
/// 확정하면 [PartyController.addExpense]로 그 모임에 [Expense]와 [ExpenseItem]을
/// 저장하고 화면을 닫는다. 저장 전에는 아무것도 바뀌지 않는다.
///
/// 고친 내용은 250ms 쉬는 순간과 화면을 닫는 순간에 그 모임의 검수 초안으로
/// 저장된다(`DraftRepository`). 새 사진 없이 다시 들어오면(프리셋·이어쓰기) 초안을
/// 되살리고 상단에 안내 배너를 띄우며, 저장을 마치면 초안을 지운다.
class ScanReviewScreen extends StatefulWidget {
  const ScanReviewScreen({
    super.key,
    required this.partyId,
    this.result,
    this.imageBytes,
    this.mimeType,
    this.client,
  });

  /// 지출을 붙일 모임 id.
  final String partyId;

  /// 이미 받아 둔 인식 결과. 없으면 [imageBytes]로 스캔하거나 프리셋을 쓴다.
  final ReceiptScanResult? result;

  /// 스캔할 영수증 사진. EXIF는 화면이 프록시로 보내기 전에 지운다.
  final Uint8List? imageBytes;

  /// [imageBytes]의 실제 형식(`image/jpeg` · `image/png` · `image/webp`).
  /// 없으면 JPEG로 본다(카메라·앨범 사진은 플러그인이 JPEG로 다시 저장한다).
  final String? mimeType;

  /// 프록시 클라이언트(테스트 주입용). 없으면 환경 설정을 읽는다.
  final ReceiptProxyClient? client;

  /// 검수 화면 라우트 — 저장하면 그 [Expense]를 결과로 돌려준다.
  static Route<Expense> route(
    String partyId, {
    ReceiptScanResult? result,
    Uint8List? imageBytes,
    String? mimeType,
    ReceiptProxyClient? client,
  }) {
    return MaterialPageRoute<Expense>(
      builder: (BuildContext context) => ScanReviewScreen(
        partyId: partyId,
        result: result,
        imageBytes: imageBytes,
        mimeType: mimeType,
        client: client,
      ),
    );
  }

  @override
  State<ScanReviewScreen> createState() => _ScanReviewScreenState();
}

class _ScanReviewScreenState extends State<ScanReviewScreen> {
  /// 편집 중인 검수 상태.
  ScanDraft? _draft;

  /// 저장 중 — 두 버튼을 잠근다.
  bool _busy = false;

  /// 품목 이름 입력 — 품목 id로 들고 있어 추가·삭제에도 어긋나지 않는다.
  final Map<String, TextEditingController> _nameControllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _nameFocus = <String, FocusNode>{};
  final Map<String, TextEditingController> _amountControllers =
      <String, TextEditingController>{};
  final Map<String, FocusNode> _amountFocus = <String, FocusNode>{};

  /// 첫 진입에서 인식 결과를 검수 상태로 옮긴다.
  bool _initialized = false;

  /// 프록시가 응답을 기다리는 중인지.
  bool _scanning = false;

  /// 스캔 실패 안내(다시 시도할 수 있다).
  String? _scanError;

  /// 이 화면이 실제로 프록시로 보낸 사진의 형식. 보낸 적이 없으면(샘플) null.
  ///
  /// 상단 배지가 "전송 완료"를 말해도 되는지 가르는 값이다 — 샘플 영수증은
  /// 서버로 아무것도 나가지 않으므로 전송 배지를 띄우지 않는다.
  String? _sentMimeType;

  /// 초안 저장소를 잡을 때 쓴다 — `dispose`에서는 `context`를 다시 볼 수 없다.
  PartyController? _controller;

  /// 오늘 남은 스캔 횟수 상태 — 스캔할 때마다 줄어들고 배지에 보인다.
  ScanQuotaController? _quota;

  /// 저장된 오늘 사용량을 한 번 읽었는지.
  bool _quotaSynced = false;

  /// 디바운스 타이머 — 마지막 수정에서 250ms 쉬면 저장한다.
  Timer? _saveTimer;

  /// 사용자가 검수 값을 한 번이라도 고쳤는지 — 안 고친 화면은 초안으로 남기지 않는다.
  bool _dirty = false;

  /// 저장된 초안을 되살렸는지(상단 배너·새로 시작).
  bool _restoredDraft = false;

  /// 저장을 마치고 닫는 중인지 — 이탈 저장이 방금 지운 초안을 되살리지 않게 한다.
  bool _completed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    final Party? party = PartyScope.maybeOf(context)?.partyById(widget.partyId);
    if (party == null) {
      return;
    }
    _initialized = true;
    _controller = PartyScope.maybeOf(context);
    _quota = ScanQuotaScope.maybeOf(context);
    if (!_quotaSynced) {
      _quotaSynced = true;
      // 날짜가 바뀌었으면 0회로 돌아오게 저장된 값을 다시 읽는다.
      _quota?.refresh();
    }
    // 새 사진·새 인식 결과가 있으면 그 값을 쓴다. 없을 때만(프리셋·이어쓰기)
    // 저장된 초안을 먼저 살펴본다.
    final bool hasNewScan = widget.imageBytes != null || widget.result != null;
    if (!hasNewScan) {
      final ScanDraft? stored = _controller?.scanDraft(widget.partyId);
      if (stored != null) {
        stored.syncMembers(party.memberIds);
        _draft = stored;
        _restoredDraft = true;
        return;
      }
    }
    // 오늘 한도를 다 썼으면 새 스캔은 시작하지 않는다 — 화면이 안내를 띄운다.
    if (_quotaExhausted) {
      return;
    }
    if (widget.result != null) {
      _applyResult(party, widget.result!);
      return;
    }
    final Uint8List? bytes = widget.imageBytes;
    if (bytes == null) {
      // 프록시 주소가 없는 데모 — 샘플 영수증으로 여는 것도 1회로 센다(서버 호출은 없다).
      _countScan();
      _applyResult(party, ScanPresets.demoReceipt());
      return;
    }
    _scanning = true;
    unawaited(_runScan(party, bytes));
  }

  /// 오늘 한도를 다 썼는지.
  bool get _quotaExhausted => _quota?.quota.isExhausted ?? false;

  /// 스캔 한 번을 오늘 사용량에 더한다 — 프록시 응답의 `rateLimit`이 오면 덮어쓴다.
  ///
  /// 첫 진입(`didChangeDependencies`)에서도 부르므로 빌드가 끝난 뒤로 미룬다 —
  /// 스코프가 빌드 중에 다시 그려지지 않게.
  void _countScan() {
    final ScanQuotaController? controller = _quota;
    if (controller == null) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(controller.recordScan()),
    );
  }

  /// 프록시가 알려 준 남은 횟수로 배지를 맞춘다(응답에 없으면 그대로 둔다).
  void _syncQuota(ReceiptRateLimit? limit) {
    final ScanQuotaController? controller = _quota;
    if (controller == null || limit == null) {
      return;
    }
    unawaited(
      controller.syncFromServer(limit: limit.limit, remaining: limit.remaining),
    );
  }

  /// 인식 결과를 검수 상태로 옮긴다 — 첫 진입과 재스캔이 같은 자리를 쓴다.
  void _applyResult(Party party, ReceiptScanResult result) {
    // 샘플(프리셋)은 서버로 나간 사진이 없다. 이미 스캔해 온 결과면 그 사진의 형식을 쓴다.
    if (result.isDemo) {
      _sentMimeType = null;
    } else {
      _sentMimeType ??= widget.mimeType ?? 'image/jpeg';
    }
    final List<String> rounds = orderedRoundLabels(party.expenses);
    _draft = ScanDraft.fromResult(
      result: result,
      party: party,
      roundLabel: '${rounds.length + 1}차',
      excludedLastMemberItemIds: result.isDemo
          ? <String>{
              for (final int index in ScanPresets.demoExcludedLastMemberItems)
                'item-$index',
            }
          : const <String>{},
    );
  }

  /// 사진을 프록시로 보내 품목을 받는다. EXIF 제거는 클라이언트가 한다.
  Future<void> _runScan(Party party, Uint8List bytes) async {
    // 서버도 호출을 받은 순간 세므로 앱도 먼저 한 번 센다 — 응답의 rateLimit이 오면 맞춘다.
    _countScan();
    try {
      final ReceiptScanResult result = await _client.scan(
        jpegBytes: bytes,
        mimeType: widget.mimeType ?? 'image/jpeg',
        currencyHint: party.currency,
      );
      if (!mounted) {
        return;
      }
      _syncQuota(result.rateLimit);
      setState(() {
        _scanning = false;
        _scanError = null;
        _applyResult(party, result);
      });
    } on ReceiptProxyException catch (error) {
      // 한도 초과(429) 응답도 같은 모양으로 남은 횟수를 알려 준다.
      _syncQuota(error.rateLimit);
      if (!mounted) {
        return;
      }
      setState(() {
        _scanning = false;
        _scanError = error.message;
      });
    }
  }

  @override
  void dispose() {
    // 화면을 닫는 순간의 검수 값을 그대로 남긴다(뒤로 가기·취소 모두 여기로 온다).
    _persistNow();
    _saveTimer?.cancel();
    for (final TextEditingController controller in _nameControllers.values) {
      controller.dispose();
    }
    for (final TextEditingController controller in _amountControllers.values) {
      controller.dispose();
    }
    for (final FocusNode node in _nameFocus.values) {
      node.dispose();
    }
    for (final FocusNode node in _amountFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  /// 프록시 클라이언트 — 주입이 없으면 스코프(빌드 환경 변수)에서 읽는다.
  ReceiptProxyClient get _client =>
      widget.client ?? ReceiptProxyScope.of(context);

  /// 검수 값을 고칠 때마다 부른다 — 잠기 저장하고 이탈 저장의 대상으로 표시한다.
  void _touch() {
    _dirty = true;
    _scheduleSave();
  }

  /// 수정이 끝나면 잠기 저장한다 — 타자마다 파일을 쓰지 않게 250ms 디바운스.
  void _scheduleSave() {
    _saveTimer?.cancel();
    if (_completed) {
      return;
    }
    _saveTimer = Timer(const Duration(milliseconds: 250), _persistNow);
  }

  /// 지금 검수 상태를 초안으로 저장한다.
  void _persistNow() {
    _saveTimer?.cancel();
    _saveTimer = null;
    final PartyController? controller = _controller;
    final ScanDraft? draft = _draft;
    if (_completed || !_dirty || controller == null || draft == null) {
      return;
    }
    unawaited(controller.saveScanDraft(widget.partyId, draft));
  }

  /// `새로 시작` — 저장된 초안을 지우고 새 영수증(프리셋) 상태로 돌린다.
  void _clearDraft(Party party) {
    _saveTimer?.cancel();
    _saveTimer = null;
    final PartyController? controller = _controller;
    if (controller != null) {
      unawaited(controller.clearScanDraft(widget.partyId));
    }
    setState(() {
      _restoredDraft = false;
      _dirty = false;
      _scanError = null;
      _applyResult(party, ScanPresets.demoReceipt());
    });
  }

  @override
  Widget build(BuildContext context) {
    final Party? party = PartyScope.maybeOf(context)?.partyById(widget.partyId);
    final ScanDraft? draft = _draft;
    if (party == null) {
      return _MessageScaffold(message: '모임을 찾을 수 없습니다', onBack: _cancel);
    }
    if (_scanning) {
      return _MessageScaffold(
        message: '영수증을 읽는 중',
        onBack: _cancel,
        showProgress: true,
      );
    }
    if (draft == null) {
      final ScanQuota quota = _quota?.quota ?? const ScanQuota();
      if (_scanError == null && quota.isExhausted) {
        return _MessageScaffold(
          message: '오늘 스캔 ${quota.limit}회를 다 썼어요 · 내일 다시 채워져요',
          onBack: _cancel,
        );
      }
      return _MessageScaffold(
        message: _scanError ?? '영수증을 읽지 못했어요',
        onBack: _cancel,
        actions: <Widget>[
          TextButton(
            key: const Key('scan-review-retry'),
            onPressed: () {
              final Uint8List? bytes = widget.imageBytes;
              if (bytes == null) {
                return;
              }
              setState(() {
                _scanning = true;
                _scanError = null;
              });
              unawaited(_runScan(party, bytes));
            },
            child: const Text('다시 시도'),
          ),
          TextButton(
            key: const Key('scan-review-use-demo'),
            onPressed: () =>
                setState(() => _applyResult(party, ScanPresets.demoReceipt())),
            child: const Text('샘플로 보기'),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _ScanTopBar(onBack: _cancel),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                children: <Widget>[
                  if (_restoredDraft) ...<Widget>[
                    DraftRestoreBanner(
                      key: const Key('scan-draft-banner'),
                      message: '작성 중이던 영수증 검수를 불러왔어요',
                      clearKey: const Key('scan-draft-clear'),
                      clearLabel: '새로 시작',
                      onClear: () => _clearDraft(party),
                    ),
                    const SizedBox(height: 11),
                  ],
                  ReceiptPreviewCard(
                    imageBytes: widget.imageBytes,
                    serverSentMimeType: _sentMimeType,
                    storeName: draft.storeName,
                    itemCount: draft.items.length,
                    totalText: formatMoney(draft.total, draft.currency),
                    participantCount: draft.participantCount,
                    onEditStoreName: _editStoreName,
                  ),
                  const SizedBox(height: 10),
                  ScanQuotaLine(
                    key: const Key('scan-review-quota'),
                    quota:
                        ScanQuotaScope.maybeOf(context)?.quota ??
                        const ScanQuota(),
                  ),
                  const ScanNoticeBanner(),
                  const SizedBox(height: 11),
                  _ItemsCard(
                    draft: draft,
                    members: party.members,
                    nameController: _nameController,
                    nameFocus: _nameFocusNode,
                    amountController: _amountController,
                    amountFocus: _amountFocusNode,
                    onNameChanged: (int index, String value) {
                      _draft?.renameItem(index, value);
                      setState(() {});
                      _touch();
                    },
                    onAmountChanged: (int index, String value) {
                      final double parsed =
                          double.tryParse(value.trim().replaceAll(',', '')) ??
                          0;
                      _draft?.setLineAmount(index, parsed);
                      setState(() {});
                      _touch();
                    },
                    onEditItem: (int index) => _editItem(index),
                    onEditParticipants: (int index) =>
                        _editParticipants(party, index),
                    onToggleSplit: (bool itemized) {
                      setState(() => _draft?.setItemized(itemized));
                      _touch();
                    },
                    onAddItem: () => _addItem(),
                  ),
                  ScanTotalCard(
                    total: draft.total,
                    currency: draft.currency,
                    krwTotal: draft.krwTotal,
                    rate: draft.appliedRate,
                    perHeadKrw: draft.perHeadKrw,
                    onPickCurrency: () => _pickCurrency(party),
                  ),
                  ScanMetaCard(
                    payerLabel: _payerLabel(party),
                    roundLabel: draft.roundLabel,
                    participantCount: draft.participantCount,
                    onPickPayer: () => _pickPayer(party),
                    onPickRound: () => _pickRound(party),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: ScanBottomBar(
        showRateNote: !draft.isKrw,
        onCancel: _cancel,
        onConfirm: () => _confirm(party),
        busy: _busy,
      ),
    );
  }

  /// 품목 이름 컨트롤러 — 포커스가 없을 때만 값이 바뀐다(타이핑 중 덮어쓰지 않는다).
  TextEditingController _nameController(ScanDraftItem item) {
    final TextEditingController controller = _nameControllers.putIfAbsent(
      item.id,
      () => TextEditingController(text: item.name),
    );
    if (!(_nameFocus[item.id]?.hasFocus ?? false) &&
        controller.text != item.name) {
      controller.value = TextEditingValue(
        text: item.name,
        selection: TextSelection.collapsed(offset: item.name.length),
      );
    }
    return controller;
  }

  FocusNode _nameFocusNode(ScanDraftItem item) =>
      _nameFocus.putIfAbsent(item.id, () => FocusNode());

  /// 줄 금액 컨트롤러 — 사용자가 친 글자는 포커스가 있을 때 그대로 둔다.
  TextEditingController _amountController(ScanDraftItem item) {
    final String text = formatDecimal(item.lineAmount);
    final TextEditingController controller = _amountControllers.putIfAbsent(
      item.id,
      () => TextEditingController(text: text),
    );
    if (!(_amountFocus[item.id]?.hasFocus ?? false) &&
        controller.text != text) {
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
    return controller;
  }

  FocusNode _amountFocusNode(ScanDraftItem item) =>
      _amountFocus.putIfAbsent(item.id, () => FocusNode());

  /// 결제자 라벨 — `공금` 또는 이름.
  String _payerLabel(Party party) {
    final String? payerId = _draft?.payerMemberId;
    if (payerId == null) {
      return '공금';
    }
    return party.memberById(payerId)?.name ?? '공금';
  }

  Future<void> _editStoreName() async {
    final String? name = await ScanStoreNameDialog.show(
      context,
      _draft?.storeName ?? '',
    );
    if (name == null || name.trim().isEmpty || !mounted) {
      return;
    }
    setState(() => _draft?.storeName = name.trim());
    _touch();
  }

  Future<void> _editItem(int index) async {
    final ScanDraft? draft = _draft;
    if (draft == null || index < 0 || index >= draft.items.length) {
      return;
    }
    final ScanDraftItem item = draft.items[index];
    final ScanItemEdit? edit = await ScanItemSheet.show(
      context,
      item: item,
      currency: draft.currency,
    );
    if (edit == null || !mounted) {
      return;
    }
    setState(() {
      if (edit.deleted) {
        _draft?.removeItem(index);
        return;
      }
      _draft
        ?..renameItem(index, edit.name)
        ..setQuantity(index, edit.quantity)
        ..setUnitAmount(index, edit.unitAmount);
    });
    _touch();
  }

  /// 품목을 하나 더하고 바로 수정 시트를 연다(이름·단가를 적게).
  Future<void> _addItem() async {
    final ScanDraft? draft = _draft;
    if (draft == null) {
      return;
    }
    final ScanDraftItem added = draft.addItem();
    setState(() {});
    _touch();
    final int index = draft.items.indexOf(added);
    if (index >= 0) {
      await _editItem(index);
    }
  }

  Future<void> _editParticipants(Party party, int index) async {
    final ScanDraft? draft = _draft;
    if (draft == null || index < 0 || index >= draft.items.length) {
      return;
    }
    final ScanDraftItem item = draft.items[index];
    final List<String>? picked = await ScanParticipantSheet.show(
      context,
      title: item.name.trim().isEmpty ? '품목' : item.name.trim(),
      members: party.members,
      selected: item.participantIds,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _draft?.setItemParticipants(index, picked.toSet()));
    _touch();
  }

  Future<void> _pickPayer(Party party) async {
    final String? picked = await ScanOptionPicker.show(
      context,
      title: '결제자',
      options: <(String, String)>[
        ('pool', '공금'),
        for (final Member member in party.members) (member.id, member.name),
      ],
      selected: _draft?.payerMemberId ?? 'pool',
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _draft?.payerMemberId = picked == 'pool' ? null : picked;
    });
    _touch();
  }

  Future<void> _pickRound(Party party) async {
    final List<String> rounds = orderedRoundLabels(party.expenses);
    final ScanDraft? draft = _draft;
    final String current = draft?.roundLabel ?? '1차';
    final List<String> options = <String>[
      for (final String round in rounds) round,
      if (!rounds.contains(current)) current,
    ];
    final String? picked = await ScanOptionPicker.show(
      context,
      title: '차수',
      options: <(String, String)>[
        for (final String round in options) (round, round),
      ],
      selected: current,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _draft?.roundLabel = picked);
    _touch();
  }

  Future<void> _pickCurrency(Party party) async {
    const List<(String, String)> options = <(String, String)>[
      (CurrencyCodes.krw, '원 (KRW)'),
      (CurrencyCodes.cny, 'CNY · 중국 위안'),
      (CurrencyCodes.jpy, 'JPY · 일본 엔'),
      (CurrencyCodes.twd, 'TWD · 대만 달러'),
      (CurrencyCodes.usd, 'USD · 미국 달러'),
    ];
    final String? picked = await ScanOptionPicker.show(
      context,
      title: '통화',
      options: options,
      selected: _draft?.currency,
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() => _draft?.setCurrency(picked, party: party));
    _touch();
  }

  void _cancel() {
    Navigator.of(context).maybePop();
  }

  /// `확인 · 이 내역 추가` — 2단계 확인을 거쳐 저장한다.
  Future<void> _confirm(Party party) async {
    final ScanDraft? draft = _draft;
    if (draft == null) {
      return;
    }
    final String? error = draft.validationError;
    if (error != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
        );
      return;
    }

    final bool confirmed = await ScanConfirmSheet.show(
      context,
      draft: draft,
      payerLabel: _payerLabel(party),
    );
    if (!confirmed || !mounted) {
      return;
    }

    final PartyController controller = PartyScope.of(context);
    final Party current = controller.partyById(widget.partyId) ?? party;
    setState(() => _busy = true);
    final Expense expense = draft.toExpense(
      party: current,
      id: 'e-${DateTime.now().microsecondsSinceEpoch}',
    );
    await controller.addExpense(party: current, expense: expense);
    // 저장을 마쳤으면 이 모임의 검수 초안은 필요 없다 — 이탈 저장이 되살리지 않게 먼저 막는다.
    _completed = true;
    _saveTimer?.cancel();
    await controller.clearScanDraft(widget.partyId);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(expense);
  }
}

/// 검수 화면 상단 — 뒤로 · `영수증 확인` · `1 / 2` 단계 배지.
class _ScanTopBar extends StatelessWidget implements PreferredSizeWidget {
  const _ScanTopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: <Widget>[
            IconButton(
              key: const Key('scan-review-back'),
              onPressed: onBack,
              tooltip: '뒤로',
              icon: const Icon(
                Icons.chevron_left,
                size: 24,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 2),
            Text(
              '영수증 확인',
              style: AppTypography.titleSm.copyWith(fontSize: 16.5),
            ),
            const Spacer(),
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              margin: const EdgeInsets.only(right: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.chipBg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '1 / 2',
                key: const Key('scan-review-step'),
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11.5,
                  color: const Color(0xFF6B7684),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 품목 카드 — 머리(세그먼트) + 줄들 + `+ 품목 직접 추가`.
class _ItemsCard extends StatelessWidget {
  const _ItemsCard({
    required this.draft,
    required this.members,
    required this.nameController,
    required this.nameFocus,
    required this.amountController,
    required this.amountFocus,
    required this.onNameChanged,
    required this.onAmountChanged,
    required this.onEditItem,
    required this.onEditParticipants,
    required this.onToggleSplit,
    required this.onAddItem,
  });

  final ScanDraft draft;
  final List<Member> members;
  final TextEditingController Function(ScanDraftItem item) nameController;
  final FocusNode Function(ScanDraftItem item) nameFocus;
  final TextEditingController Function(ScanDraftItem item) amountController;
  final FocusNode Function(ScanDraftItem item) amountFocus;
  final void Function(int index, String value) onNameChanged;
  final void Function(int index, String value) onAmountChanged;
  final ValueChanged<int> onEditItem;
  final ValueChanged<int> onEditParticipants;
  final ValueChanged<bool> onToggleSplit;
  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0D191F28),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          ScanItemsHeader(
            itemCount: draft.items.length,
            itemized: draft.itemized,
            onChanged: onToggleSplit,
          ),
          for (int i = 0; i < draft.items.length; i++) ...<Widget>[
            const Divider(height: 1, thickness: 1, color: AppColors.divider),
            ScanItemRow(
              key: Key('scan-item-row-${draft.items[i].id}'),
              index: i,
              item: draft.items[i],
              members: members,
              currency: draft.currency,
              rate: draft.appliedRate,
              itemized: draft.itemized,
              nameController: nameController(draft.items[i]),
              nameFocus: nameFocus(draft.items[i]),
              amountController: amountController(draft.items[i]),
              amountFocus: amountFocus(draft.items[i]),
              onNameChanged: (String value) => onNameChanged(i, value),
              onAmountChanged: (String value) => onAmountChanged(i, value),
              onEdit: () => onEditItem(i),
              onEditParticipants: () => onEditParticipants(i),
            ),
          ],
          ScanAddItemRow(onTap: onAddItem),
        ],
      ),
    );
  }
}

/// 스캔 중 · 실패 · 모임 없음 안내 화면 — 상단 바는 그대로 두고 본문만 바꾼다.
class _MessageScaffold extends StatelessWidget {
  const _MessageScaffold({
    required this.message,
    required this.onBack,
    this.showProgress = false,
    this.actions = const <Widget>[],
  });

  final String message;
  final VoidCallback onBack;
  final bool showProgress;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _ScanTopBar(onBack: onBack),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (showProgress) ...<Widget>[
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(height: 14),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.body.copyWith(color: AppColors.textTertiary),
            ),
            if (actions.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 다른 화면에서 검수 화면을 연다 — 저장되면 그 [Expense]를 돌려준다.
Future<Expense?> openScanReview(
  BuildContext context,
  Party party, {
  Uint8List? imageBytes,
  String? mimeType,
  ReceiptScanResult? result,
  ReceiptProxyClient? client,
}) {
  return Navigator.of(context).push(
    ScanReviewScreen.route(
      party.id,
      imageBytes: imageBytes,
      mimeType: mimeType,
      result: result,
      client: client,
    ),
  );
}

/// 홈처럼 모임을 아직 고르지 않은 곳에서 쓰는 모임 선택 시트.
Future<Party?> showScanPartyPicker(BuildContext context, List<Party> parties) {
  return showModalBottomSheet<Party>(
    context: context,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext context) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text('어느 모임에 넣을까요?', style: AppTypography.title),
              const SizedBox(height: 4),
              Text(
                '영수증 지출을 붙일 모임을 고르세요',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              for (final Party party in parties)
                InkWell(
                  key: Key('scan-pick-${party.id}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).pop(party),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                party.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodyStrong,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${party.memberCount}명 · 지출 ${party.expenses.length}개',
                                style: AppTypography.captionSm.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textTertiary,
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
            ],
          ),
        ),
      );
    },
  );
}
