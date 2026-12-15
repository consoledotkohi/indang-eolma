import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../scan/scan_draft.dart';
import '../storage/draft_repository.dart';
import '../storage/draft_repository_base.dart';
import '../storage/party_repository_base.dart';

/// 모임 목록 상태 — 저장소를 읽어 화면에 흘려보내고, 화면의 변경을 다시 저장한다.
///
/// 정산 계산은 [Party]를 읽기만 하는 순수 함수(`SettlementEngine`)가 하므로,
/// 여기서는 "목록과 저장"만 책임진다. 화면은 [PartyScope]로 이 컨트롤러를 받는다.
///
/// 모임을 바꾸면 [notifyListeners]가 불려 홈 카드·모임 상세·정산 요약이 같은 값으로
/// 즉시 다시 그려진다(참여자 토글 → 상단 요약 재계산).
///
/// 작성 중인 초안(메모·영수증 검수)은 [DraftRepository]에 따로 두고, 목록을 다시
/// 그릴 이유가 아니므로 [notifyListeners]를 부르지 않는다.
class PartyController extends ChangeNotifier {
  PartyController(this._repository, {DraftRepositoryBase? drafts})
    : _drafts = drafts ?? DraftRepository.memory();

  /// 모임 저장소 — 파일(모바일)·localStorage(웹) 어느 쪽이든 받도록 공통 타입으로 둔다.
  final PartyRepositoryBase _repository;

  /// 초안 저장소 — 플랫폼 구현을 가리지 않도록 공통 타입으로 둔다.
  final DraftRepositoryBase _drafts;
  bool _isReady = false;
  int _idSeed = 0;

  /// 작성 중인 초안 저장소 — 화면이 임시 저장·복구에 쓴다.
  DraftRepositoryBase get drafts => _drafts;

  /// 저장소를 다 읽었는지.
  bool get isReady => _isReady;

  /// 파일 저장 없이 메모리에만 있는 상태인지(저장 실패 안내용).
  bool get isVolatile => _repository.isInMemoryOnly;

  /// 전체 모임 — 저장 순서.
  List<Party> get parties => _repository.parties;

