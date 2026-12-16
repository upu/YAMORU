import { D1ConflictError } from "../errors";
import type { OccurrenceWithRule } from "./shared";

export type RecurringOccurrenceUpdate = {
  assigneeUserId: string | null;
  dueAt: string;
  scheduledFor?: string;
  expectedSchedule?: { scheduledFor: string; dueAt: string };
};

function assertRecurringOccurrence(
  occurrence: OccurrenceWithRule,
  input: RecurringOccurrenceUpdate,
  nowIso: string,
): void {
  if (occurrence.status !== "pending") throw new D1ConflictError("Occurrence is not pending", "OCCURRENCE_NOT_PENDING");
  if (occurrence.recurrence_basis === "once") {
    throw new D1ConflictError(
      "Only recurring tasks can use recurring edit",
      "RECURRING_EDIT_REQUIRES_RECURRING",
    );
  }
  if (occurrence.scheduled_for === null || occurrence.due_at === null) {
    throw new D1ConflictError("Recurring occurrence must have a schedule");
  }
  if (input.dueAt <= nowIso) {
    throw new D1ConflictError("new_due_at must be in the future", "DUE_AT_NOT_IN_FUTURE");
  }
  if (input.scheduledFor !== undefined && input.scheduledFor > occurrence.scheduled_for) {
    throw new D1ConflictError("Schedule must be earlier", "SCHEDULE_NOT_EARLIER");
  }
  if (input.dueAt < (input.scheduledFor ?? occurrence.scheduled_for)) {
    throw new D1ConflictError(
      "new_due_at must not be before scheduled_for",
      "DUE_AT_BEFORE_SCHEDULED_FOR",
    );
  }
}

export async function validateRecurringEdit(
  db: D1Database, occurrence: OccurrenceWithRule, input: RecurringOccurrenceUpdate, nowIso: string,
) {
  const expected = input.expectedSchedule;
  if (expected && (expected.scheduledFor !== occurrence.scheduled_for || expected.dueAt !== occurrence.due_at)) {
    throw new D1ConflictError("Schedule has changed", "OCCURRENCE_NOT_PENDING");
  }
  assertRecurringOccurrence(occurrence, input, nowIso);
  if (input.scheduledFor === undefined || input.scheduledFor === occurrence.scheduled_for) return;
  const taken = await db.prepare(
    "SELECT 1 FROM task_occurrences WHERE household_id = ?1 AND task_rule_id = ?2 AND scheduled_for = ?3",
  ).bind(occurrence.household_id, occurrence.task_rule_id, input.scheduledFor).first();
  if (taken) throw new D1ConflictError("Schedule is taken", "OCCURRENCE_SCHEDULE_TAKEN");
}
