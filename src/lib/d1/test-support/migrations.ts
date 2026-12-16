// D1統合テスト(src/lib/d1/**/*.d1-test.ts)がスキーマを用意するための共通処理。
//
// 以前は各テストがmigration SQLのimportと文分割を独自に持っていたため、
// migrationを1本追加するたびに8ファイルのimportリストを直す必要があった(#276)。
// 適用順の正本をここに一つだけ置く。
//
// このファイルは"cloudflare:workers"を読み込まず、D1Databaseを引数で受け取る。
// そのためd1-test本体と違い、通常のtsconfig.jsonとeslintの型検査対象に収まる。

import initSql from "../../../../d1/migrations/0001_init.sql?raw";
import authInvitationClaimsSql from "../../../../d1/migrations/0002_auth_invitation_claims.sql?raw";
import preserveSupabaseAuditFieldsSql from "../../../../d1/migrations/0003_preserve_supabase_audit_fields.sql?raw";
import completionCorrectionsSql from "../../../../d1/migrations/0004_completion_corrections.sql?raw";
import managedItemClassificationSql from "../../../../d1/migrations/0005_managed_item_classification.sql?raw";
import propertyTaxItemTypeSql from "../../../../d1/migrations/0006_property_tax_item_type.sql?raw";
import managedItemKindLabelsSql from "../../../../d1/migrations/0007_managed_item_kind_labels.sql?raw";
import managedItemOptionalAttributesSql from "../../../../d1/migrations/0008_managed_item_optional_attributes.sql?raw";
import undatedOneTimeTodosSql from "../../../../d1/migrations/0009_undated_one_time_todos.sql?raw";
import monthlyDayMonthEndSql from "../../../../d1/migrations/0010_monthly_day_month_end.sql?raw";
import managedItemStartedOnSql from "../../../../d1/migrations/0011_managed_item_started_on.sql?raw";
import consumablesSql from "../../../../d1/migrations/0012_consumables.sql?raw";
import consumableStockStatusSql from "../../../../d1/migrations/0013_consumable_stock_status.sql?raw";
import retireOtherManagedItemKindSql from "../../../../d1/migrations/0014_retire_other_managed_item_kind.sql?raw";
import mergeServiceObligationKindsSql from "../../../../d1/migrations/0015_merge_service_obligation_kinds.sql?raw";
import intervalRecurrenceSql from "../../../../d1/migrations/0016_interval_recurrence.sql?raw";
import completionCalendarIntervalsSql from "../../../../d1/migrations/0017_completion_calendar_intervals.sql?raw";
import completionCalendarRolloutGuardSql from "../../../../d1/migrations/0018_completion_calendar_rollout_guard.sql?raw";
import recurringTodoEditSql from "../../../../d1/migrations/0019_recurring_todo_edit.sql?raw";
import consumableRefillsSql from "../../../../d1/migrations/0020_consumable_refills.sql?raw";
import calendarScheduleSpecsSql from "../../../../d1/migrations/0021_calendar_schedule_specs.sql?raw";
import monthlyWeekdayPositionsSql from "../../../../d1/migrations/0022_monthly_weekday_positions.sql?raw";
import yearlyNthWeekdaySql from "../../../../d1/migrations/0023_yearly_nth_weekday.sql?raw";
import managedItemTypeSuggestionsSql from "../../../../d1/migrations/0024_managed_item_type_suggestions.sql?raw";
import userConsumablePinsLegacySql from "../../../../d1/migrations/0025_user_consumable_favorites.sql?raw";
import userConsumablePinsSql from "../../../../d1/migrations/0026_user_consumable_pins.sql?raw";
import manualRecurrenceSql from "../../../../d1/migrations/0027_manual_recurrence.sql?raw";
import taskRuleNoteSql from "../../../../d1/migrations/0028_task_rule_note.sql?raw";
import managedItemTagsSql from "../../../../d1/migrations/0029_managed_item_tags.sql?raw";
import hardDeadlineSql from "../../../../d1/migrations/0030_occurrence_hard_deadline.sql?raw";
import oauthConnectionsSql from "../../../../d1/migrations/0031_oauth_connections.sql?raw";
import integrationOperationsSql from "../../../../d1/migrations/0033_integration_operations.sql?raw";

