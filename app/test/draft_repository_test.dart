import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/scan/scan_draft.dart';
import 'package:indang_eolma/core/storage/draft_repository.dart';

/// 저장된 메모 초안 1건 — 결제자·차수·참여자까지 고친 모양.
MemoDraft _memo(String text) {
  return MemoDraft(
    sourceText: text,
    payerId: 'm1',
    lines: <MemoDraftLine>[
      MemoDraftLine(
        lineNumber: 1,
        raw: '뭐뭐 5000',
        title: '뭐뭐',
        amount: 5000,
        currency: CurrencyCodes.krw,
        roundLabel: '5차',
        participantIds: <String>['m1', 'm2'],
      ),
      MemoDraftLine(
        lineNumber: 2,
        raw: '훠궈 10',
        title: '훠궈',
        amount: 10,
        currency: CurrencyCodes.cny,
        participantIds: <String>['m2'],
      ),
    ],
  );
}

/// 저장된 검수 초안 1건 — 품목·환율·결제자·엔빵 모드까지 고친 모양.
ScanDraft _scan() {
  return ScanDraft(
    storeName: '훠궈',
    currency: CurrencyCodes.cny,
    memberIds: <String>['m1', 'm2'],
    items: <ScanDraftItem>[
      ScanDraftItem(
        id: 'item-1',
        name: '소고기 세트',
        unitAmount: 58,
        quantity: 2,
        participantIds: <String>['m1'],
      ),
      ScanDraftItem(
        id: 'item-2',
        name: '채소 세트',
        unitAmount: 22,
        participantIds: <String>['m1', 'm2'],
      ),
    ],
    roundLabel: '3차',
    rate: 195,
    payerMemberId: 'm2',
    itemized: false,
  );
}

Future<Directory> _tempDir() async {
  final Directory dir = await Directory.systemTemp.createTemp('indang-draft-');
  addTearDown(() async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });
  return dir;
}

