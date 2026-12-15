import 'package:drift/drift.dart';

import '../../core/domain/calendar_date.dart';
import '../../core/domain/recurrence_schedule.dart';
import '../../core/local_database/app_database.dart';

/// Períodos futuros no aparelho (RN057): até que data o usuário autorizou
/// gerar, e o efeito de alterar ou parar um modelo nas ocorrências futuras.
/// Mesmas regras do servidor (`20261212000100_future_periods.sql`).
const recurrenceHorizonRpc = 'generate_recurrence_until';
const recurrenceHorizonEntity = 'recurrence_horizon';

/// O horizonte fica em `sync_cursors`, sem mudar o esquema local.
const _horizonKey = '_recurrence_horizon';

Future<CalendarDate?> readHorizon(PorquinhoDatabase db, String ownerId) async {
  final row = await db
      .customSelect(
        'SELECT last_order_value AS v FROM sync_cursors '
        'WHERE owner_id = ? AND source_table = ?',
        variables: [
          Variable.withString(ownerId),
          Variable.withString(_horizonKey),
        ],
      )
      .getSingleOrNull();
  return row == null ? null : CalendarDate.parse(row.read<String>('v'));
}

/// `null` apaga o horizonte.
Future<void> writeHorizon(
  PorquinhoDatabase db,
  String ownerId,
  CalendarDate? until,
) => until == null
    ? db.customStatement(
        'DELETE FROM sync_cursors WHERE owner_id = ? AND source_table = ?',
        [ownerId, _horizonKey],
      )
    : db.customStatement(
        'INSERT INTO sync_cursors (owner_id, source_table, last_order_value) '
        'VALUES (?, ?, ?) ON CONFLICT (owner_id, source_table) '
        'DO UPDATE SET last_order_value = excluded.last_order_value',
        [ownerId, _horizonKey, until.toIso()],
      );

/// Campos de um modelo que as ocorrências copiam.
class TemplateValues {
  const TemplateValues({
    required this.amount,
    required this.day,
    this.description,
    this.categoryId,
    this.subcategoryId,
  });

  final BigInt? amount;
  final int? day;
  final String? description;
  final String? categoryId;
  final String? subcategoryId;
}

/// Atualiza (ou apaga, com [after] nulo) as ocorrências futuras **intocadas**:
/// pendentes e iguais ao modelo [before]. A primeira ocorrência, que é o
/// lançamento que originou a repetição, nunca muda. A versão local não avança:
/// o servidor faz a mesma alteração e o download adota a versão dele.
Future<void> propagateToFuture(
  PorquinhoDatabase db,
  String ownerId, {
  required String table,
  required String templateId,
  required TemplateValues before,
  required TemplateValues? after,
  required CalendarDate today,
  required String now,
}) async {
  final investment = table == 'investment_allocations';
  final expense = table == 'expense_entries';
  final untouched = investment
      ? 'cancelled_at IS NULL AND allocated_on = scheduled_for_date '
            'AND amount_centavos IS ?'
      : "status = 'pending' AND amount_centavos IS ? AND description IS ? "
            'AND category_id IS ? AND subcategory_id IS ?'
            '${expense ? ' AND competence_on = scheduled_for_date '
                      'AND due_on IS scheduled_for_date' : ''}';
  final rows = await db
      .customSelect(
        'SELECT id, scheduled_for_date AS d FROM $table '
        'WHERE owner_id = ? AND recurrence_template_id = ? '
        'AND scheduled_for_date > ? AND scheduled_for_date > '
        '(SELECT MIN(scheduled_for_date) FROM $table '
        'WHERE owner_id = ? AND recurrence_template_id = ?) '
        'AND $untouched',
        variables: [
          Variable.withString(ownerId),
          Variable.withString(templateId),
          Variable.withString(today.toIso()),
          Variable.withString(ownerId),
          Variable.withString(templateId),
          Variable<String>(before.amount?.toString()),
          if (!investment) ...[
            Variable<String>(before.description),
            Variable<String>(before.categoryId),
            Variable<String>(before.subcategoryId),
          ],
        ],
      )
      .get();

  for (final row in rows) {
    final id = row.read<String>('id');
    if (after == null) {
      await db.customStatement(
        'UPDATE $table SET '
        "${investment ? 'cancelled_at = ?' : "status = 'cancelled'"}, "
        'updated_at = ? WHERE owner_id = ? AND id = ?',
        [if (investment) now, now, ownerId, id],
      );
      continue;
    }
    var date = CalendarDate.parse(row.read<String>('d'));
    if (after.day != before.day && after.day != null) {
      final moved = RecurrenceCalendar.monthlyDate(
        date.year,
        date.month,
        after.day!,
      );
      // Nunca cria data passada (D2).
      if (moved.isAfter(today)) date = moved;
    }
    final iso = date.toIso();
    await db.customStatement(
      'UPDATE $table SET amount_centavos = ?, scheduled_for_date = ?, '
      '${investment ? 'allocated_on = ?, ' : 'description = ?, category_id = ?, subcategory_id = ?, '}'
      '${expense ? 'competence_on = ?, due_on = ?, ' : ''}'
      'updated_at = ? WHERE owner_id = ? AND id = ?',
      [
        after.amount?.toString(),
        iso,
        if (investment)
          iso
        else ...[
          after.description,
          after.categoryId,
          after.subcategoryId,
        ],
        if (expense) ...[iso, iso],
        now,
        ownerId,
        id,
      ],
    );
  }
}
