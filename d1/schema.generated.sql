-- Generated file. Do not edit directly.
-- Source of truth: d1/migrations/
-- Regenerate: npm run d1:schema:generate

-- table: activity_logs
CREATE TABLE "activity_logs" (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  task_occurrence_id TEXT NOT NULL,
  action TEXT NOT NULL,
  actor_user_id TEXT NOT NULL,
  performed_by_user_id TEXT,
  occurred_at TEXT NOT NULL,
  recorded_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  idempotency_key TEXT,
  next_task_occurrence_id TEXT,
  assignee_user_id TEXT,
  previous_due_at TEXT,
  new_due_at TEXT,
  previous_assignee_user_id TEXT,
  new_assignee_user_id TEXT, previous_scheduled_for TEXT, new_scheduled_for TEXT
  CHECK ((previous_scheduled_for IS NULL AND new_scheduled_for IS NULL)
    OR (action = 'postponed' AND previous_scheduled_for IS NOT NULL
        AND new_scheduled_for IS NOT NULL AND new_scheduled_for < previous_scheduled_for)),
  FOREIGN KEY (task_occurrence_id, household_id) REFERENCES "task_occurrences"(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (household_id, actor_user_id) REFERENCES household_members(household_id, user_id),
  FOREIGN KEY (household_id, performed_by_user_id) REFERENCES household_members(household_id, user_id),
  FOREIGN KEY (household_id, assignee_user_id) REFERENCES household_members(household_id, user_id),
  UNIQUE (household_id, idempotency_key),
  CHECK (action IN ('completed', 'completion_undone', 'postponed', 'skipped', 'assignee_changed')),
  CHECK ((action = 'completed') = (performed_by_user_id IS NOT NULL))
);

-- table: attention_candidates
CREATE TABLE attention_candidates (
 id TEXT PRIMARY KEY,
 household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
 occurrence_id TEXT,
 consumable_id TEXT,
 source_key TEXT NOT NULL,
 payload TEXT NOT NULL CHECK(json_valid(payload)),
 sort_key TEXT NOT NULL,
 revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0),
 generated_at TEXT NOT NULL,
 evaluated_on TEXT NOT NULL, first_detected_at TEXT,
 UNIQUE(household_id,source_key),
 CHECK((occurrence_id IS NOT NULL)+(consumable_id IS NOT NULL)=1),
 CHECK(source_key=CASE WHEN occurrence_id IS NOT NULL THEN 'todo_occurrence:'||occurrence_id ELSE 'consumable:'||consumable_id END),
 FOREIGN KEY(occurrence_id,household_id) REFERENCES task_occurrences(id,household_id) ON DELETE CASCADE,
 FOREIGN KEY(consumable_id,household_id) REFERENCES consumables(id,household_id) ON DELETE CASCADE
);

