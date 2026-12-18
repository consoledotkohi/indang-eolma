import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/member_chip.dart';

/// `+ 새 모임` 바텀시트가 돌려주는 값.
class NewPartyDraft {
  const NewPartyDraft({
    required this.title,
    required this.memberNames,
    required this.pooledFundKrw,
    required this.leaderIndex,
  });

  /// 모임 이름.
  final String title;

  /// 참여자 이름(입력 순서 = 화면 순서).
  final List<String> memberNames;

  /// 걷은 공금 총액(원). 0이면 공금 없이 시작한다.
  final int pooledFundKrw;

  /// 총무 인덱스([memberNames] 기준).
  final int leaderIndex;
}

/// 새 모임 바텀시트 — 모임명 · 1인당 공금 · 참여자 · 총무만 받고 바로 만든다.
///
/// 시안 ②의 `모임 설정` 화면보다 가볍게, 통화·환율 방식 같은 세부 설정은
/// Commit 4의 모임 설정 화면에서 다룬다(여기서는 원화·결제일 환율 기본값으로 시작).
class NewPartySheet extends StatefulWidget {
  const NewPartySheet({super.key});

  /// 시트를 열고, 만든 모임의 초안을 돌려준다(취소하면 null).
  static Future<NewPartyDraft?> show(BuildContext context) {
    return showModalBottomSheet<NewPartyDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.card,
      barrierColor: const Color(0x66191F28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => const NewPartySheet(),
    );
  }

  @override
  State<NewPartySheet> createState() => _NewPartySheetState();
}

class _NewPartySheetState extends State<NewPartySheet> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _pool = TextEditingController();
  final List<TextEditingController> _members = <TextEditingController>[
    TextEditingController(text: '민수'),
    TextEditingController(text: '지민'),
    TextEditingController(text: '현우'),
  ];
  int _leaderIndex = 0;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _pool.dispose();
    for (final TextEditingController controller in _members) {
      controller.dispose();
    }
    super.dispose();
  }

  int get _poolPerHead => int.tryParse(_pool.text.trim()) ?? 0;

  int get _namedCount => _members
      .where((TextEditingController c) => c.text.trim().isNotEmpty)
      .length;

  void _addMember() {
    setState(() {
      _members.add(TextEditingController());
    });
  }

  void _removeMember(int index) {
    if (_members.length <= 1) {
      return;
    }
    setState(() {
      _members.removeAt(index).dispose();
      if (_leaderIndex >= _members.length) {
        _leaderIndex = _members.length - 1;
      } else if (index < _leaderIndex) {
        _leaderIndex -= 1;
      }
    });
  }

  void _submit() {
    final String title = _title.text.trim();
    final List<String> names = <String>[
      for (final TextEditingController controller in _members)
        if (controller.text.trim().isNotEmpty) controller.text.trim(),
    ];
    if (title.isEmpty) {
      setState(() => _error = '모임명을 적어 주세요');
      return;
    }
    if (names.isEmpty) {
      setState(() => _error = '참여자를 한 명 이상 적어 주세요');
      return;
    }
    final int total = _poolPerHead * names.length;
    Navigator.of(context).pop(
      NewPartyDraft(
        title: title,
        memberNames: names,
        pooledFundKrw: total,
        leaderIndex: _leaderIndex >= names.length ? 0 : _leaderIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int total = _poolPerHead * _members.length;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
              Row(
                children: <Widget>[
                  Text('새 모임', style: AppTypography.title),
                  const Spacer(),
                  Text(
                    '$_namedCount명',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const _FieldLabel('모임명'),
              TextField(
                key: const Key('new-party-title'),
                controller: _title,
                autofocus: true,
                textInputAction: TextInputAction.next,
                style: AppTypography.titleSm,
                decoration: const InputDecoration(hintText: '예: 2박 3일 제주 여행'),
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 14),
              const _FieldLabel('1인당 공금'),
              TextField(
                key: const Key('new-party-pool'),
                controller: _pool,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: AppTypography.titleSm,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: '예: 300,000',
                  suffixText: '원',
                  helperText: total > 0
                      ? '총 공금 $_namedCount명 · ${formatWon(total)}'
                      : '나중에 채워도 돼요',
                ),
              ),
              const SizedBox(height: 14),
              const _FieldLabel('참여자 · 왕관을 누르면 총무'),
              Column(
                children: <Widget>[
                  for (int i = 0; i < _members.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: <Widget>[
                          _LeaderToggle(
                            selected: i == _leaderIndex,
                            onTap: () => setState(() => _leaderIndex = i),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              key: Key('new-party-member-$i'),
                              controller: _members[i],
                              style: AppTypography.body,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: '이름',
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          if (_members.length > 1)
                            IconButton(
                              onPressed: () => _removeMember(i),
                              icon: const Icon(
                                Icons.close,
                                size: 18,
                                color: AppColors.textTertiary,
                              ),
                              tooltip: '참여자 빼기',
                            ),
                        ],
                      ),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: AddMemberChip(label: '+ 참여자 추가', onTap: _addMember),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: AppTypography.caption.copyWith(color: AppColors.red),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: const Key('new-party-create'),
                  onPressed: _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: AppTypography.button,
                  ),
                  child: const Text('모임 만들기'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: AppTypography.captionSm.copyWith(color: AppColors.textTertiary),
      ),
    );
  }
}

/// 총무 선택 — 누르면 그 줄이 총무가 된다.
class _LeaderToggle extends StatelessWidget {
  const _LeaderToggle({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? AppColors.gold : AppColors.chipBg,
          ),
          alignment: Alignment.center,
          child: selected
              ? SvgPicture.asset(
                  'assets/icons/crown.svg',
                  width: 16,
                  height: 16,
                )
              : const Icon(
                  Icons.person_outline,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
        ),
      ),
    );
  }
}
