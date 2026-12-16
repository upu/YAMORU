import { requireCurrentHouseholdId, requireD1Session, type D1Session } from "../authorization";
import { D1ConflictError } from "../errors";
import { calendarScheduleSpecsExpression, taskRuleSnapshotExpression } from "./rule-snapshot";
import { type OccurrenceWithRule, loadOccurrence, requireHouseholdUser, requireManagedItem } from "./shared";

// Todo詳細の取得と、繰り返しなしTodoの編集(Issue #203)。

// Issue #203 / #205: Todo詳細・編集画面が読む、Todo一件の内容。TaskRule(名前、
// 繰り返し方式、関連ManagedItem)と現在のTaskOccurrence(予定日、期限、担当、状態)
// を一つの読み取りにまとめる。完了済みの場合は、現在有効な実施日時・実施者
// (訂正済みなら訂正後、YDR-026)も返す。現在の家庭のOccurrenceだけを返す。
export type TodoDetailRow = {
  must_complete_by?: string | null;
  assignee_user_id: string | null;
  // 完了済みTodoでだけ非null。実施記録の訂正・取消が対象にする完了ログ。
  completed_activity_log_id: string | null;
  deadline_kind: string;
  due_at: string | null;
  id: string;
  // recurrence_basis='interval'のときだけ非null。固定間隔の表示に使う
  // (Issue #99 / YDR-037)。
  interval_anchor_on: string | null;
  interval_count: number | null;
  interval_unit: string | null;
  managed_item_id: string | null;
  managed_item_name: string | null;
  // Issue #329 / YDR-047: 実施時に毎回参照する手順・注意点。未設定はnull。
  // 実施時点の記録ではなく現在の手順なので、rule_snapshotではなく今の
  // TaskRuleの値をそのまま読む。
  note: string | null;
  // 現在有効な実施日時・実施者。完了ログがない間はnull。
  occurred_at: string | null;
  performed_by_user_id: string | null;
  recurrence_basis: string;
  // 旧Worker互換の日数列。追加のvalue/unit列がある完了日基準行ではそちらを正にし、
  // 追加列がない既存行だけこの日数を表示に使う(Issue #48 / YDR-038)。
  recommended_start_offset: number;
  recommended_start_value: number | null;
  recommended_unit: string | null;
  recommended_until_offset: number;
  recommended_until_value: number | null;
  scheduled_for: string | null;
  // recurrence_basis='calendar'のときだけ非null。定例パターンの表示に使う
  // (Issue #227 / YDR-032)。
  schedule_kind: string | null;
  // Issue #102 / YDR-040: 候補指定の配列(JSON)。発生時のスナップショットを
  // 優先し、持たない古い行だけ現在のTaskRuleの候補指定へフォールバックする。
  schedule_specs: string | null;
  status: string;
  task_rule_id: string;
  title: string;
};