  /// 진행 중 모임 — 최근에 만든 것이 위로.
  List<Party> get inProgress {
    final List<Party> list = _repository.inProgress.toList()
      ..sort((Party a, Party b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// 완료된 모임 — 최근에 정산한 것이 위로.
  List<Party> get settled {
    final List<Party> list = _repository.settled.toList()
      ..sort((Party a, Party b) {
        final DateTime left = a.settledAt ?? a.createdAt;
        final DateTime right = b.settledAt ?? b.createdAt;
        return right.compareTo(left);
      });
    return list;
  }

  /// id로 모임을 찾는다. 없으면 null.
  Party? partyById(String id) => _repository.findById(id);

  /// 저장소를 읽는다. 실패해도 앱은 뜬다(샘플 또는 빈 목록).
  Future<void> load() async {
    await _repository.load();
    await _drafts.load();
    _isReady = true;
    notifyListeners();
  }

  /// 그 모임의 메모 초안. 없으면 null.
  MemoDraft? memoDraft(String partyId) => _drafts.memoDraft(partyId);

  /// 그 모임의 영수증 검수 초안. 없으면 null.
  ScanDraft? scanDraft(String partyId) => _drafts.scanDraft(partyId);

  /// 메모 초안을 저장한다(빈 초안이면 지운다).
  Future<void> saveMemoDraft(String partyId, MemoDraft draft) =>
      _drafts.saveMemoDraft(partyId, draft);

  /// 영수증 검수 초안을 저장한다.
  Future<void> saveScanDraft(String partyId, ScanDraft draft) =>
      _drafts.saveScanDraft(partyId, draft);

  /// 메모 초안을 지운다(저장 완료·초안 비우기).
  Future<void> clearMemoDraft(String partyId) =>
      _drafts.clearMemoDraft(partyId);

  /// 영수증 검수 초안을 지운다(저장 완료·초안 비우기).
  Future<void> clearScanDraft(String partyId) =>
      _drafts.clearScanDraft(partyId);

  /// 새 모임을 만든다. 인원 이름은 공백을 정리하고 빈 줄은 버린다.
  Future<Party> createParty({
    required String title,
    required List<String> memberNames,
    int pooledFundKrw = 0,
    int leaderIndex = 0,
    String currency = CurrencyCodes.krw,
    RateMode defaultRateMode = RateMode.paymentDate,
    double? defaultExchangeRate,
  }) async {
    final List<String> names = <String>[
      for (final String name in memberNames)
        if (name.trim().isNotEmpty) name.trim(),
    ];
    final DateTime now = DateTime.now();
    final Party party = Party(
      id: _newId('p'),
      title: title.trim(),
      createdAt: now,
      members: <Member>[
        for (int i = 0; i < names.length; i++)
          Member(
            id: _newId('m'),
            name: names[i],
            isLeader:
                (leaderIndex >= 0 && leaderIndex < names.length
                    ? leaderIndex
                    : 0) ==
                i,
          ),
      ],
      pooledFundKrw: pooledFundKrw > 0 ? pooledFundKrw : null,
      currency: currency,
      defaultRateMode: defaultRateMode,
      defaultExchangeRate: defaultExchangeRate,
    );
    await _repository.upsert(party);
    notifyListeners();
    return party;
  }

  /// 모임을 통째로 저장한다(지출·참여자·총무 변경).
  Future<void> saveParty(Party party) async {
    await _repository.upsert(party);
    notifyListeners();
  }

  /// 지출 1건을 더한다.
  Future<void> addExpense({required Party party, required Expense expense}) {
    return saveParty(
      party.copyWith(expenses: <Expense>[...party.expenses, expense]),
    );
  }

  /// 지출 여러 건을 **한 번에** 더한다 — 메모·문자 일괄 추가가 쓴다.
  ///
  /// 건마다 [addExpense]를 부르면 `parties.json`을 건수만큼 다시 쓰게 되므로,
  /// 목록을 한 번에 붙이고 [saveParty]를 한 번만 부른다(원자적 저장 1회).
  Future<void> addExpenses({
    required Party party,
    required List<Expense> expenses,
  }) {
    if (expenses.isEmpty) {
      return Future<void>.value();
    }
    return saveParty(
      party.copyWith(expenses: <Expense>[...party.expenses, ...expenses]),
    );
  }

  /// 지출 1건을 교체한다(참여자 토글 결과 반영).
  Future<void> replaceExpense({
    required Party party,
    required Expense expense,
  }) {
    return saveParty(
      party.copyWith(
        expenses: <Expense>[
          for (final Expense item in party.expenses)
            if (item.id == expense.id) expense else item,
        ],
      ),
    );
  }

  /// 참여자를 한 명 더한다.
  Future<void> addMember({required Party party, required String name}) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      return Future<void>.value();
    }
    return saveParty(
      party.copyWith(
        members: <Member>[
          ...party.members,
          Member(id: _newId('m'), name: trimmed),
        ],
      ),
    );
  }

  /// 총무를 바꾼다. 바꾼 사람만 `isLeader`가 true가 된다.
  Future<void> setLeader({required Party party, required String memberId}) {
    return saveParty(
      party.copyWith(
        members: <Member>[
          for (final Member member in party.members)
            member.copyWith(isLeader: member.id == memberId),
        ],
      ),
    );
  }

  /// 모임을 지운다 — 그 모임에 붙은 작성 중 초안도 함께 지운다.
  Future<void> deleteParty(String partyId) async {
    await _drafts.clearParty(partyId);
    await _repository.delete(partyId);
    notifyListeners();
  }

  /// 정산 완료 / 진행 중으로 되돌리기.
  ///
  /// 완료로 바꾸면 [Party.settledAt]에 지금 시각을 적고, 되돌리면 그 값을 지운다.
  /// 홈의 `진행 중`·`완료` 목록과 영수증의 정산 날짜가 이 값을 함께 읽는다.
  Future<void> setSettled({required Party party, required bool settled}) {
    return saveParty(
      settled
          ? party.copyWith(isSettled: true, settledAt: DateTime.now())
          : party.copyWith(isSettled: false, clearSettledAt: true),
    );
  }

  /// 총무 계좌를 바꾼다. null이면 계좌 표시를 지운다.
  Future<void> setLeaderAccount({required Party party, Account? account}) {
    return saveParty(
      account == null
          ? party.copyWith(clearLeaderAccount: true)
          : party.copyWith(leaderAccount: account),
    );
  }

  /// 시안 확인용 샘플 모임으로 되돌린다.
  Future<void> restoreSamples() async {
    await _repository.resetToSamples();
    notifyListeners();
  }

  /// 저장소 식별자 — 같은 마이크로초에 두 번 불려도 겹치지 않는다.
  String _newId(String prefix) {
    _idSeed += 1;
    return '$prefix-${DateTime.now().microsecondsSinceEpoch}-$_idSeed';
  }
}
