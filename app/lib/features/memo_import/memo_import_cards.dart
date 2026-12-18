import 'dart:async';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/scan/text_memo_parser.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/member_chip.dart';
import 'memo_preview_draft.dart';
import 'memo_import_controls.dart';

// ── 입력 ────────────────────────────────────────────────────────────

class MemoInputCard extends StatelessWidget {
  const MemoInputCard({
    super.key, required this.controller,
    required this.onChanged,
    required this.onPaste,
    required this.onExample,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final Future<void> Function() onPaste;
  final VoidCallback onExample;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text('메모 · 문자', style: AppTypography.titleSm),
              const Spacer(),
              Text(
                '한 줄 = 지출 1건',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('memo-input'),
            controller: controller,
            minLines: 5,
            maxLines: 10,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            style: AppTypography.body.copyWith(height: 1.6),
            onChanged: onChanged,
            decoration: const InputDecoration(
              hintText: '점심 식사 28000\n카페 12500\n택시 8400',
              hintMaxLines: 3,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton.icon(
                    key: const Key('memo-paste'),
                    onPressed: onPaste,
                    icon: const Icon(Icons.content_paste, size: 16),
                    label: const Text('클립보드 붙여넣기'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      backgroundColor: AppColors.card,
                      side: const BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: AppTypography.label,
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              TextButton(
                key: const Key('memo-example'),
                onPressed: onExample,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text(
                  '예시 불러오기',
                  style: AppTypography.label.copyWith(color: AppColors.primary),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 결제자 ──────────────────────────────────────────────────────────

class MemoPayerCard extends StatelessWidget {
  const MemoPayerCard({
    super.key, required this.party,
    required this.payerId,
    required this.onChanged,
  });

  final Party party;
  final String? payerId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '결제자 — 고른 사람으로 모든 줄을 저장해요',
            style: AppTypography.captionSm.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              MemoPill(
                key: const Key('memo-payer-gonggeum'),
                label: '공금',
                selected: payerId == null,
                onTap: () => onChanged(null),
              ),
              for (final Member member in party.members)
                MemberChip(
                  key: Key('memo-payer-${member.id}'),
                  name: member.name,
                  isLeader: member.isLeader,
                  selected: payerId == member.id,
                  showExcludedLabel: false,
                  onTap: () => onChanged(member.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── 미리보기 ────────────────────────────────────────────────────────

class MemoResultHeader extends StatelessWidget {
  const MemoResultHeader({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: <Widget>[
          Text(
            '읽은 지출',
            style: AppTypography.bodyStrong.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '$count',
            key: const Key('memo-count'),
            style: AppTypography.bodyStrong.copyWith(color: AppColors.primary),
          ),
          const Spacer(),
          Text(
            count == 0 ? '붙여넣으면 바로 읽어요' : '값을 눌러 고칠 수 있어요',
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class MemoEmptyPreview extends StatelessWidget {
  const MemoEmptyPreview({super.key});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('읽은 지출이 없어요', style: AppTypography.titleSm),
          const SizedBox(height: 4),
          Text(
            '한 줄에 `이름 금액` 순서로 적어 주세요 · 예) 점심 식사 28000',
            style: AppTypography.caption.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class MemoDraftCard extends StatelessWidget {
  const MemoDraftCard({
    super.key,
    required this.party,
    required this.draft,
    required this.roundOptions,
    required this.titleController,
    required this.amountController,
    required this.onTitleChanged,
    required this.onAmountChanged,
    required this.onCurrencyChanged,
    required this.onRoundChanged,
    required this.onToggleMember,
    required this.onDelete,
  });

  final Party party;
  final MemoPreviewDraft draft;
  final List<String> roundOptions;
  final TextEditingController titleController;
  final TextEditingController amountController;
  final ValueChanged<String> onTitleChanged;
  final ValueChanged<String> onAmountChanged;
  final ValueChanged<String> onCurrencyChanged;
  final ValueChanged<String?> onRoundChanged;
  final ValueChanged<String> onToggleMember;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final String n = '${draft.lineNumber}';
    return AppCard(
      padding: const EdgeInsets.fromLTRB(13, 11, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('memo-title-$n'),
                  controller: titleController,
                  style: AppTypography.titleSm,
                  textInputAction: TextInputAction.done,
                  onChanged: onTitleChanged,
                  decoration: const InputDecoration(
                    hintText: '지출 이름',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
              IconButton(
                key: Key('memo-delete-$n'),
                onPressed: onDelete,
                tooltip: '이 줄 빼기',
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: Key('memo-amount-$n'),
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  textAlign: TextAlign.right,
                  style: AppTypography.numeric(
                    AppTypography.titleSm.copyWith(fontWeight: FontWeight.w800),
                  ),
                  onChanged: onAmountChanged,
                  decoration: InputDecoration(
                    hintText: '0',
                    isDense: true,
                    suffixText: draft.currency == CurrencyCodes.krw
                        ? '원'
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              MemoMenuPill<String>(
                key: Key('memo-currency-$n'),
                label: currencyLabel(draft.currency),
                items: <String>[
                  CurrencyCodes.krw,
                  CurrencyCodes.cny,
                  CurrencyCodes.jpy,
                  CurrencyCodes.twd,
                  CurrencyCodes.usd,
                ],
                selected: draft.currency,
                itemLabel: currencyLabel,
                onSelected: (String? currency) {
                  if (currency != null) {
                    onCurrencyChanged(currency);
                  }
                },
              ),
              const SizedBox(width: 6),
              MemoMenuPill<String>(
                key: Key('memo-round-$n'),
                label: draft.roundLabel ?? '차수 없음',
                items: roundOptions,
                selected: draft.roundLabel,
                itemLabel: (String round) => round,
                extraItem: '차수 없음',
                onSelected: (String? round) => onRoundChanged(round),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              Text(
                '참여 ${draft.participantIds.length}명',
                style: AppTypography.captionSm.copyWith(
                  fontSize: 11,
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  draft.raw,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFB0B8C1),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: <Widget>[
              for (final Member member in party.members)
                MemberChip(
                  key: Key('memo-member-$n-${member.id}'),
                  name: member.name,
                  isLeader: member.isLeader,
                  compact: true,
                  selected: draft.participantIds.contains(member.id),
                  showExcludedLabel: false,
                  onTap: () => onToggleMember(member.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 읽지 못한 줄 - 앰버 안내(디자인 시스템 §4 「주의 문구」).
class MemoUnparsedCard extends StatelessWidget {
  const MemoUnparsedCard({super.key, required this.lines});

  final List<MemoUnparsedLine> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('memo-unparsed'),
      padding: const EdgeInsets.fromLTRB(13, 12, 13, 12),
      decoration: BoxDecoration(
        color: AppColors.amberBg,
        border: Border.all(color: AppColors.amberLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.warning_amber_rounded,
                size: 14,
                color: Color(0xFFE08A00),
              ),
              const SizedBox(width: 6),
              Text(
                '확인할 줄 ${lines.length}개',
                style: AppTypography.captionSm.copyWith(
                  color: AppColors.amberText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final MemoUnparsedLine line in lines)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${line.lineNumber}번째 줄 · ${line.raw}',
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 11,
                      color: AppColors.amberText,
                    ),
                  ),
                  Text(
                    line.reason,
                    style: AppTypography.captionSm.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.amberText,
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

// ── 하단 CTA ────────────────────────────────────────────────────────

class MemoBottomBar extends StatelessWidget {
  const MemoBottomBar({super.key, required this.count, required this.onSave});

  final int count;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0x00F8F9FA), AppColors.bg],
          stops: <double>[0, 0.62],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 54,
          child: FilledButton(
            key: const Key('memo-save'),
            onPressed: onSave,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.chipBg,
              foregroundColor: Colors.white,
              disabledForegroundColor: AppColors.textTertiary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: AppTypography.button,
            ),
            child: Text(count == 0 ? '지출 한 번에 추가' : '$count건 지출 한 번에 추가'),
          ),
        ),
      ),
    );
  }
}