const TODO_DETAIL_SQL = `WITH completion AS (
       SELECT l.id, l.occurred_at, l.performed_by_user_id
         FROM activity_logs l
        WHERE l.household_id = ?2 AND l.task_occurrence_id = ?1
          AND l.action = 'completed'
        ORDER BY l.recorded_at DESC, l.id DESC
        LIMIT 1
     )
     SELECT o.id, o.task_rule_id, o.scheduled_for, o.due_at, o.assignee_user_id, o.status, o.must_complete_by,
            r.note,
            CASE WHEN json_type(o.rule_snapshot, '$.title') IS NULL
              THEN r.title ELSE json_extract(o.rule_snapshot, '$.title') END AS title,
            CASE WHEN json_type(o.rule_snapshot, '$.recurrenceBasis') IS NULL
              THEN r.recurrence_basis ELSE json_extract(o.rule_snapshot, '$.recurrenceBasis') END AS recurrence_basis,
            CASE WHEN json_type(o.rule_snapshot, '$.deadlineKind') IS NULL
              THEN r.deadline_kind ELSE json_extract(o.rule_snapshot, '$.deadlineKind') END AS deadline_kind,
            CASE WHEN json_type(o.rule_snapshot, '$.recommendedStartOffset') IS NULL
              THEN r.recommended_start_offset ELSE json_extract(o.rule_snapshot, '$.recommendedStartOffset') END AS recommended_start_offset,
            CASE WHEN json_type(o.rule_snapshot, '$.recommendedUntilOffset') IS NULL
              THEN r.recommended_until_offset ELSE json_extract(o.rule_snapshot, '$.recommendedUntilOffset') END AS recommended_until_offset,
            CASE WHEN json_type(o.rule_snapshot, '$.recommendedStartValue') IS NULL
              THEN r.recommended_start_value ELSE json_extract(o.rule_snapshot, '$.recommendedStartValue') END AS recommended_start_value,
            CASE WHEN json_type(o.rule_snapshot, '$.recommendedUntilValue') IS NULL
              THEN r.recommended_until_value ELSE json_extract(o.rule_snapshot, '$.recommendedUntilValue') END AS recommended_until_value,
            CASE WHEN json_type(o.rule_snapshot, '$.recommendedUnit') IS NULL
              THEN r.recommended_unit ELSE json_extract(o.rule_snapshot, '$.recommendedUnit') END AS recommended_unit,
            CASE WHEN json_type(o.rule_snapshot, '$.scheduleKind') IS NULL
              THEN r.schedule_kind ELSE json_extract(o.rule_snapshot, '$.scheduleKind') END AS schedule_kind,
            CASE WHEN json_type(o.rule_snapshot, '$.scheduleSpecs') IS NULL
              THEN ${calendarScheduleSpecsExpression()}
              ELSE json_extract(o.rule_snapshot, '$.scheduleSpecs') END AS schedule_specs,
            CASE WHEN json_type(o.rule_snapshot, '$.intervalUnit') IS NULL
              THEN r.interval_unit ELSE json_extract(o.rule_snapshot, '$.intervalUnit') END AS interval_unit,
            CASE WHEN json_type(o.rule_snapshot, '$.intervalCount') IS NULL
              THEN r.interval_count ELSE json_extract(o.rule_snapshot, '$.intervalCount') END AS interval_count,
            CASE WHEN json_type(o.rule_snapshot, '$.intervalAnchorOn') IS NULL
              THEN r.interval_anchor_on ELSE json_extract(o.rule_snapshot, '$.intervalAnchorOn') END AS interval_anchor_on,
            CASE WHEN json_type(o.rule_snapshot, '$.managedItemId') IS NULL
              THEN r.managed_item_id ELSE json_extract(o.rule_snapshot, '$.managedItemId') END AS managed_item_id,
            CASE WHEN json_type(o.rule_snapshot, '$.managedItemName') IS NULL
              THEN i.name ELSE json_extract(o.rule_snapshot, '$.managedItemName') END AS managed_item_name,
            c.id AS completed_activity_log_id,
            coalesce(
              (SELECT k.new_occurred_at FROM completion_corrections k
                 WHERE k.completed_activity_log_id = c.id AND k.household_id = ?2
                   AND k.new_occurred_at IS NOT NULL
                 ORDER BY k.corrected_at DESC, k.id DESC LIMIT 1),
              c.occurred_at
            ) AS occurred_at,
            coalesce(
              (SELECT k.new_performed_by_user_id FROM completion_corrections k
                 WHERE k.completed_activity_log_id = c.id AND k.household_id = ?2
                   AND k.new_performed_by_user_id IS NOT NULL
                 ORDER BY k.corrected_at DESC, k.id DESC LIMIT 1),
              c.performed_by_user_id
            ) AS performed_by_user_id
       FROM task_occurrences o
       JOIN task_rules r ON r.id = o.task_rule_id AND r.household_id = o.household_id
       LEFT JOIN managed_items i ON i.id = r.managed_item_id AND i.household_id = r.household_id
       LEFT JOIN completion c ON 1 = 1
      WHERE o.id = ?1 AND o.household_id = ?2
        AND o.status IN ('pending', 'completed')`;

