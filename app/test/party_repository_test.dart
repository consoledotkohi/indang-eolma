import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/storage/party_repository.dart';
import 'package:indang_eolma/core/storage/sample_parties.dart';

Party _party(String id, String title, {DateTime? createdAt}) {
  return Party(
    id: id,
    title: title,
    createdAt: createdAt ?? DateTime(2026, 12, 15, 9, 41),
    members: const <Member>[
      Member(id: 'm1', name: '민수', isLeader: true),
      Member(id: 'm2', name: '지민'),
    ],
    pooledFundKrw: 200000,
    expenses: const <Expense>[
      Expense(
        id: 'e1',
        title: '점심',
        originalAmount: 24000,
        roundLabel: '1차',
        isFromPool: true,
        participantIds: <String>['m1', 'm2'],
        items: <ExpenseItem>[
          ExpenseItem(id: 'i1', name: '김치찌개', originalAmount: 9000),
          ExpenseItem(
            id: 'i2',
            name: '커피',
            originalAmount: 15000,
            participantIds: <String>['m2'],
          ),
        ],
      ),
    ],
    leaderAccount: const Account(
      bankName: '신한은행',
      accountNumber: '110-123-456789',
    ),
  );
}

Future<Directory> _tempDir() async {
  final Directory dir = await Directory.systemTemp.createTemp('indang-eolma-');
  addTearDown(() async {
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });
  return dir;
}

void main() {
  group('PartyRepository — JSON 파일 저장', () {
    test('저장한 모임을 새 인스턴스가 파일에서 그대로 읽는다(왕복)', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/parties.json');
      final Party party = _party('p1', '점심 모임');

      final PartyRepository repository = PartyRepository(
        file: file,
        seedSamples: false,
      );
      await repository.load();
      expect(repository.parties, isEmpty);
      await repository.upsert(party);

      expect(await file.exists(), isTrue);
      expect(await File('${file.path}.tmp').exists(), isFalse);

      final PartyRepository reopened = PartyRepository(
        file: file,
        seedSamples: false,
      );
      await reopened.load();

      expect(reopened.parties.length, 1);
      final Party restored = reopened.parties.single;
      expect(restored, party);
      expect(restored.title, '점심 모임');
      expect(restored.pooledFundKrw, 200000);
      expect(restored.expenses.single.items.length, 2);
      expect(restored.expenses.single.items.last.participantIds, <String>[
        'm2',
      ]);
      expect(restored.leaderAccount?.accountNumber, '110-123-456789');
    });

    test('같은 id로 다시 저장하면 새 항목이 아니라 교체된다(수정)', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/parties.json');
      final PartyRepository repository = PartyRepository(
        file: file,
        seedSamples: false,
      );
      await repository.load();
      await repository.upsert(_party('p1', '점심 모임'));
      await repository.upsert(_party('p2', '저녁 모임'));

      final Party updated = _party('p1', '점심 모임 (수정)');
      await repository.upsert(updated);

      final PartyRepository reopened = PartyRepository(
        file: file,
        seedSamples: false,
      );
      await reopened.load();

      expect(reopened.parties.length, 2);
      expect(reopened.findById('p1')?.title, '점심 모임 (수정)');
      expect(reopened.findById('p2')?.title, '저녁 모임');
    });

    test('모임을 지우면 파일에서도 사라지고, 없는 id 삭제는 조용히 넘어간다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/parties.json');
      final PartyRepository repository = PartyRepository(
        file: file,
        seedSamples: false,
      );
      await repository.load();
      await repository.upsert(_party('p1', '점심 모임'));
      await repository.upsert(_party('p2', '저녁 모임'));

      await repository.delete('p1');
      await repository.delete('없는-id');

      expect(repository.parties.map((Party p) => p.id), <String>['p2']);

      final PartyRepository reopened = PartyRepository(
        file: file,
        seedSamples: false,
      );
      await reopened.load();
      expect(reopened.parties.map((Party p) => p.id), <String>['p2']);
      expect(reopened.findById('p1'), isNull);
    });

    test('파일이 없으면 기본값은 빈 목록으로 시작하고 파일을 만든다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/parties.json');

      final PartyRepository repository = PartyRepository(file: file);
      await repository.load();

      expect(repository.parties, isEmpty);
      expect(repository.inProgress, isEmpty);
      expect(repository.settled, isEmpty);
      expect(await file.exists(), isTrue);
      expect(SampleParties.build().length, 4);
    });

    test('seedSamples를 켜면 파일이 없을 때 샘플 모임 4건으로 시작한다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/parties.json');

      final PartyRepository repository = PartyRepository(
        file: file,
        seedSamples: true,
      );
      await repository.load();

      expect(repository.parties.length, 4);
      expect(repository.parties.first.title, '칭다오 2박3일 여행');
      expect(repository.inProgress.length, 1);
      expect(repository.settled.length, 3);
      expect(await file.exists(), isTrue);
    });

    test('깨진 파일은 .broken으로 남겨 두고 빈 목록으로 복구한다', () async {
      final Directory dir = await _tempDir();
      final File file = File('${dir.path}/parties.json');
      await dir.create(recursive: true);
      await file.writeAsString('{ 이건 JSON이 아님');

      final PartyRepository repository = PartyRepository(file: file);
      await repository.load();

      expect(repository.parties, isEmpty);
      expect(await File('${file.path}.broken').exists(), isTrue);

      final PartyRepository reopened = PartyRepository(file: file);
      await reopened.load();
      expect(reopened.parties, isEmpty);
    });

    test('메모리 저장소는 파일 없이 동작하고 샘플을 넣지 않는다', () async {
      final PartyRepository repository = PartyRepository.memory();
      await repository.load();

      expect(repository.parties, isEmpty);
      expect(repository.file, isNull);

      await repository.upsert(_party('p1', '메모리 모임'));
      expect(repository.parties.length, 1);
      expect(repository.isInMemoryOnly, isTrue);
    });

    test('샘플 복원은 목록을 샘플 4건으로 되돌린다', () async {
      final PartyRepository repository = PartyRepository.memory(
        seedSamples: true,
      );
      await repository.load();
      await repository.upsert(_party('p1', '내 모임'));
      expect(repository.parties.length, 5);

      await repository.resetToSamples();

      expect(repository.parties.length, 4);
      expect(repository.parties.first.id, 'sample-chingdao');
      expect(repository.findById('p1'), isNull);
    });
  });
}