import conversationReadSql from "../../../../d1/migrations/0032_conversation_reads.sql?raw";
import attentionSql from "../../../../d1/migrations/0034_attention_candidates.sql?raw";
import notificationSql from "../../../../d1/migrations/0035_notification_settings.sql?raw";
import notificationIntervalsSql from "../../../../d1/migrations/0036_notification_candidate_intervals.sql?raw";
import stockHistorySql from "../../../../d1/migrations/0037_consumable_stock_history.sql?raw";
import integrationEditHistoryKeysSql from "../../../../d1/migrations/0038_integration_edit_history_keys.sql?raw";
import mcpLimitsSql from "../../../../d1/migrations/0039_integration_mcp_limits.sql?raw";
import notificationOutboxSql from "../../../../d1/migrations/0040_notification_outbox.sql?raw";
import notificationEventSubscriptionsSql from "../../../../d1/migrations/0041_notification_event_subscriptions.sql?raw";
import notificationOutboxSourcesSql from "../../../../d1/migrations/0042_notification_outbox_sources.sql?raw";
import notificationEventRecipientsSql from "../../../../d1/migrations/0043_notification_event_recipients.sql?raw";
import notificationEventBodyRetentionSql from "../../../../d1/migrations/0044_notification_event_body_retention.sql?raw";
import integrationCommandConfirmationSql from "../../../../d1/migrations/0045_integration_command_confirmation.sql?raw";
import notificationEventGroupsSql from "../../../../d1/migrations/0046_notification_event_groups.sql?raw";
import scheduleHistorySql from "../../../../d1/migrations/0049_occurrence_schedule_history.sql?raw";
import shoppingItemsSql from "../../../../d1/migrations/0048_shopping_items.sql?raw";
import notificationPollClaimsSql from "../../../../d1/migrations/0047_notification_poll_claims.sql?raw";

// d1/migrations/のファイル名と同じ順序。migrationを追加したらここへ足す。
const MIGRATIONS = [
  { name: "0001_init", sql: initSql },
  { name: "0002_auth_invitation_claims", sql: authInvitationClaimsSql },
  { name: "0003_preserve_supabase_audit_fields", sql: preserveSupabaseAuditFieldsSql },
  { name: "0004_completion_corrections", sql: completionCorrectionsSql },
  { name: "0005_managed_item_classification", sql: managedItemClassificationSql },
  { name: "0006_property_tax_item_type", sql: propertyTaxItemTypeSql },
  { name: "0007_managed_item_kind_labels", sql: managedItemKindLabelsSql },
  { name: "0008_managed_item_optional_attributes", sql: managedItemOptionalAttributesSql },
  { name: "0009_undated_one_time_todos", sql: undatedOneTimeTodosSql },
  { name: "0010_monthly_day_month_end", sql: monthlyDayMonthEndSql },
  { name: "0011_managed_item_started_on", sql: managedItemStartedOnSql },
  { name: "0012_consumables", sql: consumablesSql },
  { name: "0013_consumable_stock_status", sql: consumableStockStatusSql },
  { name: "0014_retire_other_managed_item_kind", sql: retireOtherManagedItemKindSql },
  { name: "0015_merge_service_obligation_kinds", sql: mergeServiceObligationKindsSql },
  { name: "0016_interval_recurrence", sql: intervalRecurrenceSql },
  { name: "0017_completion_calendar_intervals", sql: completionCalendarIntervalsSql },
  { name: "0018_completion_calendar_rollout_guard", sql: completionCalendarRolloutGuardSql },
  { name: "0019_recurring_todo_edit", sql: recurringTodoEditSql },
  { name: "0020_consumable_refills", sql: consumableRefillsSql },
  { name: "0021_calendar_schedule_specs", sql: calendarScheduleSpecsSql },
  { name: "0022_monthly_weekday_positions", sql: monthlyWeekdayPositionsSql },
  { name: "0023_yearly_nth_weekday", sql: yearlyNthWeekdaySql },
  { name: "0024_managed_item_type_suggestions", sql: managedItemTypeSuggestionsSql },
  { name: "0025_user_consumable_favorites", sql: userConsumablePinsLegacySql },
  { name: "0026_user_consumable_pins", sql: userConsumablePinsSql },
  { name: "0027_manual_recurrence", sql: manualRecurrenceSql },
  { name: "0028_task_rule_note", sql: taskRuleNoteSql },
  { name: "0029_managed_item_tags", sql: managedItemTagsSql },
  { name: "0030_occurrence_hard_deadline", sql: hardDeadlineSql },
  { name: "0031_oauth_connections", sql: oauthConnectionsSql },
  { name: "0032_conversation_reads", sql: conversationReadSql },
  { name: "0033_integration_operations", sql: integrationOperationsSql },
  { name: "0034_attention_candidates", sql: attentionSql },
  { name: "0035_notification_settings", sql: notificationSql },
  { name: "0036_notification_candidate_intervals", sql: notificationIntervalsSql },
  { name: "0037_consumable_stock_history", sql: stockHistorySql },
  { name: "0038_integration_edit_history_keys", sql: integrationEditHistoryKeysSql },
  { name: "0039_integration_mcp_limits", sql: mcpLimitsSql },
  { name: "0040_notification_outbox", sql: notificationOutboxSql },
  { name: "0041_notification_event_subscriptions", sql: notificationEventSubscriptionsSql },
  { name: "0042_notification_outbox_sources", sql: notificationOutboxSourcesSql },
  { name: "0043_notification_event_recipients", sql: notificationEventRecipientsSql },
  { name: "0044_notification_event_body_retention", sql: notificationEventBodyRetentionSql },
  { name: "0045_integration_command_confirmation", sql: integrationCommandConfirmationSql },
  { name: "0046_notification_event_groups", sql: notificationEventGroupsSql },
  { name: "0047_notification_poll_claims", sql: notificationPollClaimsSql },
  { name: "0048_shopping_items", sql: shoppingItemsSql },
  { name: "0049_occurrence_schedule_history", sql: scheduleHistorySql },
] as const;