export async function loadTodoDetail(
  db: D1Database,
  session: D1Session,
  occurrenceId: string,
): Promise<TodoDetailRow | null> {
  const householdId = await requireCurrentHouseholdId(db, session);
  return db.prepare(TODO_DETAIL_SQL)
    .bind(occurrenceId, householdId)
    .first<TodoDetailRow>();
}

export type OneTimeTodoUpdate = {
  assigneeUserId: string | null;
  managedItemId: string | null;
  note: string | null;
  scheduledFor: string | null;
  title: string;
};

// 完了時の衝突判定(completion.ts)と同じく、D1の制約違反の文字列判定を
// この境界に閉じ込める。task_occurrencesの一意制約だけを業務エラーへ
// 読み替え、他の制約違反はそのまま投げる(Issue #369)。
function isOccurrenceScheduleCollision(error: unknown): boolean {
  const message = error instanceof Error ? error.message : "";
  return message.includes("UNIQUE constraint failed")
    && message.includes("task_occurrences");
}

// 担当変更は、パネルからの変更(setTaskOccurrenceAssignee)と同じ
// 'assignee_changed'として履歴に残す(YDR-020)。名前・関連ManagedItem・予定日の
// 変更に対応するActivityLogのactionはないため、記録するのは担当だけにする。
function assigneeChangeStatement(
  db: D1Database,
  input: {
    actorId: string;
    at: string;
    householdId: string;
    // 外部command(#437)の操作キー(`<key>:assignee`)。Webからの編集はnull。
    idempotencyKey: string | null;
    logId: string;
    newAssigneeUserId: string | null;
    occurrenceId: string;
    previousAssigneeUserId: string | null;
  },
): D1PreparedStatement {
  return db.prepare(
    `INSERT INTO activity_logs (
      id, household_id, task_occurrence_id, action, actor_user_id,
      occurred_at, assignee_user_id, previous_assignee_user_id,
      new_assignee_user_id, idempotency_key
    ) SELECT ?1, ?2, ?3, 'assignee_changed', ?4, ?5, ?6, ?7, ?6, ?8
      WHERE EXISTS (
        SELECT 1 FROM task_occurrences
         WHERE id = ?3 AND household_id = ?2 AND status = 'pending'
      )`,
  ).bind(
    input.logId,
    input.householdId,
    input.occurrenceId,
    input.actorId,
    input.at,
    input.newAssigneeUserId,
    input.previousAssigneeUserId,
    input.idempotencyKey,
  );
}

// Issue #325 / YDR-046 / YDR-039: manualは繰り返しTodoなので、完了で生まれた
// 次回Occurrenceをこの経路で編集することがある。undoTaskCompletionは「次回
// Occurrenceにactivity_logsもtask_rule_changesも無いこと」を手つかずの判定に
// 使う(YDR-015)ため、ここで変更履歴を残さないと、編集済みの次回を黙って消し、
// 巻き戻したOccurrenceのsnapshotだけが古い名前・関連先のまま残ってしまう。
// 他の繰り返し方式(recurring-edit.ts)と同じ形で記録し、同じ判定に載せる。
// 一回限りTodoは完了しても次回を作らないため、この記録は要らない。
function manualRuleChangeStatement(
  db: D1Database,
  householdId: string,
  occurrence: OccurrenceWithRule,
  actorId: string,
  idempotencyKey: string | null,
): D1PreparedStatement {
  const snapshot = taskRuleSnapshotExpression();
  return db.prepare(
    `INSERT INTO task_rule_changes (
      id, household_id, task_rule_id, task_occurrence_id, actor_user_id,
      previous_rule_snapshot, new_rule_snapshot, idempotency_key
    )
    SELECT ?1, ?2, o.task_rule_id, o.id, ?3, o.rule_snapshot, ${snapshot}, ?5
      FROM task_occurrences o
      JOIN task_rules r ON r.id = o.task_rule_id AND r.household_id = o.household_id
      LEFT JOIN managed_items i
        ON i.id = r.managed_item_id AND i.household_id = r.household_id
     WHERE o.id = ?4 AND o.household_id = ?2 AND o.status = 'pending'
       AND o.rule_snapshot <> ${snapshot}`,
  ).bind(crypto.randomUUID(), householdId, actorId, occurrence.id, idempotencyKey);
}