void main() {
  group('DraftRepository — drafts.json', () {
    test('저장한 메모·검수 초안을 새 인스턴스가 파일에서 그대로 읽는다(왕복)', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/drafts.json');

      final DraftRepository repository = DraftRepository(file: file);
      await repository.load();
      expect(repository.isEmpty, isTrue);
      expect(repository.memoDraft('p1'), isNull);

      await repository.saveMemoDraft('p1', _memo('뭐뭐 5000\n훠궈 10'));
      await repository.saveScanDraft('p1', _scan());

      expect(await file.exists(), isTrue);
      expect(await File('${file.path}.tmp').exists(), isFalse);

      final DraftRepository reopened = DraftRepository(file: file);
      await reopened.load();

      final MemoDraft memo = reopened.memoDraft('p1')!;
      expect(memo.sourceText, '뭐뭐 5000\n훠궈 10');
      expect(memo.payerId, 'm1');
      expect(memo.lines.length, 2);
      expect(memo.lines.first.title, '뭐뭐');
      expect(memo.lines.first.amount, 5000);
      expect(memo.lines.first.currency, CurrencyCodes.krw);
      expect(memo.lines.first.roundLabel, '5차');
      expect(memo.lines.first.participantIds, <String>['m1', 'm2']);
      expect(memo.lines.last.roundLabel, isNull);

      final ScanDraft scan = reopened.scanDraft('p1')!;
      expect(scan.storeName, '훠궈');
      expect(scan.currency, CurrencyCodes.cny);
      expect(scan.roundLabel, '3차');
      expect(scan.rate, 195);
      expect(scan.payerMemberId, 'm2');
      expect(scan.itemized, isFalse);
      expect(scan.memberIds, <String>['m1', 'm2']);
      expect(scan.items.length, 2);
      expect(scan.items.first.id, 'item-1');
      expect(scan.items.first.quantity, 2);
      expect(scan.items.last.participantIds, <String>['m1', 'm2']);
      expect(scan.total, 138);
    });

    test('모임별로 독립 저장·삭제된다 — 메모를 지워도 검수 초안은 남는다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/drafts.json');
      final DraftRepository repository = DraftRepository(file: file);
      await repository.load();

      await repository.saveMemoDraft('p1', _memo('가 1000'));
      await repository.saveMemoDraft('p2', _memo('나 2000'));
      await repository.saveScanDraft('p1', _scan());

      // p1의 메모만 지운다.
      await repository.clearMemoDraft('p1');
      expect(repository.memoDraft('p1'), isNull);
      expect(repository.scanDraft('p1'), isNotNull);
      expect(repository.memoDraft('p2')?.sourceText, '나 2000');

      // p1의 검수 초안을 지워도 p2 메모는 그대로다.
      await repository.clearScanDraft('p1');
      expect(repository.hasDraft('p1'), isFalse);
      expect(repository.memoDraft('p2'), isNotNull);

      final DraftRepository reopened = DraftRepository(file: file);
      await reopened.load();
      expect(reopened.hasDraft('p1'), isFalse);
      expect(reopened.memoDraft('p2')?.sourceText, '나 2000');
    });

    test('모임을 지우면 그 모임의 두 초안이 함께 사라진다', () async {
      final DraftRepository repository = DraftRepository.memory();
      await repository.load();
      await repository.saveMemoDraft('p1', _memo('가 1000'));
      await repository.saveScanDraft('p1', _scan());
      await repository.saveMemoDraft('p2', _memo('나 2000'));

      await repository.clearParty('p1');

      expect(repository.memoDraft('p1'), isNull);
      expect(repository.scanDraft('p1'), isNull);
      expect(repository.memoDraft('p2'), isNotNull);
    });

    test('빈 메모 초안은 저장하지 않고 지운다', () async {
      final DraftRepository repository = DraftRepository.memory();
      await repository.load();
      await repository.saveMemoDraft('p1', _memo('가 1000'));
      expect(repository.memoDraft('p1'), isNotNull);

      await repository.saveMemoDraft(
        'p1',
        const MemoDraft(sourceText: '   ', lines: <MemoDraftLine>[]),
      );

      expect(repository.memoDraft('p1'), isNull);
      expect(repository.hasDraft('p1'), isFalse);
    });

    test('깨진 파일은 .broken으로 남겨 두고 빈 상태로 시작한다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/drafts.json');
      await dir.create(recursive: true);
      await file.writeAsString('{ 이건 JSON이 아님');

      final DraftRepository repository = DraftRepository(file: file);
      await repository.load();

      expect(repository.isEmpty, isTrue);
      expect(await File('${file.path}.broken').exists(), isTrue);

      // 다음 저장은 정상 파일로 다시 쓴다.
      await repository.saveMemoDraft('p1', _memo('가 1000'));
      final DraftRepository reopened = DraftRepository(file: file);
      await reopened.load();
      expect(reopened.memoDraft('p1')?.lines.length, 2);
    });

    test('항목 하나가 망가져도 나머지 초안은 살린다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/drafts.json');
      await dir.create(recursive: true);
      await file.writeAsString('''
{
  "version": 1,
  "drafts": {
    "p1": {
      "memo": {
        "sourceText": "뭐뭐 5000",
        "lines": [{"lineNumber": 1, "title": "뭐뭐", "amount": 5000, "currency": "KRW", "participantIds": ["m1"]}]
      },
      "scan": {
        "storeName": "훠궈",
        "currency": "CNY",
        "memberIds": ["m1"],
        "roundLabel": "1차",
        "items": [{"id": "i1", "name": "소고기", "unitAmount": 58, "participantIds": ["m1"]}]
      }
    },
    "p2": {
      "memo": {"sourceText": "메모만", "lines": [{"title": "번호 없는 줄"}]},
      "scan": {"items": []}
    }
  }
}
''');

      final DraftRepository repository = DraftRepository(file: file);
      await repository.load();

      expect(repository.memoDraft('p1')?.lines.single.title, '뭐뭐');
      expect(repository.scanDraft('p1')?.items.single.name, '소고기');
      // 줄 번호가 없는 줄과 되살릴 품목이 없는 검수 초안은 버린다.
      final MemoDraft? brokenMemo = repository.memoDraft('p2');
      expect(brokenMemo, isNotNull);
      expect(brokenMemo!.lines, isEmpty);
      expect(brokenMemo.sourceText, '메모만');
      expect(repository.scanDraft('p2'), isNull);
    });

    test('메모리 저장소는 파일 없이 동작한다', () async {
      final DraftRepository repository = DraftRepository.memory();
      await repository.load();

      expect(repository.file, isNull);
      expect(repository.isEmpty, isTrue);

      await repository.saveMemoDraft('p1', _memo('가 1000'));
      expect(repository.memoDraft('p1'), isNotNull);
      expect(repository.isInMemoryOnly, isTrue);
    });

    test('저장 파일은 version·drafts 모양을 지킨다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/drafts.json');
      final DraftRepository repository = DraftRepository(file: file);
      await repository.load();
      await repository.saveMemoDraft('p1', _memo('가 1000'));

      final String raw = await file.readAsString();
      expect(raw, contains('"version": 1'));
      expect(raw, contains('"drafts"'));
      expect(raw, contains('"memo"'));
      expect(DraftRepository.schemaVersion, 1);
    });
  });
}