export type MigrationName = (typeof MIGRATIONS)[number]["name"];

// db.batch()は文を1つずつ受け取るため、SQLを文へ分割する。CREATE TRIGGERの
// 本体は`;`を含み素朴な分割では途中で切れてしまうので、先にトリガーを丸ごと
// 取り出し、残りを`;`で分割してから末尾へ戻す。トリガーを持たないmigrationでは
// 取り出しが空振りし、単純な`;`分割と同じ結果になる。
function migrationStatements(sql: string): string[] {
  const withoutComments = sql
    .split("\n")
    .filter((line) => !line.trimStart().startsWith("--"))
    .join("\n");
  const triggers = [...withoutComments.matchAll(/CREATE TRIGGER[\s\S]*?END;/g)]
    .map(([statement]) => statement.trim());
  const regular = withoutComments
    .replaceAll(/CREATE TRIGGER[\s\S]*?END;/g, "")
    .split(";")
    .map((statement) => statement.trim())
    .filter(Boolean);
  return [...regular, ...triggers];
}

function sqlFor(name: MigrationName): string {
  const migration = MIGRATIONS.find((candidate) => candidate.name === name);
  if (migration === undefined) throw new Error(`未知のmigrationです: ${name}`);
  return migration.sql;
}

// 指定したmigrationを、渡された順に1本ずつ別のbatchで適用する。migrationごとに
// 分けるのは、そのmigrationのトリガーが同じmigrationの他の文より後、かつ次の
// migrationより前に作られる順序を保つため。
export async function applyMigrations(
  db: D1Database,
  names: readonly MigrationName[],
): Promise<void> {
  for (const name of names) {
    await db.batch(migrationStatements(sqlFor(name)).map((statement) => db.prepare(statement)));
  }
}

// 先頭からlastまで(lastを含む)を適用する。migration適用前の状態を用意して
// から次の1本を当てる、migration自体のテストで使う。
export async function applyMigrationsThrough(
  db: D1Database,
  last: MigrationName,
): Promise<void> {
  const index = MIGRATIONS.findIndex((candidate) => candidate.name === last);
  if (index < 0) throw new Error(`未知のmigrationです: ${last}`);
  await applyMigrations(db, MIGRATIONS.slice(0, index + 1).map((migration) => migration.name));
}

// 現在のスキーマを用意する。本番と同じ状態を前提に動作を確かめるテストは
// これを使い、適用範囲を各テストで持たない。
export async function applyAllMigrations(db: D1Database): Promise<void> {
  await applyMigrations(db, MIGRATIONS.map((migration) => migration.name));
}

// lastより後のmigrationを、残り全部まとめて適用する。migrationのテストは
// 対象migrationを当てた直後の状態を確かめるが、そのうえで現在のWorkerコード
// (src/lib/d1/)を呼ぶ確認は現在のschemaを前提にする。対象migrationの検証を
// 終えた後にこれを呼び、追加されたmigrationのぶんだけテストを直さずに済ませる。
export async function applyMigrationsAfter(
  db: D1Database,
  last: MigrationName,
): Promise<void> {
  const index = MIGRATIONS.findIndex((candidate) => candidate.name === last);
  if (index < 0) throw new Error(`未知のmigrationです: ${last}`);
  await applyMigrations(db, MIGRATIONS.slice(index + 1).map((migration) => migration.name));
}