function oneTimeTodoStatements(
  db: D1Database,
  householdId: string,
  occurrence: OccurrenceWithRule,
  input: OneTimeTodoUpdate,
): D1PreparedStatement[] {
  const snapshot = taskRuleSnapshotExpression();
  return [
    // TaskRuleとTaskOccurrenceのどちらの更新も、同じpending条件を満たすときだけ
    // 適用する。片方だけが通って途中状態が残ることを防ぐ(YDR-014)。
    db.prepare(
      `UPDATE task_rules SET title = ?1, managed_item_id = ?2, note = ?6
        WHERE id = ?3 AND household_id = ?4 AND recurrence_basis IN ('once', 'manual')
          AND EXISTS (
            SELECT 1 FROM task_occurrences
             WHERE id = ?5 AND household_id = ?4 AND status = 'pending'
          )`,
    ).bind(
      input.title,
      input.managedItemId,
      occurrence.task_rule_id,
      householdId,
      occurrence.id,
      input.note,
    ),
    // 予定日は変えたときだけ書き換える。延期でdue_atだけを動かしたTodo
    // (YDR-012)の期限を、名前や担当だけの編集で巻き戻さない。予定日を変えた
    // ときは、一回限りTodoの往復と同じくscheduled_forとdue_atを揃える(YDR-030)。
    occurrence.scheduled_for === input.scheduledFor
      ? db.prepare(
          `UPDATE task_occurrences
              SET assignee_user_id = ?1,
                  rule_snapshot = (
                    SELECT ${snapshot} FROM task_rules r
                    LEFT JOIN managed_items i
                      ON i.id = r.managed_item_id AND i.household_id = r.household_id
                    WHERE r.id = task_occurrences.task_rule_id
                      AND r.household_id = task_occurrences.household_id
                  )
            WHERE id = ?2 AND household_id = ?3 AND status = 'pending'`,
        ).bind(input.assigneeUserId, occurrence.id, householdId)
      : db.prepare(
          `UPDATE task_occurrences
              SET assignee_user_id = ?1, scheduled_for = ?2, due_at = ?2,
                  rule_snapshot = (
                    SELECT ${snapshot} FROM task_rules r
                    LEFT JOIN managed_items i
                      ON i.id = r.managed_item_id AND i.household_id = r.household_id
                    WHERE r.id = task_occurrences.task_rule_id
                      AND r.household_id = task_occurrences.household_id
                  )
            WHERE id = ?3 AND household_id = ?4 AND status = 'pending'`,
        ).bind(input.assigneeUserId, input.scheduledFor, occurrence.id, householdId),
  ];
}

// この画面で編集できるのは、繰り返し条件を持たないTodoだけ。
// Issue #325 / YDR-046: 「必要になったら繰り返す」Todoも繰り返し条件を持たない
// ため、同じ画面・同じ経路で編集する。ただし予定日は方式そのものが「日付を
// 決めない」であり、具体日と未定を往復しない(YDR-030の往復は一回限りTodoだけ
// の規則)。
export function requireEditableOccurrence(
  occurrence: OccurrenceWithRule,
  input: OneTimeTodoUpdate,
): void {
  if (occurrence.status !== "pending") {
    throw new D1ConflictError("Occurrence is not pending", "OCCURRENCE_NOT_PENDING");
  }
  if (occurrence.recurrence_basis === "manual") {
    if (input.scheduledFor !== null) {
      throw new D1ConflictError(
        "Manual tasks cannot have a schedule",
        "MANUAL_TODO_HAS_NO_SCHEDULE",
      );
    }
    return;
  }
  if (occurrence.recurrence_basis !== "once") {
    throw new D1ConflictError("Only one-time tasks can be edited", "EDIT_REQUIRES_ONE_TIME");
  }
}

