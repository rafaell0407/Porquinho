// RN057: gerar períodos futuros.
@TestOn('vm')
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:porquinho/core/domain/calendar_date.dart';
import 'package:porquinho/core/domain/period_calendar.dart';
import 'package:porquinho/core/domain/recurrence_schedule.dart';
import 'package:porquinho/core/local_database/app_database.dart';
import 'package:porquinho/features/categories/local_category_repository.dart';
import 'package:porquinho/features/entries/entry_models.dart';
import 'package:porquinho/features/entries/entry_service.dart';
import 'package:porquinho/features/entries/local_entry_repository.dart';
import 'package:porquinho/features/periods/local_period_repository.dart';
import 'package:porquinho/features/periods/period_service.dart';
import 'package:porquinho/features/recurrence/local_recurrence_repository.dart';
import 'package:porquinho/features/recurrence/recurrence_models.dart';
import 'package:porquinho/features/recurrence/recurrence_service.dart';
import 'package:porquinho/features/sync/local_change_recorder.dart';
import 'package:porquinho/features/sync/sync_models.dart';
import 'package:porquinho/features/sync/sync_service.dart';
import 'package:porquinho/features/totals/totals_repository.dart';

CalendarDate d(int y, int m, int day) => CalendarDate(y, m, day);
BigInt c(int v) => BigInt.from(v);

class RecordingGateway implements SyncRemoteGateway {
  final calls = <String>[];

  @override
  Future<Map<String, dynamic>> call(
    String rpc,
    Map<String, dynamic> params,
  ) async {
    calls.add(rpc);
    return {'status': 'applied'};
  }
}

/// Um "aparelho": banco local, serviços e relógio fixos.
class Device {
  Device(String prefix) {
    db = PorquinhoDatabase(NativeDatabase.memory());
    DateTime clock() => DateTime.utc(2026, 11, 10);
    final recorder = LocalChangeRecorder(
      db,
      clock: clock,
      newId: () => '$prefix-a${++_ids}',
    );
    periods = PeriodService(
      LocalPeriodRepository(db, 'u1', recorder, clock: clock),
    );
    final catRepo = LocalCategoryRepository(db, 'u1', recorder, clock: clock);
    recurrenceRepo = LocalRecurrenceRepository(
      db,
      'u1',
      recorder,
      clock: clock,
    );
    entries = LocalEntryRepository(db, 'u1', recorder, clock: clock);
    service = EntryService(
      entries,
      catRepo,
      recurrences: recurrenceRepo,
      newId: () => '$prefix-e${++_ids}',
    );
    recurrences = RecurrenceService(recurrenceRepo, catRepo);
    totals = LocalTotalsRepository(db, 'u1');
  }

  var _ids = 0;
  late final PorquinhoDatabase db;
  late final PeriodService periods;
  late final LocalRecurrenceRepository recurrenceRepo;
  late final LocalEntryRepository entries;
  late final EntryService service;
  late final RecurrenceService recurrences;
  late final LocalTotalsRepository totals;

  Future<void> setUp() => periods.setup(PeriodConfig.calendarMonth());

  Future<BigInt> surplus(CalendarDate date) async =>
      (await totals.totalsFor((await periods.periodFor(date)))).surplus;

  Future<List<Map<String, Object?>>> rows(
    String table, {
    String? where,
    String order = 'scheduled_for_date',
  }) async {
    final r = await db
        .customSelect(
          'SELECT * FROM $table ${where == null ? '' : 'WHERE $where'} '
          'ORDER BY $order',
        )
        .get();
    return r.map((e) => e.data).toList();
  }

  Future<int> count(String table) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $table').getSingle())
          .read<int>('n');
}

EntryDraft expense(int? cents, CalendarDate date, {CalendarDate? dueOn}) =>
    EntryDraft(
      kind: EntryKind.expense,
      amount: cents == null ? null : c(cents),
      date: date,
      description: 'Academia',
      dueOn: dueOn,
    );

EntryDraft income(int? cents, CalendarDate date) => EntryDraft(
  kind: EntryKind.income,
  amount: cents == null ? null : c(cents),
  date: date,
  description: 'Salário',
);

const monthly = RepeatChoice(frequency: RecurrenceFrequency.monthly);
const byPeriod = RepeatChoice(frequency: RecurrenceFrequency.byPeriod);
const monthlyVariable = RepeatChoice(
  frequency: RecurrenceFrequency.monthly,
  variableValue: true,
);

void main() {
  late Device dev;
  final today = d(2026, 11, 10);

  setUp(() async {
    dev = Device('x');
    await dev.setUp();
  });
  tearDown(() => dev.db.close());

  Future<List<String>> rows() async => [
    for (final r in await dev.rows('expense_entries'))
      '${r['scheduled_for_date']} ${r['amount_centavos']} ${r['status']}',
  ];

  test('só gera o futuro quando o usuário autoriza', () async {
    await dev.service.create(expense(9000, d(2026, 11, 5)), repeat: monthly);
    expect(await dev.recurrenceRepo.generateDue(today), 0);

    expect(await dev.recurrenceRepo.generateUntil(d(2026, 12, 31)), 1);
    expect(await rows(), [
      '2026-11-05 9000 pending',
      '2026-12-05 9000 pending',
    ]);
    expect(await dev.surplus(d(2026, 12, 1)), c(-9000));
    final ops = await SyncService(dev.db, RecordingGateway()).operations('u1');
    expect(ops.last.rpc, 'generate_recurrence_until');
    expect(ops.last.params, {'p_until': '2026-12-31'});

    // Recorrência nova preenche o período futuro já autorizado.
    await dev.service.create(income(100, d(2026, 11, 7)), repeat: monthly);
    expect(await dev.recurrenceRepo.generateDue(today), 1);
  });

  test('alterar muda só as futuras intocadas; parar as apaga', () async {
    await dev.service.create(expense(9000, d(2026, 11, 15)), repeat: monthly);
    await dev.recurrenceRepo.generateUntil(d(2027, 2, 28));
    await dev.db.customStatement(
      "UPDATE expense_entries SET amount_centavos = '1234' "
      "WHERE scheduled_for_date = '2027-01-15'",
    );
    var template = (await dev.recurrences.templates()).single;

    await dev.recurrences.edit(
      template,
      TemplateEdit(
        description: 'Academia',
        frequency: RecurrenceFrequency.monthly,
        monthlyReferenceDay: 20,
        variableValue: false,
        defaultAmount: c(10000),
      ),
      today: today,
    );
    // A primeira (lançamento original) e a editada à mão não mudam.
    expect(await rows(), [
      '2026-11-15 9000 pending',
      '2026-12-20 10000 pending',
      '2027-01-15 1234 pending',
      '2027-02-20 10000 pending',
    ]);
    // Nada duplica depois da mudança de dia.
    expect(await dev.recurrenceRepo.generateDue(today), 0);

    template = (await dev.recurrences.templates()).single;
    await dev.recurrences.stop(template);
    expect(await rows(), [
      '2026-11-15 9000 pending',
      '2026-12-20 10000 cancelled',
      '2027-01-15 1234 pending',
      '2027-02-20 10000 cancelled',
    ]);
  });
}