-- table: attention_changes
CREATE TABLE attention_changes (
 sequence INTEGER PRIMARY KEY AUTOINCREMENT,
 household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
 candidate_id TEXT NOT NULL,
 recorded_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

-- table: attention_guards
CREATE TABLE attention_guards (id TEXT PRIMARY KEY, valid INTEGER NOT NULL CHECK(valid=1));

-- table: attention_refresh
CREATE TABLE attention_refresh (
 household_id TEXT PRIMARY KEY REFERENCES households(id) ON DELETE CASCADE,
 epoch TEXT NOT NULL,
 version INTEGER NOT NULL,
 evaluated_on TEXT NOT NULL
);

-- table: completion_corrections
CREATE TABLE "completion_corrections" (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  task_occurrence_id TEXT NOT NULL,
  completed_activity_log_id TEXT NOT NULL REFERENCES "activity_logs"(id),
  actor_user_id TEXT NOT NULL,
  corrected_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  idempotency_key TEXT,
  previous_occurred_at TEXT NOT NULL,
  new_occurred_at TEXT,
  previous_performed_by_user_id TEXT,
  new_performed_by_user_id TEXT,
  FOREIGN KEY (task_occurrence_id, household_id) REFERENCES "task_occurrences"(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (household_id, actor_user_id) REFERENCES household_members(household_id, user_id),
  FOREIGN KEY (household_id, new_performed_by_user_id) REFERENCES household_members(household_id, user_id),
  UNIQUE (household_id, idempotency_key),
  CHECK (((new_occurred_at IS NOT NULL) + (new_performed_by_user_id IS NOT NULL)) = 1)
);

-- table: consumable_refills
CREATE TABLE consumable_refills (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  consumable_id TEXT NOT NULL,
  refilled_on TEXT NOT NULL,
  recorded_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE (id, household_id),
  FOREIGN KEY (consumable_id, household_id)
    REFERENCES consumables(id, household_id) ON DELETE CASCADE,
  CHECK (
    refilled_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
    AND date(refilled_on, '+0 days') = refilled_on
  )
);

-- table: consumable_stock_current
CREATE TABLE consumable_stock_current (
  record_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  consumable_id TEXT NOT NULL,
  latest_event_id TEXT NOT NULL,
  revision INTEGER NOT NULL,
  kind TEXT NOT NULL,
  occurred_on TEXT,
  occurred_at TEXT,
  stock_status TEXT NOT NULL,
  recorded_at TEXT NOT NULL,
  voided INTEGER NOT NULL CHECK(voided IN (0,1)),
  root_sequence INTEGER NOT NULL,
  UNIQUE(record_id,household_id,consumable_id),
  FOREIGN KEY(record_id,household_id,consumable_id) REFERENCES consumable_stock_events(id,household_id,consumable_id) ON DELETE CASCADE,
  FOREIGN KEY(latest_event_id,record_id,household_id,consumable_id) REFERENCES consumable_stock_events(id,record_id,household_id,consumable_id) ON DELETE CASCADE
);

-- table: consumable_stock_events
CREATE TABLE consumable_stock_events (
  sequence INTEGER PRIMARY KEY AUTOINCREMENT,
  id TEXT NOT NULL UNIQUE,
  record_id TEXT NOT NULL,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  consumable_id TEXT NOT NULL,
  kind TEXT NOT NULL CHECK(kind IN ('observation','refill','state_snapshot')),
  action TEXT NOT NULL CHECK(action IN ('created','corrected','voided')),
  revision INTEGER NOT NULL CHECK(revision >= 0),
  previous_event_id TEXT UNIQUE,
  refill_id TEXT,
  occurred_on TEXT,
  occurred_at TEXT,
  stock_status TEXT NOT NULL CHECK(stock_status IN ('available','low','out')),
  recorded_at TEXT NOT NULL,
  actor_user_id TEXT REFERENCES users(id) ON DELETE SET NULL,
  performer_user_id TEXT REFERENCES users(id) ON DELETE SET NULL,
  source TEXT NOT NULL CHECK(source IN ('unknown','web','integration')),
  idempotency_key TEXT,
  request_hash TEXT,
  result TEXT CHECK(result IS NULL OR json_valid(result)),
  UNIQUE(id,household_id,consumable_id),
  UNIQUE(id,household_id,consumable_id,kind),
  UNIQUE(id,record_id,household_id,consumable_id),
  UNIQUE(record_id,revision),
  UNIQUE(household_id,idempotency_key),
  FOREIGN KEY(consumable_id,household_id) REFERENCES consumables(id,household_id) ON DELETE CASCADE,
  FOREIGN KEY(record_id,household_id,consumable_id,kind) REFERENCES consumable_stock_events(id,household_id,consumable_id,kind) ON DELETE CASCADE,
  FOREIGN KEY(previous_event_id,record_id,household_id,consumable_id) REFERENCES consumable_stock_events(id,record_id,household_id,consumable_id),
  FOREIGN KEY(refill_id,household_id,consumable_id) REFERENCES consumable_refills(id,household_id,consumable_id) ON DELETE CASCADE,
  CHECK((action='created' AND revision=0 AND previous_event_id IS NULL AND record_id=id)
     OR (action<>'created' AND revision>0 AND previous_event_id IS NOT NULL AND record_id<>id)),
  CHECK((kind='state_snapshot' AND action='created' AND occurred_on IS NULL AND occurred_at IS NULL AND refill_id IS NULL)
     OR (kind IN ('observation','refill') AND occurred_on IS NOT NULL)),
  CHECK((kind='refill' AND refill_id IS NOT NULL AND stock_status='available') OR (kind<>'refill' AND refill_id IS NULL)),
  CHECK(action='voided' OR source='unknown' OR occurred_on IS NULL OR (occurred_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' AND date(occurred_on,'+0 days') IS NOT NULL AND date(occurred_on,'+0 days')=occurred_on)),
  CHECK(action='voided' OR source='unknown' OR occurred_at IS NULL OR (strftime('%Y-%m-%dT%H:%M:%fZ',occurred_at) IS NOT NULL AND strftime('%Y-%m-%dT%H:%M:%fZ',occurred_at)=occurred_at AND date(occurred_at,'+9 hours')=occurred_on)),
  CHECK(source='unknown' OR (strftime('%Y-%m-%dT%H:%M:%fZ',recorded_at) IS NOT NULL AND strftime('%Y-%m-%dT%H:%M:%fZ',recorded_at)=recorded_at)),
  CHECK((idempotency_key IS NULL)=(request_hash IS NULL))
);

-- table: consumable_stock_heads
CREATE TABLE consumable_stock_heads (
  consumable_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  record_id TEXT NOT NULL,
  FOREIGN KEY(consumable_id,household_id) REFERENCES consumables(id,household_id) ON DELETE CASCADE,
  FOREIGN KEY(record_id,household_id,consumable_id) REFERENCES consumable_stock_current(record_id,household_id,consumable_id) ON DELETE CASCADE
);

-- table: consumable_stock_write_guards
CREATE TABLE consumable_stock_write_guards (
  consumable_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  valid INTEGER NOT NULL CHECK(valid=1),
  FOREIGN KEY(consumable_id,household_id) REFERENCES consumables(id,household_id) ON DELETE CASCADE
);

-- table: consumables
CREATE TABLE consumables (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  note TEXT,
  product_code TEXT,
  external_url TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')), stock_status TEXT NOT NULL DEFAULT 'available'
  CHECK (stock_status IN ('available', 'low', 'out')), stock_revision INTEGER NOT NULL DEFAULT 0 CHECK(stock_revision >= 0),
  UNIQUE (id, household_id),
  CHECK (name = trim(name) AND length(name) BETWEEN 1 AND 100),
  CHECK (note IS NULL OR (note = trim(note) AND length(note) BETWEEN 1 AND 1000)),
  CHECK (product_code IS NULL OR (product_code = trim(product_code) AND length(product_code) BETWEEN 1 AND 200)),
  CHECK (external_url IS NULL OR (
    external_url = trim(external_url)
    AND length(external_url) BETWEEN 1 AND 2048
    AND (external_url GLOB 'http://*' OR external_url GLOB 'https://*')
  ))
);

-- table: entity_aliases
CREATE TABLE entity_aliases (
 id TEXT PRIMARY KEY,
 household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
 managed_item_id TEXT,
 todo_rule_id TEXT,
 todo_occurrence_id TEXT,
 consumable_id TEXT,
 alias TEXT NOT NULL CHECK(alias = trim(alias) AND length(alias) BETWEEN 1 AND 100),
 created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
 CHECK((managed_item_id IS NOT NULL)+(todo_rule_id IS NOT NULL)+(todo_occurrence_id IS NOT NULL)+(consumable_id IS NOT NULL)=1),
 FOREIGN KEY(managed_item_id,household_id) REFERENCES managed_items(id,household_id) ON DELETE CASCADE,
 FOREIGN KEY(todo_rule_id,household_id) REFERENCES task_rules(id,household_id) ON DELETE CASCADE,
 FOREIGN KEY(todo_occurrence_id,household_id) REFERENCES task_occurrences(id,household_id) ON DELETE CASCADE,
 FOREIGN KEY(consumable_id,household_id) REFERENCES consumables(id,household_id) ON DELETE CASCADE
);

-- table: external_links
CREATE TABLE external_links (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  managed_item_id TEXT NOT NULL,
  url TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  FOREIGN KEY (managed_item_id, household_id) REFERENCES managed_items(id, household_id) ON DELETE CASCADE,
  CHECK (url = trim(url) AND length(url) BETWEEN 1 AND 2048 AND (url GLOB 'http://*' OR url GLOB 'https://*'))
);

-- table: household_invitations
CREATE TABLE household_invitations (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  invited_email TEXT NOT NULL COLLATE NOCASE,
  token_hash TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL DEFAULT 'pending',
  created_by_user_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  expires_at TEXT NOT NULL,
  cancelled_at TEXT,
  accepted_at TEXT,
  accepted_by_user_id TEXT,
  replaced_at TEXT, replaced_by_invitation_id TEXT,
  FOREIGN KEY (household_id, created_by_user_id) REFERENCES household_members(household_id, user_id),
  FOREIGN KEY (household_id, accepted_by_user_id) REFERENCES household_members(household_id, user_id),
  CHECK (status IN ('pending', 'cancelled', 'accepted', 'replaced')),
  CHECK (invited_email = lower(trim(invited_email)) AND length(invited_email) BETWEEN 3 AND 320),
  CHECK (expires_at > created_at)
);

-- table: household_members
CREATE TABLE household_members (
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')), source_id TEXT,
  PRIMARY KEY (household_id, user_id),
  UNIQUE (user_id)
);

-- table: household_read_versions
CREATE TABLE household_read_versions (
 household_id TEXT PRIMARY KEY REFERENCES households(id) ON DELETE CASCADE,
 epoch TEXT NOT NULL DEFAULT (lower(hex(randomblob(16)))),
 version INTEGER NOT NULL DEFAULT 1 CHECK(version > 0),
 changed_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

-- table: households
CREATE TABLE households (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  CHECK (name = trim(name) AND length(name) BETWEEN 1 AND 100)
);

-- table: integration_mcp_commit_leases
CREATE TABLE integration_mcp_commit_leases (
  connection_id TEXT NOT NULL REFERENCES oauth_connections(id) ON DELETE CASCADE,
  slot INTEGER NOT NULL CHECK(slot IN (0,1)),
  lease_id TEXT NOT NULL UNIQUE,
  expires_at INTEGER NOT NULL,
  PRIMARY KEY(connection_id,slot)
);

-- table: integration_mcp_rate_windows
CREATE TABLE integration_mcp_rate_windows (
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  bucket TEXT NOT NULL CHECK(bucket IN ('read','prepare','commit')),
  window_start INTEGER NOT NULL,
  request_count INTEGER NOT NULL CHECK(request_count > 0),
  PRIMARY KEY(user_id,bucket,window_start)
);

-- table: integration_operations
CREATE TABLE integration_operations (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  client_id TEXT NOT NULL REFERENCES oauth_clients(id),
  connection_id TEXT NOT NULL REFERENCES oauth_connections(id) ON DELETE CASCADE,
  -- クライアントが一つの操作につき一度だけ生成するUUID。通信の再試行でも
  -- 同じ値を送る。一意性は接続ごとに保証する(接続は本人・家庭・clientを含む)。
  operation_id TEXT NOT NULL,
  -- commandの種類はアプリ側で検証する。後続のcommandを追加するたびに
  -- CHECK制約を作り直さなくて済むよう、ここでは列挙しない。
  command TEXT NOT NULL,
  -- 最初のprepare要求(command・対象・payload)の正規化JSONのSHA-256。
  -- 同じoperation_idの再prepareが同じ内容かを照合する。
  request_hash TEXT NOT NULL,
  -- 確定した操作内容(command・対象・正規化payload・参照revision)のSHA-256。
  fingerprint TEXT NOT NULL,
  preview_id TEXT NOT NULL UNIQUE,
  -- 「今」や「昨日」をprepare時に絶対値へ固定した正規化command(JSON)。
  normalized_command TEXT NOT NULL,
  -- previewを作ったときの家庭の世代(0032のhousehold_read_versions、YDR-053)。
  -- commitのbatchは最初の文でこの世代が変わっていないことを確かめ、変わって
  -- いればbatch全体を取り消す。家族による無関係な更新でも再確認になる保守的な方式。
  revision_epoch TEXT NOT NULL,
  revision_version INTEGER NOT NULL,
  -- 利用者へ示した差分と次回への影響(JSON)。commit時に同じ内容を
  -- 計算し直し、変わっていればstale_previewとして実行しない。
  preview TEXT NOT NULL,
  status TEXT NOT NULL,
  -- rejected / expiredの理由コード(conversation-integration.md 5節)。
  reason_code TEXT,
  -- 拒否したときに返した詳細(field_errors・current_state、JSON)。同じ操作IDの
  -- 再送やoperation_getにも、最初の応答と同じ内容を返すために保存する。
  reason_detail TEXT,
  -- 業務側の記録(activity_logs・completion_corrections)へ渡した
  -- idempotency_keyの元。受付記録と業務の履歴をこの値で結び付ける。
  business_key TEXT NOT NULL UNIQUE,
  -- 成功時の結果(JSON)。再送には保存したこの値を返し、再実行しない。
  result TEXT,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  resolved_at TEXT, subject_key TEXT, meaningful_digest TEXT, supersedes_operation_id TEXT
  REFERENCES integration_operations(id) ON DELETE SET NULL, baseline_operation_id TEXT
  REFERENCES integration_operations(id) ON DELETE SET NULL, confirmation_state TEXT NOT NULL DEFAULT 'not_needed'
  CHECK (confirmation_state IN ('not_needed', 'required')), confirmation_reason_codes TEXT
  CHECK (confirmation_reason_codes IS NULL OR json_valid(confirmation_reason_codes)), confirmation_status TEXT
  CHECK (confirmation_status IS NULL OR confirmation_status IN ('pending', 'approved', 'denied')), confirmation_decided_at TEXT,
  UNIQUE (connection_id, operation_id),
  CHECK (status IN ('prepared', 'succeeded', 'rejected', 'expired')),
  CHECK (length(operation_id) = 36),
  CHECK (length(command) BETWEEN 1 AND 64),
  CHECK (json_valid(normalized_command) AND json_valid(preview)),
  CHECK (result IS NULL OR json_valid(result)),
  CHECK (reason_detail IS NULL OR (reason_code IS NOT NULL AND json_valid(reason_detail))),
  CHECK ((status = 'prepared') = (resolved_at IS NULL)),
  CHECK ((status IN ('rejected', 'expired')) = (reason_code IS NOT NULL)),
  CHECK (status <> 'succeeded' OR result IS NOT NULL),
  CHECK (expires_at > created_at)
);

-- table: invitation_claims
CREATE TABLE invitation_claims (
  id TEXT PRIMARY KEY,
  invitation_id TEXT NOT NULL REFERENCES household_invitations(id) ON DELETE CASCADE,
  claim_secret_hash TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  CHECK (expires_at > created_at)
);

-- table: managed_item_classifications
CREATE TABLE managed_item_classifications (
  managed_item_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  kind_code TEXT NOT NULL REFERENCES managed_item_kinds(code),
  item_type_code TEXT,
  custom_item_type TEXT,
  FOREIGN KEY (managed_item_id, household_id) REFERENCES managed_items(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (item_type_code, kind_code) REFERENCES managed_item_type_presets(code, kind_code),
  CHECK (item_type_code IS NULL OR custom_item_type IS NULL),
  CHECK (custom_item_type IS NULL OR (custom_item_type = trim(custom_item_type) AND length(custom_item_type) BETWEEN 1 AND 50))
);

-- table: managed_item_consumables
CREATE TABLE managed_item_consumables (
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  managed_item_id TEXT NOT NULL,
  consumable_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (managed_item_id, consumable_id),
  FOREIGN KEY (managed_item_id, household_id)
    REFERENCES managed_items(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (consumable_id, household_id)
    REFERENCES consumables(id, household_id) ON DELETE CASCADE
);

-- table: managed_item_kinds
CREATE TABLE managed_item_kinds (
  code TEXT PRIMARY KEY,
  label TEXT NOT NULL,
  sort_order INTEGER NOT NULL UNIQUE,
  is_active INTEGER NOT NULL DEFAULT 1,
  legacy_kind TEXT NOT NULL,
  CHECK (code = trim(code) AND length(code) BETWEEN 1 AND 50),
  CHECK (label = trim(label) AND length(label) BETWEEN 1 AND 50),
  CHECK (is_active IN (0, 1)),
  CHECK (legacy_kind IN ('pet_supplies', 'appliance', 'housing_equipment', 'contract', 'other'))
);

-- table: managed_item_tags
CREATE TABLE managed_item_tags (
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  managed_item_id TEXT NOT NULL,
  tag_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (managed_item_id, tag_id),
  FOREIGN KEY (managed_item_id, household_id)
    REFERENCES managed_items(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (tag_id, household_id)
    REFERENCES tags(id, household_id) ON DELETE CASCADE
);

-- table: managed_item_type_presets
CREATE TABLE managed_item_type_presets (
  code TEXT PRIMARY KEY,
  kind_code TEXT NOT NULL REFERENCES managed_item_kinds(code),
  label TEXT NOT NULL,
  sort_order INTEGER NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  legacy_kind TEXT NOT NULL,
  UNIQUE (code, kind_code),
  UNIQUE (kind_code, sort_order),
  CHECK (code = trim(code) AND length(code) BETWEEN 1 AND 50),
  CHECK (label = trim(label) AND length(label) BETWEEN 1 AND 50),
  CHECK (is_active IN (0, 1)),
  CHECK (legacy_kind IN ('pet_supplies', 'appliance', 'housing_equipment', 'contract', 'other'))
);

-- table: managed_item_type_suggestions
CREATE TABLE managed_item_type_suggestions (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  -- 提案を求めたときに選択されていた大分類。次回提案では同じ大分類の履歴
  -- だけを使う(プリセットの詳しい種類が大分類で絞られるのと同じ見え方)。
  kind_code TEXT NOT NULL,
  -- 提案の手がかりにした、入力中の管理対象名。AIへ送ったのと同じ最小限の
  -- 文脈だけを残し、メモや外部リンクは保存しない。
  item_name TEXT NOT NULL,
  -- 実際に画面へ出した候補のJSON配列(文字列の配列)。採用・修正の判定は
  -- この配列との突き合わせで行う。
  suggested_labels TEXT NOT NULL,
  adopted_label TEXT,
  adoption_kind TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  adopted_at TEXT,
  -- idだけで一意だが、他の家庭スコープのテーブル(task_rules、consumables、
  -- task_rule_schedulesなど)と同じく複合UNIQUEを置く。子テーブルから
  -- (id, household_id)への複合外部キーを張れる形を、後からのテーブル再作成
  -- なしで保てるようにするためである(SQLiteの複合外部キーは参照先の
  -- UNIQUE索引を要求する)。
  UNIQUE (id, household_id),
  CHECK (adoption_kind IS NULL OR adoption_kind IN ('ai_suggestion', 'corrected')),
  -- 採用結果は3列そろって入るか、3列とも入らないかのどちらかにする。
  -- 「採用された種類が分からないのに採用済み」という中途半端な行を作らない。
  CHECK ((adoption_kind IS NULL) = (adopted_label IS NULL)),
  CHECK ((adoption_kind IS NULL) = (adopted_at IS NULL))
);

-- table: managed_items
CREATE TABLE managed_items (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  kind TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')), note TEXT
  CHECK (note IS NULL OR (note = trim(note) AND length(note) BETWEEN 1 AND 1000)), product_info TEXT
  CHECK (product_info IS NULL OR (product_info = trim(product_info) AND length(product_info) BETWEEN 1 AND 200)), purchased_on TEXT
  CHECK (purchased_on IS NULL
    OR purchased_on GLOB '[0-9][0-9][0-9][0-9]'
    OR purchased_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]'
    OR purchased_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'), started_on TEXT
  CHECK (started_on IS NULL
    OR started_on GLOB '[0-9][0-9][0-9][0-9]'
    OR started_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]'
    OR started_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  UNIQUE (id, household_id),
  CHECK (name = trim(name) AND length(name) BETWEEN 1 AND 100),
  CHECK (kind IN ('pet_supplies', 'appliance', 'housing_equipment', 'contract', 'other'))
);

-- table: notification_controls
CREATE TABLE notification_controls (
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  candidate_id TEXT NOT NULL,
  muted INTEGER NOT NULL CHECK(muted IN (0,1)),
  snoozed_until TEXT,
  updated_at TEXT NOT NULL,
  revision INTEGER NOT NULL DEFAULT 1,
  idempotency_key TEXT UNIQUE,
  PRIMARY KEY(household_id,user_id,candidate_id),
  FOREIGN KEY(candidate_id,household_id) REFERENCES attention_candidates(id,household_id) ON DELETE CASCADE
);

-- table: notification_delivery_history
CREATE TABLE notification_delivery_history (
  sequence INTEGER PRIMARY KEY AUTOINCREMENT,
  delivery_id TEXT NOT NULL,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  candidate_id TEXT NOT NULL,
  candidate_name TEXT NOT NULL,
  outcome TEXT NOT NULL CHECK(outcome IN ('accepted','reported','unknown','failed','deferred','cancelled','suppressed')),
  reason TEXT,
  recorded_at TEXT NOT NULL,
  UNIQUE(delivery_id,candidate_id),
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE
);

-- table: notification_delivery_marks
CREATE TABLE notification_delivery_marks (
  delivery_id TEXT NOT NULL,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  candidate_id TEXT NOT NULL,
  outcome TEXT NOT NULL CHECK(outcome IN ('accepted','reported','unknown')),
  recorded_at TEXT NOT NULL,
  PRIMARY KEY(delivery_id,candidate_id),
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE,
  FOREIGN KEY(candidate_id,household_id) REFERENCES attention_candidates(id,household_id) ON DELETE CASCADE
);

-- table: notification_event_batches
CREATE TABLE notification_event_batches (
  delivery_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  event_id TEXT NOT NULL UNIQUE,
  body TEXT CHECK(body IS NULL OR (json_valid(body) AND length(CAST(body AS BLOB))<=262144)),
  frozen_at TEXT NOT NULL, terminal_at TEXT,
  FOREIGN KEY(delivery_id,household_id,user_id,connection_id)
    REFERENCES notification_outbox(delivery_id,household_id,user_id,connection_id) ON DELETE CASCADE,
  UNIQUE(delivery_id,household_id,user_id,connection_id)
);

-- table: notification_event_group_claims
CREATE TABLE notification_event_group_claims (
  delivery_id TEXT NOT NULL,
  subscription_id TEXT NOT NULL,
  group_id TEXT NOT NULL,
  PRIMARY KEY(delivery_id,subscription_id),
  FOREIGN KEY(group_id,delivery_id,subscription_id)
    REFERENCES notification_event_group_items(group_id,delivery_id,subscription_id) ON DELETE CASCADE
);

-- table: notification_event_group_items
CREATE TABLE notification_event_group_items (
  group_id TEXT NOT NULL,
  delivery_id TEXT NOT NULL,
  subscription_id TEXT NOT NULL,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  lifecycle TEXT NOT NULL,
  PRIMARY KEY(group_id,delivery_id,subscription_id),
  FOREIGN KEY(group_id,subscription_id,household_id,user_id,connection_id,lifecycle)
    REFERENCES notification_event_groups(id,subscription_id,household_id,user_id,connection_id,lifecycle) ON DELETE CASCADE,
  FOREIGN KEY(delivery_id,subscription_id,household_id,user_id,connection_id,lifecycle)
    REFERENCES notification_event_recipients(delivery_id,subscription_id,household_id,user_id,connection_id,lifecycle) ON DELETE CASCADE
);

-- table: notification_event_groups
CREATE TABLE notification_event_groups (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  subscription_id TEXT NOT NULL,
  lifecycle TEXT NOT NULL CHECK(length(lifecycle)=32),
  event_id TEXT NOT NULL UNIQUE,
  body TEXT CHECK(body IS NULL OR (json_valid(body) AND length(CAST(body AS BLOB))<=262144)),
  item_count INTEGER NOT NULL CHECK(item_count BETWEEN 1 AND 50),
  state TEXT NOT NULL DEFAULT 'pending' CHECK(state IN ('pending','sending','retry_wait','accepted','unknown','failed','cancelled')),
  attempt_token TEXT,
  attempt_expires_at TEXT,
  next_attempt_at TEXT NOT NULL,
  revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0),
  frozen_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  terminal_at TEXT,
  reason TEXT,
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE,
  UNIQUE(id,subscription_id,household_id,user_id,connection_id,lifecycle),
  CHECK((state='sending')=(attempt_token IS NOT NULL)),
  CHECK((state='sending')=(attempt_expires_at IS NOT NULL)),
  CHECK((state IN ('accepted','unknown','failed','cancelled'))=(terminal_at IS NOT NULL)),
  CHECK(body IS NOT NULL OR terminal_at IS NOT NULL)
);

-- table: notification_event_recipients
CREATE TABLE notification_event_recipients (
  delivery_id TEXT NOT NULL,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  subscription_id TEXT NOT NULL,
  lifecycle TEXT NOT NULL CHECK(length(lifecycle)=32),
  state TEXT NOT NULL DEFAULT 'pending' CHECK(state IN ('pending','sending','retry_wait','accepted','unknown','failed','cancelled')),
  attempts INTEGER NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 8),
  attempt_token TEXT,
  next_attempt_at TEXT NOT NULL,
  first_sent_at TEXT,
  updated_at TEXT NOT NULL,
  reason TEXT,
  PRIMARY KEY(delivery_id,subscription_id),
  FOREIGN KEY(delivery_id,household_id,user_id,connection_id)
    REFERENCES notification_event_batches(delivery_id,household_id,user_id,connection_id) ON DELETE CASCADE,
  CHECK((state='sending')=(attempt_token IS NOT NULL))
);

-- table: notification_event_subscriptions
CREATE TABLE notification_event_subscriptions (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  event_name TEXT NOT NULL CHECK(event_name='attention.ready'),
  filters TEXT NOT NULL CHECK(json_valid(filters) AND json_type(filters)='object' AND length(filters)<=24000),
  callback_origin TEXT NOT NULL CHECK(length(callback_origin)<=300),
  callback_hash TEXT NOT NULL CHECK(length(callback_hash)=64),
  key_fingerprint TEXT CHECK(length(key_fingerprint)=64),
  provider_id TEXT CHECK(length(provider_id) BETWEEN 1 AND 100),
  encrypted_destination TEXT CHECK(encrypted_destination IS NULL OR (length(encrypted_destination) BETWEEN 1 AND 8192 AND substr(encrypted_destination,1,3)='v1.')),
  state TEXT NOT NULL CHECK(state IN ('active','revoked','expired')),
  revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0),
  verified_at TEXT,
  expires_at TEXT NOT NULL,
  stopped_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL, lifecycle TEXT NOT NULL DEFAULT '' CHECK(length(lifecycle) IN (0,32)),
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE,
  CHECK((state='active')=(encrypted_destination IS NOT NULL)),
  CHECK((state='active')=(stopped_at IS NULL)),
  CHECK(state<>'active' OR (key_fingerprint IS NOT NULL AND provider_id IS NOT NULL AND verified_at IS NOT NULL AND expires_at>verified_at))
);

-- table: notification_outbox
CREATE TABLE notification_outbox (
  delivery_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  candidate_id TEXT NOT NULL,
  candidate_name TEXT NOT NULL,
  state TEXT NOT NULL CHECK(state IN ('pending','leased','sending','retry_wait','accepted','reported','unknown','failed','cancelled','suppressed')),
  next_attempt_at TEXT NOT NULL,
  attempts INTEGER NOT NULL DEFAULT 0 CHECK(attempts BETWEEN 0 AND 8),
  revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0),
  lease_token TEXT,
  lease_expires_at TEXT,
  first_sent_at TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  reason TEXT,
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE,
  CHECK((lease_token IS NULL)=(lease_expires_at IS NULL)),
  CHECK((state IN ('leased','sending'))=(lease_token IS NOT NULL))
);

-- table: notification_outbox_sources
CREATE TABLE notification_outbox_sources (
  delivery_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  kind TEXT NOT NULL CHECK(kind IN ('todo_occurrence','consumable')),
  entity_id TEXT NOT NULL,
  todo_rule_id TEXT,
  created_at TEXT NOT NULL,
  terminal_at TEXT,
  FOREIGN KEY(delivery_id,household_id,user_id,connection_id)
    REFERENCES notification_outbox(delivery_id,household_id,user_id,connection_id) ON DELETE CASCADE,
  CHECK((kind='todo_occurrence')=(todo_rule_id IS NOT NULL))
);

-- table: notification_poll_claim_items
CREATE TABLE notification_poll_claim_items (
  claim_id TEXT NOT NULL,
  delivery_id TEXT NOT NULL UNIQUE,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  PRIMARY KEY(claim_id,delivery_id),
  FOREIGN KEY(claim_id,household_id,user_id,connection_id) REFERENCES notification_poll_claims(id,household_id,user_id,connection_id) ON DELETE CASCADE,
  FOREIGN KEY(delivery_id,household_id,user_id,connection_id) REFERENCES notification_outbox(delivery_id,household_id,user_id,connection_id) ON DELETE CASCADE
);

-- table: notification_poll_claims
CREATE TABLE notification_poll_claims (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  connection_id TEXT NOT NULL,
  state TEXT NOT NULL CHECK(state IN ('claimed','reported','unknown','empty')),
  item_count INTEGER NOT NULL CHECK(item_count BETWEEN 0 AND 50),
  lease_token TEXT,
  lease_expires_at TEXT,
  revision INTEGER NOT NULL DEFAULT 1 CHECK(revision>0),
  idempotency_key TEXT NOT NULL UNIQUE,
  created_at TEXT NOT NULL,
  terminal_at TEXT,
  result TEXT CHECK(result IS NULL OR json_valid(result)),
  UNIQUE(id,household_id,user_id,connection_id),
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE,
  CHECK((state='empty')=(item_count=0)),
  CHECK((state='empty')=(lease_token IS NULL)),
  CHECK((lease_token IS NULL)=(lease_expires_at IS NULL)),
  CHECK(lease_expires_at IS NULL OR lease_expires_at>created_at),
  CHECK((state='claimed')=(terminal_at IS NULL)),
  CHECK((state IN ('reported','unknown'))=(result IS NOT NULL))
);

-- table: notification_scheduler_progress
CREATE TABLE notification_scheduler_progress (
  connection_id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  source_epoch TEXT NOT NULL DEFAULT '',
  source_version INTEGER NOT NULL DEFAULT -1,
  source_day TEXT NOT NULL DEFAULT '',
  source_after TEXT NOT NULL DEFAULT '',
  candidate_after TEXT NOT NULL DEFAULT '',
  outbox_after TEXT NOT NULL DEFAULT '',
  next_run_at TEXT NOT NULL,
  lease_token TEXT,
  lease_expires_at TEXT,
  last_success_at TEXT,
  last_error TEXT CHECK(last_error IN ('conflict','unavailable')),
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE,
  CHECK((lease_token IS NULL)=(lease_expires_at IS NULL))
);

-- table: notification_settings
CREATE TABLE notification_settings (
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  connection_id TEXT,
  settings TEXT NOT NULL CHECK(json_valid(settings)),
  revision INTEGER NOT NULL CHECK(revision > 0),
  updated_at TEXT NOT NULL,
  idempotency_key TEXT UNIQUE,
  PRIMARY KEY(household_id,user_id),
  FOREIGN KEY(connection_id,household_id,user_id) REFERENCES oauth_connections(id,household_id,user_id) ON DELETE CASCADE
);

-- table: oauth_authorization_codes
CREATE TABLE oauth_authorization_codes (
  code_hash TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  client_id TEXT NOT NULL REFERENCES oauth_clients(id),
  -- 同意画面に表示したクライアント名。交換までにCIMDが更新されても、
  -- 利用者が同意した名前を接続へ引き継ぐ。
  client_name TEXT NOT NULL,
  scopes TEXT NOT NULL,
  redirect_uri TEXT NOT NULL,
  resource TEXT NOT NULL,
  code_challenge TEXT NOT NULL,
  code_challenge_method TEXT NOT NULL,
  -- 同意した時点のusers.session_version。交換までにパスワードが変わったら、
  -- このcodeからは接続を作らない。
  user_session_version INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  consumed_at TEXT,
  -- 消費済みのcodeが再び提示された時刻。これがあるcodeからは接続を作らない
  -- (同時に交換された場合に、後から接続が作られるのも防ぐ)。
  replayed_at TEXT,
  connection_id TEXT REFERENCES oauth_connections(id) ON DELETE CASCADE,
  CHECK (length(client_name) BETWEEN 1 AND 100),
  CHECK (code_challenge_method = 'S256'),
  CHECK (length(code_challenge) BETWEEN 43 AND 128),
  CHECK (expires_at > created_at)
);

-- table: oauth_clients
CREATE TABLE oauth_clients (
  id TEXT PRIMARY KEY,
  client_name TEXT NOT NULL,
  client_uri TEXT,
  redirect_uris TEXT NOT NULL,
  metadata_fetched_at TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  CHECK (id LIKE 'https://%' AND length(id) <= 2048),
  CHECK (length(client_name) BETWEEN 1 AND 100),
  CHECK (json_valid(redirect_uris) AND json_type(redirect_uris) = 'array')
);

-- table: oauth_connections
CREATE TABLE oauth_connections (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  client_id TEXT NOT NULL REFERENCES oauth_clients(id),
  -- 同意画面に表示したクライアント名。後でCIMDが変わっても、利用者が
  -- 同意した時点の表示を接続管理画面で確認できるよう写しておく。
  client_name TEXT NOT NULL,
  scopes TEXT NOT NULL,
  resource TEXT NOT NULL,
  issuer TEXT NOT NULL,
  -- 接続を作った時点のusers.session_version。
  user_session_version INTEGER NOT NULL,
  created_at TEXT NOT NULL,
  -- 最後に発行したrefresh tokenの期限。これを過ぎた接続は再接続が必要。
  expires_at TEXT NOT NULL,
  last_used_at TEXT,
  revoked_at TEXT,
  revoked_reason TEXT,
  CHECK (length(client_name) BETWEEN 1 AND 100),
  CHECK (length(scopes) BETWEEN 1 AND 200),
  CHECK (expires_at > created_at),
  CHECK (
    revoked_reason IS NULL
    OR revoked_reason IN (
      'user_revoked', 'client_revoked', 'membership_changed', 'credentials_changed', 'token_reuse_detected'
    )
  ),
  CHECK ((revoked_at IS NULL) = (revoked_reason IS NULL))
);

-- table: oauth_tokens
CREATE TABLE oauth_tokens (
  token_hash TEXT PRIMARY KEY,
  connection_id TEXT NOT NULL REFERENCES oauth_connections(id) ON DELETE CASCADE,
  kind TEXT NOT NULL,
  scopes TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  rotated_at TEXT,
  CHECK (kind IN ('access', 'refresh')),
  CHECK (kind = 'refresh' OR rotated_at IS NULL),
  CHECK (expires_at > created_at)
);

-- table: profiles
CREATE TABLE profiles (
  user_id TEXT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  nickname TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  CHECK (nickname = trim(nickname) AND length(nickname) BETWEEN 1 AND 20)
);

-- table: shopping_items
CREATE TABLE shopping_items (
  id TEXT PRIMARY KEY NOT NULL,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (name = trim(name) AND length(name) BETWEEN 1 AND 100),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'bought', 'withdrawn')),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  resolved_at TEXT,
  CHECK ((status = 'pending') = (resolved_at IS NULL))
);

-- table: tags
CREATE TABLE tags (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  name TEXT NOT NULL COLLATE NOCASE,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE (id, household_id),
  UNIQUE (household_id, name),
  CHECK (name = trim(name) AND length(name) BETWEEN 1 AND 30)
);

-- table: task_deadline_changes
CREATE TABLE task_deadline_changes (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  task_occurrence_id TEXT NOT NULL,
  actor_user_id TEXT NOT NULL,
  previous_date TEXT,
  new_date TEXT,
  recorded_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')), idempotency_key TEXT,
  FOREIGN KEY(task_occurrence_id, household_id) REFERENCES task_occurrences(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY(household_id, actor_user_id) REFERENCES household_members(household_id, user_id),
  CHECK(previous_date IS NOT new_date)
);

-- table: task_occurrences
CREATE TABLE "task_occurrences" (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  task_rule_id TEXT NOT NULL,
  scheduled_for TEXT,
  due_at TEXT,
  assignee_user_id TEXT,
  status TEXT NOT NULL DEFAULT 'pending',
  completion_calendar_version INTEGER
    CHECK (completion_calendar_version IS NULL OR completion_calendar_version = 1),
  schedule_spec_version INTEGER
    CHECK (schedule_spec_version IS NULL OR schedule_spec_version = 1),
  rule_snapshot TEXT NOT NULL DEFAULT '{}' CHECK (json_valid(rule_snapshot)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')), must_complete_by TEXT
  CHECK (must_complete_by IS NULL OR (
    length(must_complete_by) = 10
    AND must_complete_by GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
    AND substr(must_complete_by, 1, 4) >= '0001'
    AND date(must_complete_by, '+0 days') IS must_complete_by
  )),
  UNIQUE (id, household_id),
  UNIQUE (task_rule_id, scheduled_for),
  FOREIGN KEY (task_rule_id, household_id) REFERENCES "task_rules"(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (household_id, assignee_user_id) REFERENCES household_members(household_id, user_id),
  CHECK (
    (scheduled_for IS NULL AND due_at IS NULL)
    OR (scheduled_for IS NOT NULL AND due_at IS NOT NULL AND scheduled_for <= due_at)
  ),
  CHECK (status IN ('pending', 'completed', 'skipped'))
);

-- table: task_rule_changes
CREATE TABLE "task_rule_changes" (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  task_rule_id TEXT NOT NULL,
  task_occurrence_id TEXT NOT NULL,
  actor_user_id TEXT NOT NULL,
  previous_rule_snapshot TEXT NOT NULL CHECK (json_valid(previous_rule_snapshot)),
  new_rule_snapshot TEXT NOT NULL CHECK (json_valid(new_rule_snapshot)),
  changed_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')), idempotency_key TEXT,
  FOREIGN KEY (task_rule_id, household_id)
    REFERENCES "task_rules"(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (task_occurrence_id, household_id)
    REFERENCES "task_occurrences"(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (household_id, actor_user_id)
    REFERENCES household_members(household_id, user_id)
);

-- table: task_rule_consumables
CREATE TABLE "task_rule_consumables" (
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  task_rule_id TEXT NOT NULL,
  consumable_id TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (task_rule_id, consumable_id),
  FOREIGN KEY (task_rule_id, household_id)
    REFERENCES "task_rules"(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (consumable_id, household_id)
    REFERENCES consumables(id, household_id) ON DELETE CASCADE
);

-- table: task_rule_schedules
CREATE TABLE "task_rule_schedules" (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  task_rule_id TEXT NOT NULL,
  schedule_kind TEXT NOT NULL,
  day_of_week INTEGER NOT NULL DEFAULT 0,
  week_of_month INTEGER NOT NULL DEFAULT 0,
  week_last INTEGER NOT NULL DEFAULT 0,
  day_of_month INTEGER NOT NULL DEFAULT 0,
  month_end INTEGER NOT NULL DEFAULT 0,
  month INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE (id, household_id),
  UNIQUE (task_rule_id, day_of_week, week_of_month, week_last, day_of_month, month_end, month),
  FOREIGN KEY (task_rule_id, household_id) REFERENCES "task_rules"(id, household_id) ON DELETE CASCADE,
  FOREIGN KEY (task_rule_id, schedule_kind) REFERENCES "task_rules"(id, schedule_kind) ON DELETE CASCADE,
  CHECK (week_last IN (0, 1)),
  CHECK (week_last = 0 OR (
    schedule_kind IN ('monthly_nth_weekday', 'yearly_nth_weekday') AND week_of_month = 5
  )),
  CHECK (month_end IN (0, 1)),
  CHECK (month_end = 0 OR (schedule_kind = 'monthly_day' AND day_of_month = 31)),
  CHECK (
    (schedule_kind = 'weekly' AND day_of_week BETWEEN 1 AND 7
      AND week_of_month = 0 AND week_last = 0
      AND day_of_month = 0 AND month = 0)
    OR (schedule_kind = 'monthly_day' AND day_of_week = 0
      AND week_of_month = 0 AND week_last = 0
      AND day_of_month BETWEEN 1 AND 31 AND month = 0)
    OR (schedule_kind = 'monthly_nth_weekday' AND day_of_week BETWEEN 1 AND 7
      AND week_of_month BETWEEN 1 AND 5 AND day_of_month = 0 AND month = 0)
    OR (schedule_kind = 'yearly' AND day_of_week = 0
      AND week_of_month = 0 AND week_last = 0
      AND day_of_month BETWEEN 1 AND 31 AND month BETWEEN 1 AND 12)
    OR (schedule_kind = 'yearly_nth_weekday' AND day_of_week BETWEEN 1 AND 7
      AND week_of_month BETWEEN 1 AND 5 AND day_of_month = 0
      AND month BETWEEN 1 AND 12)
  )
);

-- table: task_rules
CREATE TABLE "task_rules" (
  id TEXT PRIMARY KEY,
  household_id TEXT NOT NULL REFERENCES households(id) ON DELETE CASCADE,
  managed_item_id TEXT REFERENCES managed_items(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  recurrence_basis TEXT NOT NULL,
  deadline_kind TEXT NOT NULL,
  unresolved_policy TEXT NOT NULL DEFAULT 'carry_over',
  recommended_start_offset INTEGER NOT NULL DEFAULT 0,
  recommended_until_offset INTEGER NOT NULL DEFAULT 0,
  schedule_kind TEXT,
  schedule_day_of_week INTEGER,
  schedule_day_of_month INTEGER,
  schedule_week_of_month INTEGER,
  schedule_month INTEGER,
  schedule_month_end INTEGER NOT NULL DEFAULT 0,
  interval_unit TEXT,
  interval_count INTEGER,
  interval_anchor_on TEXT,
  recommended_start_value INTEGER,
  recommended_until_value INTEGER,
  recommended_unit TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')), note TEXT
  CHECK (note IS NULL OR (length(note) BETWEEN 1 AND 1000)),
  UNIQUE (id, household_id),
  UNIQUE (id, schedule_kind),
  FOREIGN KEY (managed_item_id, household_id) REFERENCES managed_items(id, household_id) ON DELETE CASCADE,
  CHECK (title = trim(title) AND length(title) BETWEEN 1 AND 100),
  CHECK (recurrence_basis IN ('completion', 'once', 'calendar', 'interval', 'manual')),
  CHECK (deadline_kind IN ('maintenance', 'strict')),
  CHECK (unresolved_policy = 'carry_over'),
  CHECK (schedule_month_end IN (0, 1)),
  CHECK (recommended_start_offset BETWEEN 0 AND 3650 AND recommended_until_offset BETWEEN recommended_start_offset AND 3650),
  CHECK ((recurrence_basis = 'interval') = (interval_unit IS NOT NULL)
    AND (recurrence_basis = 'interval') = (interval_count IS NOT NULL)
    AND (recurrence_basis = 'interval') = (interval_anchor_on IS NOT NULL)),
  CHECK ((recurrence_basis = 'completion' AND deadline_kind = 'maintenance' AND schedule_kind IS NULL)
    OR (recurrence_basis = 'once' AND deadline_kind = 'strict' AND recommended_start_offset = 0 AND recommended_until_offset = 0 AND schedule_kind IS NULL)
    OR (recurrence_basis = 'manual' AND deadline_kind = 'strict' AND recommended_start_offset = 0 AND recommended_until_offset = 0
      AND schedule_kind IS NULL AND schedule_day_of_week IS NULL AND schedule_day_of_month IS NULL
      AND schedule_week_of_month IS NULL AND schedule_month IS NULL AND schedule_month_end = 0)
    OR (recurrence_basis = 'calendar' AND deadline_kind = 'strict' AND recommended_start_offset = 0 AND recommended_until_offset = 0
      AND ((schedule_kind = 'weekly' AND schedule_day_of_week BETWEEN 1 AND 7 AND schedule_day_of_month IS NULL AND schedule_week_of_month IS NULL AND schedule_month IS NULL)
        OR (schedule_kind = 'monthly_day' AND schedule_day_of_week IS NULL AND schedule_day_of_month BETWEEN 1 AND 31 AND schedule_week_of_month IS NULL AND schedule_month IS NULL)
        OR (schedule_kind = 'monthly_nth_weekday' AND schedule_day_of_week BETWEEN 1 AND 7 AND schedule_day_of_month IS NULL AND schedule_week_of_month BETWEEN 1 AND 5 AND schedule_month IS NULL)
        OR (schedule_kind = 'yearly' AND schedule_day_of_week IS NULL AND schedule_day_of_month BETWEEN 1 AND 31 AND schedule_week_of_month IS NULL AND schedule_month BETWEEN 1 AND 12)
        OR (schedule_kind = 'yearly_nth_weekday' AND schedule_day_of_week BETWEEN 1 AND 7 AND schedule_day_of_month IS NULL AND schedule_week_of_month BETWEEN 1 AND 5 AND schedule_month BETWEEN 1 AND 12)))
    OR (recurrence_basis = 'interval' AND deadline_kind = 'strict' AND recommended_start_offset = 0 AND recommended_until_offset = 0
      AND schedule_kind IS NULL AND schedule_day_of_week IS NULL AND schedule_day_of_month IS NULL
      AND schedule_week_of_month IS NULL AND schedule_month IS NULL AND schedule_month_end = 0
      AND interval_unit IN ('day', 'week')
      AND interval_count = CAST(interval_count AS INTEGER)
      AND interval_count BETWEEN 1 AND (CASE interval_unit WHEN 'week' THEN 520 ELSE 3650 END)
      AND interval_anchor_on GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'
      AND date(interval_anchor_on) = interval_anchor_on))
);

-- table: user_consumable_favorites
CREATE TABLE user_consumable_favorites (
  user_id TEXT NOT NULL,
  household_id TEXT NOT NULL,
  consumable_id TEXT NOT NULL,
  favorited_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (user_id, consumable_id),
  FOREIGN KEY (household_id, user_id)
    REFERENCES household_members(household_id, user_id) ON DELETE CASCADE,
  FOREIGN KEY (consumable_id, household_id)
    REFERENCES consumables(id, household_id) ON DELETE CASCADE
);

-- table: user_consumable_pins
CREATE TABLE user_consumable_pins (
  user_id TEXT NOT NULL,
  household_id TEXT NOT NULL,
  consumable_id TEXT NOT NULL,
  pinned_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (user_id, consumable_id),
  FOREIGN KEY (household_id, user_id)
    REFERENCES household_members(household_id, user_id) ON DELETE CASCADE,
  FOREIGN KEY (consumable_id, household_id)
    REFERENCES consumables(id, household_id) ON DELETE CASCADE
);

-- table: users
CREATE TABLE users (
  id TEXT PRIMARY KEY,
  email TEXT NOT NULL COLLATE NOCASE UNIQUE,
  password_hash TEXT,
  session_version INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  CHECK (email = lower(trim(email)) AND length(email) BETWEEN 3 AND 320)
);

-- index: activity_logs_completed_occurrence_recorded_idx
CREATE INDEX activity_logs_completed_occurrence_recorded_idx
  ON activity_logs(task_occurrence_id, recorded_at DESC, id DESC)
  WHERE action = 'completed';

-- index: activity_logs_household_id_idx
CREATE INDEX activity_logs_household_id_idx ON activity_logs(household_id);

-- index: activity_logs_occurrence_id_idx
CREATE INDEX activity_logs_occurrence_id_idx ON activity_logs(task_occurrence_id);

-- index: aliases_consumable_id
CREATE UNIQUE INDEX aliases_consumable_id ON entity_aliases(household_id,consumable_id,alias) WHERE consumable_id IS NOT NULL;

-- index: aliases_managed_item_id
CREATE UNIQUE INDEX aliases_managed_item_id ON entity_aliases(household_id,managed_item_id,alias) WHERE managed_item_id IS NOT NULL;

-- index: aliases_todo_occurrence_id
CREATE UNIQUE INDEX aliases_todo_occurrence_id ON entity_aliases(household_id,todo_occurrence_id,alias) WHERE todo_occurrence_id IS NOT NULL;

-- index: aliases_todo_rule_id
CREATE UNIQUE INDEX aliases_todo_rule_id ON entity_aliases(household_id,todo_rule_id,alias) WHERE todo_rule_id IS NOT NULL;

-- index: attention_candidates_household_idx
CREATE UNIQUE INDEX attention_candidates_household_idx ON attention_candidates(id, household_id);

-- index: attention_candidates_order
CREATE INDEX attention_candidates_order ON attention_candidates(household_id,sort_key);

-- index: attention_changes_candidate
CREATE INDEX attention_changes_candidate ON attention_changes(household_id,candidate_id,sequence);

-- index: attention_changes_household_sequence
CREATE INDEX attention_changes_household_sequence ON attention_changes(household_id,sequence);

-- index: completion_corrections_completed_log_idx
CREATE INDEX completion_corrections_completed_log_idx
  ON completion_corrections(completed_activity_log_id, corrected_at DESC, id DESC);

-- index: completion_corrections_household_id_idx
CREATE INDEX completion_corrections_household_id_idx ON completion_corrections(household_id);

-- index: completion_corrections_occurrence_idx
CREATE INDEX completion_corrections_occurrence_idx
  ON completion_corrections(task_occurrence_id, corrected_at DESC, id DESC);

-- index: consumable_refills_household_consumable_date_idx
CREATE INDEX consumable_refills_household_consumable_date_idx
  ON consumable_refills(
    household_id,
    consumable_id,
    refilled_on DESC,
    recorded_at DESC,
    id DESC
  );

-- index: consumable_refills_record_parent
CREATE UNIQUE INDEX consumable_refills_record_parent ON consumable_refills(id,household_id,consumable_id);

-- index: consumable_stock_current_dates
CREATE INDEX consumable_stock_current_dates ON consumable_stock_current(household_id,consumable_id,voided,occurred_on DESC,root_sequence DESC);

-- index: consumable_stock_events_history
CREATE INDEX consumable_stock_events_history ON consumable_stock_events(household_id,consumable_id,sequence DESC);

-- index: consumable_stock_events_record
CREATE INDEX consumable_stock_events_record ON consumable_stock_events(record_id,revision DESC);

-- index: consumables_household_id_idx
CREATE INDEX consumables_household_id_idx ON consumables(household_id);

-- index: consumables_household_stock_status_idx
CREATE INDEX consumables_household_stock_status_idx
  ON consumables(household_id, stock_status);

-- index: entity_aliases_household
CREATE INDEX entity_aliases_household ON entity_aliases(household_id);

-- index: external_links_household_id_idx
CREATE INDEX external_links_household_id_idx ON external_links(household_id);

-- index: external_links_managed_item_id_idx
CREATE INDEX external_links_managed_item_id_idx ON external_links(managed_item_id);

-- index: household_invitations_household_id_idx
CREATE INDEX household_invitations_household_id_idx ON household_invitations(household_id);

-- index: household_invitations_one_pending_email_idx
CREATE UNIQUE INDEX household_invitations_one_pending_email_idx ON household_invitations(household_id, invited_email) WHERE status = 'pending';

-- index: household_invitations_replaced_by_idx
CREATE INDEX household_invitations_replaced_by_idx
  ON household_invitations(replaced_by_invitation_id)
  WHERE replaced_by_invitation_id IS NOT NULL;

-- index: household_members_source_id_idx
CREATE UNIQUE INDEX household_members_source_id_idx
  ON household_members(source_id) WHERE source_id IS NOT NULL;

-- index: household_members_user_id_idx
CREATE INDEX household_members_user_id_idx ON household_members(user_id);

-- index: integration_mcp_rate_window_cleanup
CREATE INDEX integration_mcp_rate_window_cleanup ON integration_mcp_rate_windows(window_start);

-- index: integration_operations_household_created_idx
CREATE INDEX integration_operations_household_created_idx
  ON integration_operations(household_id, created_at DESC);

-- index: integration_operations_subject_idx
CREATE INDEX integration_operations_subject_idx
  ON integration_operations(household_id, user_id, subject_key, created_at DESC)
  WHERE subject_key IS NOT NULL;

-- index: invitation_claims_expires_at_idx
CREATE INDEX invitation_claims_expires_at_idx ON invitation_claims(expires_at);

-- index: invitation_claims_invitation_id_idx
CREATE INDEX invitation_claims_invitation_id_idx ON invitation_claims(invitation_id);

-- index: managed_item_classifications_household_id_idx
CREATE INDEX managed_item_classifications_household_id_idx ON managed_item_classifications(household_id);

-- index: managed_item_classifications_kind_code_idx
CREATE INDEX managed_item_classifications_kind_code_idx ON managed_item_classifications(kind_code);

-- index: managed_item_consumables_consumable_id_idx
CREATE INDEX managed_item_consumables_consumable_id_idx
  ON managed_item_consumables(consumable_id);

-- index: managed_item_consumables_household_id_idx
CREATE INDEX managed_item_consumables_household_id_idx
  ON managed_item_consumables(household_id);

-- index: managed_item_tags_household_tag_idx
CREATE INDEX managed_item_tags_household_tag_idx
  ON managed_item_tags(household_id, tag_id);

-- index: managed_item_type_suggestions_adopted_idx
CREATE INDEX managed_item_type_suggestions_adopted_idx
  ON managed_item_type_suggestions (household_id, kind_code, adopted_at);

-- index: managed_items_household_id_idx
CREATE INDEX managed_items_household_id_idx ON managed_items(household_id);

-- index: notification_event_batches_retention_idx
CREATE INDEX notification_event_batches_retention_idx ON notification_event_batches(terminal_at,delivery_id)
  WHERE terminal_at IS NOT NULL AND body IS NOT NULL;

-- index: notification_event_group_claims_group_idx
CREATE INDEX notification_event_group_claims_group_idx ON notification_event_group_claims(group_id,delivery_id,subscription_id);

-- index: notification_event_group_items_recipient_idx
CREATE INDEX notification_event_group_items_recipient_idx ON notification_event_group_items(delivery_id,subscription_id);

-- index: notification_event_groups_prune_idx
CREATE INDEX notification_event_groups_prune_idx ON notification_event_groups(terminal_at,id)
  WHERE state IN ('accepted','cancelled');

-- index: notification_event_groups_ready_idx
CREATE INDEX notification_event_groups_ready_idx ON notification_event_groups(connection_id,next_attempt_at,id)
  WHERE state IN ('pending','retry_wait');

-- index: notification_event_groups_recovery_idx
CREATE INDEX notification_event_groups_recovery_idx ON notification_event_groups(connection_id,attempt_expires_at,id)
  WHERE state='sending';

-- index: notification_event_groups_retention_idx
CREATE INDEX notification_event_groups_retention_idx ON notification_event_groups(terminal_at,id)
  WHERE terminal_at IS NOT NULL AND body IS NOT NULL;

-- index: notification_history_person_idx
CREATE INDEX notification_history_person_idx ON notification_delivery_history(household_id,user_id,sequence DESC);

-- index: notification_history_retention_idx
CREATE INDEX notification_history_retention_idx ON notification_delivery_history(recorded_at);

-- index: notification_marks_candidate_idx
CREATE INDEX notification_marks_candidate_idx ON notification_delivery_marks(household_id,user_id,connection_id,candidate_id,recorded_at);

-- index: notification_outbox_active_candidate_idx
CREATE UNIQUE INDEX notification_outbox_active_candidate_idx
  ON notification_outbox(household_id,user_id,connection_id,candidate_id)
  WHERE state IN ('pending','leased','sending','retry_wait','unknown','failed');

-- index: notification_outbox_due_idx
CREATE INDEX notification_outbox_due_idx ON notification_outbox(connection_id,state,next_attempt_at,delivery_id);

-- index: notification_outbox_expired_idx
CREATE INDEX notification_outbox_expired_idx ON notification_outbox(state,lease_expires_at);

-- index: notification_outbox_owner_id_idx
CREATE UNIQUE INDEX notification_outbox_owner_id_idx ON notification_outbox(delivery_id,household_id,user_id,connection_id);

-- index: notification_outbox_redaction_idx
CREATE INDEX notification_outbox_redaction_idx ON notification_outbox(updated_at,delivery_id) WHERE state IN ('unknown','failed') AND candidate_name<>'';

-- index: notification_outbox_retention_idx
CREATE INDEX notification_outbox_retention_idx ON notification_outbox(updated_at,delivery_id) WHERE state IN ('accepted','reported','cancelled','suppressed');

-- index: notification_outbox_sources_retention_idx
CREATE INDEX notification_outbox_sources_retention_idx ON notification_outbox_sources(terminal_at,delivery_id) WHERE terminal_at IS NOT NULL;

-- index: notification_poll_claims_expired_idx
CREATE INDEX notification_poll_claims_expired_idx ON notification_poll_claims(connection_id,lease_expires_at,id) WHERE state='claimed';

-- index: notification_poll_claims_retention_idx
CREATE INDEX notification_poll_claims_retention_idx ON notification_poll_claims(terminal_at,id) WHERE terminal_at IS NOT NULL;

-- index: notification_recipient_identity_idx
CREATE UNIQUE INDEX notification_recipient_identity_idx ON notification_event_recipients
  (delivery_id,subscription_id,household_id,user_id,connection_id,lifecycle);

-- index: notification_scheduler_due_idx
CREATE INDEX notification_scheduler_due_idx ON notification_scheduler_progress(next_run_at,connection_id);

-- index: notification_scheduler_household_idx
CREATE INDEX notification_scheduler_household_idx ON notification_scheduler_progress(household_id);

-- index: notification_subscriptions_owner_idx
CREATE INDEX notification_subscriptions_owner_idx ON notification_event_subscriptions(connection_id,state,expires_at);

-- index: notification_subscriptions_retention_idx
CREATE INDEX notification_subscriptions_retention_idx ON notification_event_subscriptions(state,updated_at);

-- index: notification_subscriptions_verification_idx
CREATE INDEX notification_subscriptions_verification_idx ON notification_event_subscriptions(connection_id,callback_hash,key_fingerprint,provider_id,verified_at);

-- index: oauth_authorization_codes_expires_idx
CREATE INDEX oauth_authorization_codes_expires_idx
  ON oauth_authorization_codes(expires_at);

-- index: oauth_connections_person_idx
CREATE UNIQUE INDEX oauth_connections_person_idx ON oauth_connections(id, household_id, user_id);

-- index: oauth_connections_user_created_idx
CREATE INDEX oauth_connections_user_created_idx
  ON oauth_connections(user_id, created_at DESC);

-- index: oauth_tokens_connection_idx
CREATE INDEX oauth_tokens_connection_idx
  ON oauth_tokens(connection_id, kind, expires_at);

-- index: shopping_items_household_status_idx
CREATE INDEX shopping_items_household_status_idx
  ON shopping_items(household_id, status, created_at, id);

-- index: task_deadline_changes_idempotency_key_idx
CREATE UNIQUE INDEX task_deadline_changes_idempotency_key_idx
  ON task_deadline_changes(household_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;

-- index: task_deadline_changes_occurrence_idx
CREATE INDEX task_deadline_changes_occurrence_idx
  ON task_deadline_changes(task_occurrence_id, household_id);

-- index: task_occurrences_hard_deadline_idx
CREATE INDEX task_occurrences_hard_deadline_idx
  ON task_occurrences(household_id, must_complete_by)
  WHERE status = 'pending' AND must_complete_by IS NOT NULL;

-- index: task_occurrences_household_id_idx
CREATE INDEX task_occurrences_household_id_idx ON task_occurrences(household_id);

-- index: task_occurrences_one_pending_per_rule_idx
CREATE UNIQUE INDEX task_occurrences_one_pending_per_rule_idx
  ON task_occurrences(task_rule_id) WHERE status = 'pending';

-- index: task_rule_changes_household_id_idx
CREATE INDEX task_rule_changes_household_id_idx
  ON task_rule_changes(household_id);

-- index: task_rule_changes_idempotency_key_idx
CREATE UNIQUE INDEX task_rule_changes_idempotency_key_idx
  ON task_rule_changes(household_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;

-- index: task_rule_changes_occurrence_idx
CREATE INDEX task_rule_changes_occurrence_idx
  ON task_rule_changes(task_occurrence_id, changed_at, id);

-- index: task_rule_consumables_consumable_id_idx
CREATE INDEX task_rule_consumables_consumable_id_idx
  ON task_rule_consumables(consumable_id);

-- index: task_rule_consumables_household_id_idx
CREATE INDEX task_rule_consumables_household_id_idx
  ON task_rule_consumables(household_id);

-- index: task_rule_schedules_task_rule_id_idx
CREATE INDEX task_rule_schedules_task_rule_id_idx
  ON task_rule_schedules (task_rule_id, household_id);

-- index: task_rules_household_id_idx
CREATE INDEX task_rules_household_id_idx ON task_rules(household_id);

-- index: user_consumable_favorites_household_user_idx
CREATE INDEX user_consumable_favorites_household_user_idx
  ON user_consumable_favorites(household_id, user_id, favorited_at DESC);

-- index: user_consumable_pins_household_user_idx
CREATE INDEX user_consumable_pins_household_user_idx
  ON user_consumable_pins(household_id, user_id, pinned_at DESC);

-- view: attention_eligibility
CREATE VIEW attention_eligibility AS
SELECT *, CASE WHEN kind='consumable' THEN CASE WHEN stock_status IN ('low','out') THEN '0000-01-01' END
 WHEN status='pending' THEN nullif(min(coalesce(must_complete_by,'9999-12-31'),
   coalesce(date(CASE WHEN deadline_kind='maintenance' THEN scheduled_for ELSE due_at END,'+9 hours'),'9999-12-31')), '9999-12-31') END AS eligible_on
FROM attention_sources;

-- view: attention_sources
CREATE VIEW attention_sources AS
SELECT o.household_id, 'todo_occurrence' AS kind, o.id,
 CASE WHEN json_type(o.rule_snapshot,'$.title') IS NULL THEN r.title ELSE json_extract(o.rule_snapshot,'$.title') END AS name,
 o.status, o.assignee_user_id,
 CASE WHEN json_type(o.rule_snapshot,'$.deadlineKind') IS NULL THEN r.deadline_kind ELSE json_extract(o.rule_snapshot,'$.deadlineKind') END AS deadline_kind,
 o.scheduled_for, o.due_at, o.must_complete_by, NULL AS stock_status
FROM task_occurrences o JOIN task_rules r ON r.id=o.task_rule_id AND r.household_id=o.household_id
UNION ALL
SELECT household_id,'consumable',id,name,'pending',NULL,NULL,NULL,NULL,NULL,stock_status FROM consumables;

-- trigger: aliases_limit_insert
CREATE TRIGGER aliases_limit_insert BEFORE INSERT ON entity_aliases
 WHEN (SELECT count(*) FROM entity_aliases a WHERE a.household_id=NEW.household_id AND a.id<>NEW.id AND
 (a.managed_item_id=NEW.managed_item_id OR a.todo_rule_id=NEW.todo_rule_id OR a.todo_occurrence_id=NEW.todo_occurrence_id OR a.consumable_id=NEW.consumable_id)) >= 10
 BEGIN SELECT RAISE(ABORT,'At most ten aliases per entity'); END;

-- trigger: aliases_limit_update
CREATE TRIGGER aliases_limit_update BEFORE UPDATE ON entity_aliases
 WHEN (SELECT count(*) FROM entity_aliases a WHERE a.household_id=NEW.household_id AND a.id<>NEW.id AND
 (a.managed_item_id=NEW.managed_item_id OR a.todo_rule_id=NEW.todo_rule_id OR a.todo_occurrence_id=NEW.todo_occurrence_id OR a.consumable_id=NEW.consumable_id)) >= 10
 BEGIN SELECT RAISE(ABORT,'At most ten aliases per entity'); END;

-- trigger: attention_candidates_first_detected
CREATE TRIGGER attention_candidates_first_detected
AFTER INSERT ON attention_candidates WHEN NEW.first_detected_at IS NULL
BEGIN
  UPDATE attention_candidates SET first_detected_at = NEW.generated_at WHERE id = NEW.id;
END;

-- trigger: attention_delete
CREATE TRIGGER attention_delete AFTER DELETE ON attention_candidates BEGIN
 INSERT INTO attention_changes(household_id,candidate_id) SELECT OLD.household_id,OLD.id WHERE EXISTS(SELECT 1 FROM households WHERE id=OLD.household_id);
END;

-- trigger: attention_insert
CREATE TRIGGER attention_insert AFTER INSERT ON attention_candidates BEGIN
 INSERT INTO attention_changes(household_id,candidate_id) VALUES(NEW.household_id,NEW.id);
END;

-- trigger: attention_occurrence_resolved
CREATE TRIGGER attention_occurrence_resolved AFTER UPDATE ON task_occurrences BEGIN
 DELETE FROM attention_candidates WHERE occurrence_id=NEW.id AND household_id=OLD.household_id
 AND NOT EXISTS (SELECT 1 FROM attention_eligibility s WHERE s.household_id=attention_candidates.household_id
   AND s.kind='todo_occurrence' AND s.id=NEW.id AND s.eligible_on<=max(attention_candidates.evaluated_on,date('now','+9 hours')));
END;

-- trigger: attention_rule_resolved
CREATE TRIGGER attention_rule_resolved AFTER UPDATE ON task_rules BEGIN
 DELETE FROM attention_candidates WHERE household_id=OLD.household_id
 AND occurrence_id IN (SELECT id FROM task_occurrences WHERE task_rule_id=NEW.id AND household_id=OLD.household_id)
 AND NOT EXISTS (SELECT 1 FROM attention_eligibility s WHERE s.household_id=attention_candidates.household_id
   AND s.kind='todo_occurrence' AND s.id=attention_candidates.occurrence_id AND s.eligible_on<=max(attention_candidates.evaluated_on,date('now','+9 hours')));
END;

-- trigger: attention_stock_resolved
CREATE TRIGGER attention_stock_resolved AFTER UPDATE ON consumables BEGIN
 DELETE FROM attention_candidates WHERE consumable_id=NEW.id AND household_id=OLD.household_id
 AND (NEW.stock_status='available' OR NEW.household_id<>OLD.household_id);
END;

-- trigger: attention_update
CREATE TRIGGER attention_update AFTER UPDATE OF payload ON attention_candidates WHEN OLD.payload<>NEW.payload BEGIN
 INSERT INTO attention_changes(household_id,candidate_id) VALUES(NEW.household_id,NEW.id);
END;

-- trigger: integration_operations_confirmation_commit_guard
CREATE TRIGGER integration_operations_confirmation_commit_guard
BEFORE UPDATE OF status ON integration_operations
WHEN NEW.status = 'succeeded' AND OLD.confirmation_state = 'required'
  AND OLD.confirmation_status IS NOT 'approved'
BEGIN
  SELECT RAISE(ABORT, 'confirmation required');
END;

-- trigger: integration_operations_confirmation_decision_guard
CREATE TRIGGER integration_operations_confirmation_decision_guard
BEFORE UPDATE OF confirmation_status ON integration_operations
WHEN OLD.confirmation_state <> 'required'
  OR OLD.confirmation_status IS NOT 'pending'
  OR NEW.confirmation_status NOT IN ('approved', 'denied')
BEGIN
  SELECT RAISE(ABORT, 'invalid confirmation decision');
END;

-- trigger: integration_operations_confirmation_state_guard
CREATE TRIGGER integration_operations_confirmation_state_guard
BEFORE INSERT ON integration_operations
WHEN (NEW.confirmation_state = 'required') <> (NEW.confirmation_status IS NOT NULL)
BEGIN
  SELECT RAISE(ABORT, 'confirmation_status requires confirmation_state = required');
END;

-- trigger: notification_event_batch_terminal_insert
CREATE TRIGGER notification_event_batch_terminal_insert AFTER INSERT ON notification_event_batches BEGIN
  UPDATE notification_event_batches SET terminal_at=(SELECT updated_at FROM notification_outbox o
    WHERE o.delivery_id=NEW.delivery_id AND o.state IN ('accepted','reported','unknown','failed','cancelled','suppressed')) WHERE delivery_id=NEW.delivery_id;
END;

-- trigger: notification_event_batch_terminal_update
CREATE TRIGGER notification_event_batch_terminal_update AFTER UPDATE OF state,updated_at ON notification_outbox BEGIN
  UPDATE notification_event_batches SET terminal_at = CASE
    WHEN NEW.state IN ('accepted','reported','unknown','failed','cancelled','suppressed') THEN NEW.updated_at ELSE NULL END WHERE delivery_id=NEW.delivery_id;
END;

-- trigger: notification_event_group_claim_identity
CREATE TRIGGER notification_event_group_claim_identity BEFORE UPDATE ON notification_event_group_claims BEGIN
  SELECT RAISE(ABORT,'event group claim is immutable');
END;

-- trigger: notification_event_group_identity
CREATE TRIGGER notification_event_group_identity BEFORE UPDATE OF id,household_id,user_id,connection_id,subscription_id,lifecycle,event_id,item_count,frozen_at,body ON notification_event_groups
WHEN NEW.id<>OLD.id OR NEW.household_id<>OLD.household_id OR NEW.user_id<>OLD.user_id OR NEW.connection_id<>OLD.connection_id
  OR NEW.subscription_id<>OLD.subscription_id OR NEW.lifecycle<>OLD.lifecycle OR NEW.event_id<>OLD.event_id
  OR NEW.item_count<>OLD.item_count OR NEW.frozen_at<>OLD.frozen_at
  OR (NEW.body IS NOT OLD.body AND NOT(OLD.body IS NOT NULL AND NEW.body IS NULL AND NEW.terminal_at IS NOT NULL))
BEGIN
  SELECT RAISE(ABORT,'event group identity is immutable');
END;

-- trigger: notification_event_group_item_identity
CREATE TRIGGER notification_event_group_item_identity BEFORE UPDATE ON notification_event_group_items BEGIN
  SELECT RAISE(ABORT,'event group item is immutable');
END;

-- trigger: notification_event_group_owner
CREATE TRIGGER notification_event_group_owner BEFORE INSERT ON notification_event_groups
WHEN NOT EXISTS(SELECT 1 FROM notification_event_subscriptions s WHERE s.id=NEW.subscription_id
  AND s.household_id=NEW.household_id AND s.user_id=NEW.user_id AND s.connection_id=NEW.connection_id AND s.lifecycle=NEW.lifecycle)
BEGIN
  SELECT RAISE(ABORT,'event group owner mismatch');
END;

-- trigger: notification_outbox_capture_source
CREATE TRIGGER notification_outbox_capture_source AFTER INSERT ON notification_outbox BEGIN
  INSERT INTO notification_outbox_sources(delivery_id,household_id,user_id,connection_id,kind,entity_id,todo_rule_id,created_at,terminal_at)
  SELECT NEW.delivery_id,NEW.household_id,NEW.user_id,NEW.connection_id,json_extract(c.payload,'$.kind'),json_extract(c.payload,'$.entity_id'),t.task_rule_id,NEW.created_at,
    CASE WHEN NEW.state IN ('accepted','reported','unknown','failed','cancelled','suppressed') THEN NEW.updated_at ELSE NULL END
  FROM attention_candidates c
  LEFT JOIN task_occurrences t ON t.id=json_extract(c.payload,'$.entity_id') AND t.household_id=NEW.household_id AND json_extract(c.payload,'$.kind')='todo_occurrence'
  LEFT JOIN consumables s ON s.id=json_extract(c.payload,'$.entity_id') AND s.household_id=NEW.household_id AND json_extract(c.payload,'$.kind')='consumable'
  WHERE c.id=NEW.candidate_id AND c.household_id=NEW.household_id AND (t.id IS NOT NULL OR s.id IS NOT NULL);
END;

-- trigger: notification_outbox_source_retention
CREATE TRIGGER notification_outbox_source_retention AFTER UPDATE OF state,updated_at ON notification_outbox BEGIN
  UPDATE notification_outbox_sources SET terminal_at = CASE
    WHEN NEW.state IN ('accepted','reported','unknown','failed','cancelled','suppressed') THEN NEW.updated_at ELSE NULL END
    WHERE delivery_id=NEW.delivery_id;
END;

-- trigger: notification_recipient_identity
CREATE TRIGGER notification_recipient_identity BEFORE UPDATE OF delivery_id,household_id,user_id,connection_id,subscription_id,lifecycle ON notification_event_recipients
WHEN NEW.delivery_id<>OLD.delivery_id OR NEW.household_id<>OLD.household_id OR NEW.user_id<>OLD.user_id OR NEW.connection_id<>OLD.connection_id
  OR NEW.subscription_id<>OLD.subscription_id OR NEW.lifecycle<>OLD.lifecycle BEGIN
  SELECT RAISE(ABORT,'recipient identity is immutable');
END;

-- trigger: notification_recipient_owner
CREATE TRIGGER notification_recipient_owner BEFORE INSERT ON notification_event_recipients
WHEN NOT EXISTS(SELECT 1 FROM notification_event_subscriptions s WHERE s.id=NEW.subscription_id
    AND s.household_id=NEW.household_id AND s.user_id=NEW.user_id AND s.connection_id=NEW.connection_id AND s.lifecycle=NEW.lifecycle)
BEGIN
  SELECT RAISE(ABORT,'recipient owner mismatch');
END;

-- trigger: notification_subscription_lifecycle_insert
CREATE TRIGGER notification_subscription_lifecycle_insert AFTER INSERT ON notification_event_subscriptions BEGIN
  UPDATE notification_event_subscriptions SET lifecycle=lower(hex(randomblob(16))) WHERE id=NEW.id;
END;

-- trigger: notification_subscription_lifecycle_restart
CREATE TRIGGER notification_subscription_lifecycle_restart AFTER UPDATE OF state,expires_at ON notification_event_subscriptions
WHEN NEW.state='active' AND (OLD.state<>'active' OR OLD.expires_at<=strftime('%Y-%m-%dT%H:%M:%fZ','now')) BEGIN
  UPDATE notification_event_subscriptions SET lifecycle=lower(hex(randomblob(16))) WHERE id=NEW.id;
END;

-- trigger: protect_deadline_from_completion_correction
CREATE TRIGGER protect_deadline_from_completion_correction
BEFORE INSERT ON completion_corrections
WHEN NEW.new_occurred_at IS NOT NULL AND EXISTS (
  SELECT 1 FROM activity_logs c JOIN task_occurrences n
    ON n.id = c.next_task_occurrence_id AND n.household_id = c.household_id
  JOIN task_deadline_changes d ON d.task_occurrence_id = n.id AND d.household_id = n.household_id
  WHERE c.id = NEW.completed_activity_log_id AND c.household_id = NEW.household_id
    AND n.scheduled_for IS NOT NULL
)
BEGIN
  SELECT RAISE(ABORT, 'NEXT_OCCURRENCE_DEADLINE_MODIFIED');
END;

-- trigger: protect_deadline_from_completion_undo
CREATE TRIGGER protect_deadline_from_completion_undo
BEFORE INSERT ON activity_logs
WHEN NEW.action = 'completion_undone' AND EXISTS (
  SELECT 1 FROM activity_logs c JOIN task_deadline_changes d
    ON d.task_occurrence_id = c.next_task_occurrence_id AND d.household_id = c.household_id
  WHERE c.task_occurrence_id = NEW.task_occurrence_id AND c.household_id = NEW.household_id
    AND c.action = 'completed'
)
BEGIN
  SELECT RAISE(ABORT, 'NEXT_OCCURRENCE_DEADLINE_MODIFIED');
END;

-- trigger: read_version_activity_logs_delete
CREATE TRIGGER read_version_activity_logs_delete AFTER DELETE ON activity_logs BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_activity_logs_insert
CREATE TRIGGER read_version_activity_logs_insert AFTER INSERT ON activity_logs BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_activity_logs_update
CREATE TRIGGER read_version_activity_logs_update AFTER UPDATE ON activity_logs BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_completion_corrections_delete
CREATE TRIGGER read_version_completion_corrections_delete AFTER DELETE ON completion_corrections BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_completion_corrections_insert
CREATE TRIGGER read_version_completion_corrections_insert AFTER INSERT ON completion_corrections BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_completion_corrections_update
CREATE TRIGGER read_version_completion_corrections_update AFTER UPDATE ON completion_corrections BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_consumable_refills_delete
CREATE TRIGGER read_version_consumable_refills_delete AFTER DELETE ON consumable_refills BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_consumable_refills_insert
CREATE TRIGGER read_version_consumable_refills_insert AFTER INSERT ON consumable_refills BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_consumable_refills_update
CREATE TRIGGER read_version_consumable_refills_update AFTER UPDATE ON consumable_refills BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_consumables_delete
CREATE TRIGGER read_version_consumables_delete AFTER DELETE ON consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_consumables_insert
CREATE TRIGGER read_version_consumables_insert AFTER INSERT ON consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_consumables_update
CREATE TRIGGER read_version_consumables_update AFTER UPDATE ON consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_entity_aliases_delete
CREATE TRIGGER read_version_entity_aliases_delete AFTER DELETE ON entity_aliases BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_entity_aliases_insert
CREATE TRIGGER read_version_entity_aliases_insert AFTER INSERT ON entity_aliases BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_entity_aliases_update
CREATE TRIGGER read_version_entity_aliases_update AFTER UPDATE ON entity_aliases BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_household_insert
CREATE TRIGGER read_version_household_insert AFTER INSERT ON households BEGIN
 INSERT INTO household_read_versions(household_id) VALUES (NEW.id);
END;

-- trigger: read_version_household_members_delete
CREATE TRIGGER read_version_household_members_delete AFTER DELETE ON household_members BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_household_members_insert
CREATE TRIGGER read_version_household_members_insert AFTER INSERT ON household_members BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_household_members_update
CREATE TRIGGER read_version_household_members_update AFTER UPDATE ON household_members BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_managed_item_classifications_delete
CREATE TRIGGER read_version_managed_item_classifications_delete AFTER DELETE ON managed_item_classifications BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_managed_item_classifications_insert
CREATE TRIGGER read_version_managed_item_classifications_insert AFTER INSERT ON managed_item_classifications BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_managed_item_classifications_update
CREATE TRIGGER read_version_managed_item_classifications_update AFTER UPDATE ON managed_item_classifications BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_managed_item_consumables_delete
CREATE TRIGGER read_version_managed_item_consumables_delete AFTER DELETE ON managed_item_consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_managed_item_consumables_insert
CREATE TRIGGER read_version_managed_item_consumables_insert AFTER INSERT ON managed_item_consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_managed_item_consumables_update
CREATE TRIGGER read_version_managed_item_consumables_update AFTER UPDATE ON managed_item_consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_managed_item_tags_delete
CREATE TRIGGER read_version_managed_item_tags_delete AFTER DELETE ON managed_item_tags BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_managed_item_tags_insert
CREATE TRIGGER read_version_managed_item_tags_insert AFTER INSERT ON managed_item_tags BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_managed_item_tags_update
CREATE TRIGGER read_version_managed_item_tags_update AFTER UPDATE ON managed_item_tags BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_managed_items_delete
CREATE TRIGGER read_version_managed_items_delete AFTER DELETE ON managed_items BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_managed_items_insert
CREATE TRIGGER read_version_managed_items_insert AFTER INSERT ON managed_items BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_managed_items_update
CREATE TRIGGER read_version_managed_items_update AFTER UPDATE ON managed_items BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_tags_delete
CREATE TRIGGER read_version_tags_delete AFTER DELETE ON tags BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_tags_insert
CREATE TRIGGER read_version_tags_insert AFTER INSERT ON tags BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_tags_update
CREATE TRIGGER read_version_tags_update AFTER UPDATE ON tags BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_task_deadline_changes_delete
CREATE TRIGGER read_version_task_deadline_changes_delete AFTER DELETE ON task_deadline_changes BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_task_deadline_changes_insert
CREATE TRIGGER read_version_task_deadline_changes_insert AFTER INSERT ON task_deadline_changes BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_task_deadline_changes_update
CREATE TRIGGER read_version_task_deadline_changes_update AFTER UPDATE ON task_deadline_changes BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_task_occurrences_delete
CREATE TRIGGER read_version_task_occurrences_delete AFTER DELETE ON task_occurrences BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_task_occurrences_insert
CREATE TRIGGER read_version_task_occurrences_insert AFTER INSERT ON task_occurrences BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_task_occurrences_update
CREATE TRIGGER read_version_task_occurrences_update AFTER UPDATE ON task_occurrences BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_task_rule_changes_delete
CREATE TRIGGER read_version_task_rule_changes_delete AFTER DELETE ON task_rule_changes BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_task_rule_changes_insert
CREATE TRIGGER read_version_task_rule_changes_insert AFTER INSERT ON task_rule_changes BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_task_rule_changes_update
CREATE TRIGGER read_version_task_rule_changes_update AFTER UPDATE ON task_rule_changes BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_task_rule_consumables_delete
CREATE TRIGGER read_version_task_rule_consumables_delete AFTER DELETE ON task_rule_consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_task_rule_consumables_insert
CREATE TRIGGER read_version_task_rule_consumables_insert AFTER INSERT ON task_rule_consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_task_rule_consumables_update
CREATE TRIGGER read_version_task_rule_consumables_update AFTER UPDATE ON task_rule_consumables BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_task_rule_schedules_delete
CREATE TRIGGER read_version_task_rule_schedules_delete AFTER DELETE ON task_rule_schedules BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_task_rule_schedules_insert
CREATE TRIGGER read_version_task_rule_schedules_insert AFTER INSERT ON task_rule_schedules BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_task_rule_schedules_update
CREATE TRIGGER read_version_task_rule_schedules_update AFTER UPDATE ON task_rule_schedules BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: read_version_task_rules_delete
CREATE TRIGGER read_version_task_rules_delete AFTER DELETE ON task_rules BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id;
END;

-- trigger: read_version_task_rules_insert
CREATE TRIGGER read_version_task_rules_insert AFTER INSERT ON task_rules BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = NEW.household_id;
END;

-- trigger: read_version_task_rules_update
CREATE TRIGGER read_version_task_rules_update AFTER UPDATE ON task_rules BEGIN
 UPDATE household_read_versions SET version=version+1, changed_at=strftime('%Y-%m-%dT%H:%M:%fZ','now') WHERE household_id = OLD.household_id OR household_id = NEW.household_id;
END;

-- trigger: stock_event_delete
CREATE TRIGGER stock_event_delete AFTER DELETE ON consumable_stock_events BEGIN
  UPDATE consumables SET stock_revision=stock_revision+1 WHERE id=OLD.consumable_id AND household_id=OLD.household_id;
END;

-- trigger: stock_event_insert
CREATE TRIGGER stock_event_insert AFTER INSERT ON consumable_stock_events BEGIN
  INSERT INTO consumable_stock_current(record_id,household_id,consumable_id,latest_event_id,revision,kind,occurred_on,occurred_at,stock_status,recorded_at,voided,root_sequence)
    VALUES(NEW.record_id,NEW.household_id,NEW.consumable_id,NEW.id,NEW.revision,NEW.kind,NEW.occurred_on,NEW.occurred_at,NEW.stock_status,NEW.recorded_at,NEW.action='voided',NEW.sequence)
    ON CONFLICT(record_id) DO UPDATE SET latest_event_id=excluded.latest_event_id,revision=excluded.revision,occurred_on=excluded.occurred_on,
      occurred_at=excluded.occurred_at,stock_status=excluded.stock_status,recorded_at=excluded.recorded_at,voided=excluded.voided;
  UPDATE consumables SET stock_revision=stock_revision+1 WHERE id=NEW.consumable_id AND household_id=NEW.household_id;
END;

-- trigger: stock_event_previous
CREATE TRIGGER stock_event_previous BEFORE INSERT ON consumable_stock_events WHEN NEW.action<>'created' BEGIN
  SELECT RAISE(ABORT,'stock_event_conflict') WHERE NOT EXISTS(SELECT 1 FROM consumable_stock_current c WHERE c.record_id=NEW.record_id AND c.household_id=NEW.household_id
    AND c.consumable_id=NEW.consumable_id AND c.latest_event_id=NEW.previous_event_id AND c.revision=NEW.revision-1)
    ;
END;

-- trigger: stock_legacy_consumable_insert
CREATE TRIGGER stock_legacy_consumable_insert AFTER INSERT ON consumables BEGIN
  INSERT INTO consumable_stock_events(id,record_id,household_id,consumable_id,kind,action,revision,stock_status,recorded_at,source)
    VALUES('snapshot:'||NEW.id,'snapshot:'||NEW.id,NEW.household_id,NEW.id,'state_snapshot','created',0,NEW.stock_status,strftime('%Y-%m-%dT%H:%M:%fZ','now'),'unknown');
  INSERT INTO consumable_stock_heads(consumable_id,household_id,record_id) VALUES(NEW.id,NEW.household_id,'snapshot:'||NEW.id);
END;

-- trigger: stock_legacy_refill_insert
CREATE TRIGGER stock_legacy_refill_insert AFTER INSERT ON consumable_refills
WHEN NOT EXISTS(SELECT 1 FROM consumable_stock_write_guards WHERE consumable_id=NEW.consumable_id AND household_id=NEW.household_id) BEGIN
  INSERT INTO consumable_stock_events(id,record_id,household_id,consumable_id,kind,action,revision,refill_id,occurred_on,stock_status,recorded_at,source)
    VALUES('refill:'||NEW.id,'refill:'||NEW.id,NEW.household_id,NEW.consumable_id,'refill','created',0,NEW.id,NEW.refilled_on,'available',NEW.recorded_at,'unknown');
END;

-- trigger: stock_legacy_refill_update
CREATE TRIGGER stock_legacy_refill_update AFTER UPDATE OF refilled_on ON consumable_refills
WHEN OLD.refilled_on<>NEW.refilled_on AND NOT EXISTS(SELECT 1 FROM consumable_stock_write_guards WHERE consumable_id=NEW.consumable_id AND household_id=NEW.household_id) BEGIN
  INSERT INTO consumable_stock_events(id,record_id,household_id,consumable_id,kind,action,revision,previous_event_id,refill_id,occurred_on,stock_status,recorded_at,performer_user_id,source)
    SELECT 'correction:'||lower(hex(randomblob(16))),c.record_id,NEW.household_id,NEW.consumable_id,'refill','corrected',c.revision+1,c.latest_event_id,NEW.id,NEW.refilled_on,'available',strftime('%Y-%m-%dT%H:%M:%fZ','now'),e.performer_user_id,'unknown'
      FROM consumable_stock_current c JOIN consumable_stock_events e ON e.id=c.latest_event_id WHERE c.record_id='refill:'||NEW.id;
END;

-- trigger: stock_legacy_status
CREATE TRIGGER stock_legacy_status AFTER UPDATE OF stock_status ON consumables
WHEN NOT EXISTS(SELECT 1 FROM consumable_stock_write_guards WHERE consumable_id=NEW.id AND household_id=NEW.household_id) BEGIN
  INSERT INTO consumable_stock_events(id,record_id,household_id,consumable_id,kind,action,revision,stock_status,recorded_at,source)
    SELECT id,id,NEW.household_id,NEW.id,'state_snapshot','created',0,NEW.stock_status,strftime('%Y-%m-%dT%H:%M:%fZ','now'),'unknown'
      FROM (SELECT 'state:'||lower(hex(randomblob(16))) AS id);
  INSERT INTO consumable_stock_heads(consumable_id,household_id,record_id)
    SELECT NEW.id,NEW.household_id,id FROM consumable_stock_events WHERE household_id=NEW.household_id AND consumable_id=NEW.id AND kind='state_snapshot' ORDER BY sequence DESC LIMIT 1
    ON CONFLICT(consumable_id) DO UPDATE SET record_id=excluded.record_id;
END;

-- trigger: sync_legacy_from_pins_delete
CREATE TRIGGER sync_legacy_from_pins_delete
AFTER DELETE ON user_consumable_pins
BEGIN
  DELETE FROM user_consumable_favorites
  WHERE user_id = OLD.user_id AND consumable_id = OLD.consumable_id;
END;

-- trigger: sync_legacy_from_pins_insert
CREATE TRIGGER sync_legacy_from_pins_insert
AFTER INSERT ON user_consumable_pins
BEGIN
  INSERT OR IGNORE INTO user_consumable_favorites (
    user_id, household_id, consumable_id, favorited_at
  ) VALUES (
    NEW.user_id, NEW.household_id, NEW.consumable_id, NEW.pinned_at
  );
END;

-- trigger: sync_pins_from_legacy_delete
CREATE TRIGGER sync_pins_from_legacy_delete
AFTER DELETE ON user_consumable_favorites
BEGIN
  DELETE FROM user_consumable_pins
  WHERE user_id = OLD.user_id AND consumable_id = OLD.consumable_id;
END;

-- trigger: sync_pins_from_legacy_insert
CREATE TRIGGER sync_pins_from_legacy_insert
AFTER INSERT ON user_consumable_favorites
BEGIN
  INSERT OR IGNORE INTO user_consumable_pins (
    user_id, household_id, consumable_id, pinned_at
  ) VALUES (
    NEW.user_id, NEW.household_id, NEW.consumable_id, NEW.favorited_at
  );
END;

-- trigger: task_occurrences_completion_calendar_insert
CREATE TRIGGER task_occurrences_completion_calendar_insert
BEFORE INSERT ON task_occurrences
FOR EACH ROW
WHEN NEW.completion_calendar_version IS NOT 1
  AND EXISTS (
    SELECT 1
      FROM task_rules r
     WHERE r.id = NEW.task_rule_id
       AND r.household_id = NEW.household_id
       AND r.recurrence_basis = 'completion'
       AND r.recommended_unit IN ('month', 'year')
  )
BEGIN
  SELECT RAISE(ABORT, 'calendar-aware Worker is required for month/year completion recurrence');
END;

-- trigger: task_occurrences_manual_requires_undated_insert
CREATE TRIGGER task_occurrences_manual_requires_undated_insert
BEFORE INSERT ON task_occurrences
WHEN NEW.scheduled_for IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'manual recurrence requires an undated occurrence')
   WHERE EXISTS (
     SELECT 1 FROM task_rules r
      WHERE r.id = NEW.task_rule_id
        AND r.household_id = NEW.household_id
        AND r.recurrence_basis = 'manual'
   );
END;

-- trigger: task_occurrences_manual_requires_undated_update
CREATE TRIGGER task_occurrences_manual_requires_undated_update
BEFORE UPDATE OF scheduled_for, due_at, task_rule_id, household_id ON task_occurrences
WHEN NEW.scheduled_for IS NOT NULL
BEGIN
  SELECT RAISE(ABORT, 'manual recurrence requires an undated occurrence')
   WHERE EXISTS (
     SELECT 1 FROM task_rules r
      WHERE r.id = NEW.task_rule_id
        AND r.household_id = NEW.household_id
        AND r.recurrence_basis = 'manual'
   );
END;

-- trigger: task_occurrences_schedule_spec_insert
CREATE TRIGGER task_occurrences_schedule_spec_insert
BEFORE INSERT ON task_occurrences
FOR EACH ROW
WHEN NEW.schedule_spec_version IS NOT 1
  AND (
    (SELECT count(*) FROM task_rule_schedules s
      WHERE s.task_rule_id = NEW.task_rule_id
        AND s.household_id = NEW.household_id) > 1
    OR EXISTS (
      SELECT 1 FROM task_rule_schedules s
       WHERE s.task_rule_id = NEW.task_rule_id
         AND s.household_id = NEW.household_id
         AND (s.week_last = 1 OR s.schedule_kind = 'yearly_nth_weekday')
    )
  )
BEGIN
  SELECT RAISE(ABORT, 'multi-spec calendar rules require a schedule-spec-aware Worker');
END;

-- trigger: task_occurrences_undated_once_or_manual_insert
CREATE TRIGGER task_occurrences_undated_once_or_manual_insert
BEFORE INSERT ON task_occurrences
WHEN NEW.scheduled_for IS NULL
BEGIN
  SELECT RAISE(ABORT, 'undated occurrence requires once or manual recurrence')
   WHERE NOT EXISTS (
     SELECT 1 FROM task_rules r
      WHERE r.id = NEW.task_rule_id
        AND r.household_id = NEW.household_id
        AND r.recurrence_basis IN ('once', 'manual')
   );
END;

-- trigger: task_occurrences_undated_once_or_manual_update
CREATE TRIGGER task_occurrences_undated_once_or_manual_update
BEFORE UPDATE OF scheduled_for, due_at, task_rule_id, household_id ON task_occurrences
WHEN NEW.scheduled_for IS NULL
BEGIN
  SELECT RAISE(ABORT, 'undated occurrence requires once or manual recurrence')
   WHERE NOT EXISTS (
     SELECT 1 FROM task_rules r
      WHERE r.id = NEW.task_rule_id
        AND r.household_id = NEW.household_id
        AND r.recurrence_basis IN ('once', 'manual')
   );
END;

-- trigger: task_rule_consumables_maintenance_only
CREATE TRIGGER task_rule_consumables_maintenance_only
BEFORE INSERT ON task_rule_consumables
FOR EACH ROW
WHEN NOT EXISTS (
  SELECT 1 FROM task_rules
   WHERE id = NEW.task_rule_id
     AND household_id = NEW.household_id
     AND deadline_kind = 'maintenance'
)
BEGIN
  SELECT RAISE(ABORT, 'Task rule must be maintenance and belong to the household');
END;

-- trigger: task_rules_completion_interval_insert
CREATE TRIGGER task_rules_completion_interval_insert
BEFORE INSERT ON task_rules
WHEN NOT (
  (NEW.recurrence_basis = 'completion' AND (
    (NEW.recommended_start_value IS NULL
      AND NEW.recommended_until_value IS NULL
      AND NEW.recommended_unit IS NULL)
    OR
    (NEW.recommended_start_value IS NOT NULL
      AND NEW.recommended_until_value IS NOT NULL
      AND NEW.recommended_unit IN ('day', 'week', 'month', 'year')
      AND NEW.recommended_start_value = CAST(NEW.recommended_start_value AS INTEGER)
      AND NEW.recommended_until_value = CAST(NEW.recommended_until_value AS INTEGER)
      AND NEW.recommended_start_value BETWEEN 0 AND NEW.recommended_until_value
      AND NEW.recommended_until_value <= CASE NEW.recommended_unit
        WHEN 'day' THEN 3650
        WHEN 'week' THEN 520
        WHEN 'month' THEN 120
        WHEN 'year' THEN 10
      END)
  ))
  OR
  (NEW.recurrence_basis <> 'completion'
    AND NEW.recommended_start_value IS NULL
    AND NEW.recommended_until_value IS NULL
    AND NEW.recommended_unit IS NULL)
)
BEGIN
  SELECT RAISE(ABORT, 'invalid completion calendar interval');
END;

-- trigger: task_rules_completion_interval_update
CREATE TRIGGER task_rules_completion_interval_update
BEFORE UPDATE OF recurrence_basis, recommended_start_value, recommended_until_value, recommended_unit
ON task_rules
WHEN NOT (
  (NEW.recurrence_basis = 'completion' AND (
    (NEW.recommended_start_value IS NULL
      AND NEW.recommended_until_value IS NULL
      AND NEW.recommended_unit IS NULL)
    OR
    (NEW.recommended_start_value IS NOT NULL
      AND NEW.recommended_until_value IS NOT NULL
      AND NEW.recommended_unit IN ('day', 'week', 'month', 'year')
      AND NEW.recommended_start_value = CAST(NEW.recommended_start_value AS INTEGER)
      AND NEW.recommended_until_value = CAST(NEW.recommended_until_value AS INTEGER)
      AND NEW.recommended_start_value BETWEEN 0 AND NEW.recommended_until_value
      AND NEW.recommended_until_value <= CASE NEW.recommended_unit
        WHEN 'day' THEN 3650
        WHEN 'week' THEN 520
        WHEN 'month' THEN 120
        WHEN 'year' THEN 10
      END)
  ))
  OR
  (NEW.recurrence_basis <> 'completion'
    AND NEW.recommended_start_value IS NULL
    AND NEW.recommended_until_value IS NULL
    AND NEW.recommended_unit IS NULL)
)
BEGIN
  SELECT RAISE(ABORT, 'invalid completion calendar interval');
END;

-- trigger: task_rules_keep_undated_occurrences_once_or_manual
CREATE TRIGGER task_rules_keep_undated_occurrences_once_or_manual
BEFORE UPDATE OF recurrence_basis ON task_rules
WHEN NEW.recurrence_basis NOT IN ('once', 'manual')
BEGIN
  SELECT RAISE(ABORT, 'undated occurrence requires once or manual recurrence')
   WHERE EXISTS (
     SELECT 1 FROM task_occurrences o
      WHERE o.task_rule_id = OLD.id
        AND o.household_id = OLD.household_id
        AND o.scheduled_for IS NULL
   );
END;

-- trigger: task_rules_manual_requires_undated_occurrences
CREATE TRIGGER task_rules_manual_requires_undated_occurrences
BEFORE UPDATE OF recurrence_basis ON task_rules
WHEN NEW.recurrence_basis = 'manual'
BEGIN
  SELECT RAISE(ABORT, 'manual recurrence requires an undated occurrence')
   WHERE EXISTS (
     SELECT 1 FROM task_occurrences o
      WHERE o.task_rule_id = OLD.id
        AND o.household_id = OLD.household_id
        AND o.scheduled_for IS NOT NULL
   );
END;

-- trigger: task_rules_month_end_requires_monthly_day_insert
CREATE TRIGGER task_rules_month_end_requires_monthly_day_insert
BEFORE INSERT ON task_rules
WHEN NEW.schedule_month_end = 1
  AND (NEW.schedule_kind IS NOT 'monthly_day' OR NEW.schedule_day_of_month IS NOT 31)
BEGIN
  SELECT RAISE(ABORT, 'schedule_month_end requires monthly_day at day 31');
END;

-- trigger: task_rules_month_end_requires_monthly_day_update
CREATE TRIGGER task_rules_month_end_requires_monthly_day_update
BEFORE UPDATE OF schedule_month_end, schedule_kind, schedule_day_of_month ON task_rules
WHEN NEW.schedule_month_end = 1
  AND (NEW.schedule_kind IS NOT 'monthly_day' OR NEW.schedule_day_of_month IS NOT 31)
BEGIN
  SELECT RAISE(ABORT, 'schedule_month_end requires monthly_day at day 31');
END;