// Issue #203: 繰り返しなしTodoの名前・関連ManagedItem・担当者・予定日を、一つの
// batch(暗黙のトランザクション)でまとめて更新する。途中で失敗した場合は
// TaskRule側だけが変わった状態を残さない。戻り値は変更前の関連ManagedItem
// (呼び出し側が変更前後の詳細画面を再検証するため)。
export async function updateOneTimeTodo(
  db: D1Database,
  session: D1Session,
  occurrenceId: string,
  input: OneTimeTodoUpdate,
): Promise<{ previousManagedItemId: string | null }> {
  const user = requireD1Session(session);
  const householdId = await requireCurrentHouseholdId(db, session);
  if (input.assigneeUserId !== null) {
    await requireHouseholdUser(db, householdId, input.assigneeUserId, "ASSIGNEE_NOT_FOUND");
  }
  await requireManagedItem(db, householdId, input.managedItemId);

  const occurrence = await loadOccurrence(db, householdId, occurrenceId);
  requireEditableOccurrence(occurrence, input);

  const statements = oneTimeEditStatements(db, {
    actorId: user.userId, at: new Date().toISOString(), householdId, input, occurrence,
  });

  let results: D1Result[];
  try {
    results = await db.batch(statements);
  } catch (error) {
    if (isOccurrenceScheduleCollision(error)) {
      throw new D1ConflictError("Occurrence already exists for the schedule", "OCCURRENCE_SCHEDULE_TAKEN");
    }
    throw error;
  }
  if ((results[results.length - 1]?.meta.changes ?? 0) === 0) {
    throw new D1ConflictError("Occurrence is not pending", "OCCURRENCE_NOT_PENDING");
  }
  return { previousManagedItemId: occurrence.managed_item_id };
}

// 繰り返しなし(一回限り・必要時)Todoの編集の文。最後の文は現在回の更新で、
// その変更件数でpendingだったかを判定できる。外部command(#437)も同じ文を使う。
export function oneTimeEditStatements(
  db: D1Database,
  edit: {
    actorId: string; at: string; householdId: string; idempotencyKey?: string | null; input: OneTimeTodoUpdate; occurrence: OccurrenceWithRule;
  },
): D1PreparedStatement[] {
  const { actorId, householdId, input, occurrence } = edit;
  // 外部command(#437)の操作キー。履歴ごとに`<key>:rule`・`:assignee`として残す。
  const keyFor = (suffix: string) => edit.idempotencyKey === undefined || edit.idempotencyKey === null
    ? null
    : `${edit.idempotencyKey}:${suffix}`;
  const statements = oneTimeTodoStatements(db, householdId, occurrence, input);
  if (occurrence.recurrence_basis === "manual") {
    // TaskRuleの更新の後、現在のsnapshotを読み替える前に挟む。
    statements.splice(1, 0, manualRuleChangeStatement(db, householdId, occurrence, actorId, keyFor("rule")));
  }
  if (occurrence.assignee_user_id !== input.assigneeUserId) {
    statements.unshift(assigneeChangeStatement(db, {
      actorId,
      at: edit.at,
      householdId,
      idempotencyKey: keyFor("assignee"),
      logId: crypto.randomUUID(),
      newAssigneeUserId: input.assigneeUserId,
      occurrenceId: occurrence.id,
      previousAssigneeUserId: occurrence.assignee_user_id,
    }));
  }
  return statements;
}


// 一回限りの未実施のまま閉じる。完了・取消履歴や次回分には触れない。
export async function withdrawUndatedTodo(
  db: D1Database,
  session: D1Session,
  occurrenceId: string,
  expectedTitle: string,
): Promise<boolean> {
  const householdId = await requireCurrentHouseholdId(db, session);
  const result = await db.prepare(
    `UPDATE task_occurrences SET status = 'skipped'
      WHERE id = ?1 AND household_id = ?2 AND status = 'pending'
        AND scheduled_for IS NULL AND due_at IS NULL AND must_complete_by IS NULL
        AND EXISTS (
          SELECT 1 FROM task_rules r
           WHERE r.id = task_occurrences.task_rule_id AND r.household_id = ?2
             AND r.recurrence_basis = 'once' AND r.title = ?3
        )`,
  ).bind(occurrenceId, householdId, expectedTitle).run();
  return result.meta.changes > 0;
}
