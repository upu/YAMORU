# Decisions

各意思決定(YDR)を1件ずつのOKF `type: Decision`文書として管理する。この索引が、現在有効な意思決定へたどるための正本である。

## Reading rules

- `Accepted`であり、後続のYDRに`superseded_by`で置き換えられていない判断だけを現在有効として扱う。
- `Superseded`の判断は、現在の仕様ではなく過去の経緯として扱う。各文書のフロントマターにある`supersedes`/`superseded_by`から置き換え関係をたどる。
- 一部だけを置き換える関係は`partially_supersedes`/`partially_superseded_by`の`ydr_id`と`scope`で示す。元の文書は`Accepted`を維持し、`scope`に指定した判断だけを新YDRへ置き換える。残る契約を文書全体ごと除外しない。
- 従来の置換フィールドの文字列に対象範囲が併記されている場合も、索引と本文で明示された範囲だけの置換として読む。新しい部分置換は上の構造化フィールドで記録する。
- 各文書の`status`(OKF上のライフサイクル状態)と、`decision_status`(Accepted / Superseded)は別の情報である。混同しない。

## 一覧

| ID | 決定 | 状態 | 文書 |
|---|---|---|---|
| YDR-001 | まず家族専用として作る | Accepted | [ydr-001-family-first.md](ydr-001-family-first.md) |
| YDR-002 | Phase 1に最小限の管理対象を残す | Accepted | [ydr-002-minimal-managed-item.md](ydr-002-minimal-managed-item.md) |
| YDR-003 | MVPから在庫・添付・支払い・買い替えを外す | Accepted | [ydr-003-defer-inventory-attachments-payments-replacement.md](ydr-003-defer-inventory-attachments-payments-replacement.md) |
| YDR-004 | バックデート完了と完了取消をMVPに含める | Accepted | [ydr-004-backdate-and-undo-completion.md](ydr-004-backdate-and-undo-completion.md) |
| YDR-005 | Realtimeと細かな権限区別をMVPで作らない | Superseded by YDR-022(household_idとRLS必須の部分のみ) | [ydr-005-no-realtime-no-fine-grained-permissions.md](ydr-005-no-realtime-no-fine-grained-permissions.md) |
| YDR-006 | 担当者未設定を既定にする | Accepted | [ydr-006-unassigned-by-default.md](ydr-006-unassigned-by-default.md) |
| YDR-007 | 通知を長期間実機検証し、結果だけでネイティブ化しない | Superseded by YDR-009 | [ydr-007-notification-field-trial.md](ydr-007-notification-field-trial.md) |
| YDR-008 | AIを正しさの基盤にしない | Superseded by YDR-049(AIの用途を補助へ限定する部分のみ。正本境界は維持) | [ydr-008-ai-not-source-of-truth.md](ydr-008-ai-not-source-of-truth.md) |
| YDR-009 | 初期版から通知機能を外し、ホーム画面へ集約する | Superseded by YDR-050 | [ydr-009-drop-notifications-consolidate-home.md](ydr-009-drop-notifications-consolidate-home.md) |
| YDR-010 | MVPではTaskRuleごとに未解決Todoを最大1件とする | Superseded by YDR-017 | [ydr-010-single-pending-occurrence-per-task-rule.md](ydr-010-single-pending-occurrence-per-task-rule.md) |
| YDR-011 | 開封履歴を蓄積せず、最終利用日時だけを任意で保持する | Accepted | [ydr-011-last-seen-only-no-open-history.md](ydr-011-last-seen-only-no-open-history.md) |
| YDR-012 | 実施日時と記録日時、本来の予定と現在期限を分離する | Accepted（前倒し後の固定日基準の次回計算の起点はYDR-073で部分置換） | [ydr-012-separate-occurred-recorded-scheduled-due.md](ydr-012-separate-occurred-recorded-scheduled-due.md) |
| YDR-013 | 固定日基準の次回予定枠を元の予定と実際の解決日時から決める | Accepted（前倒し後に次の暦上の候補を探す起点はYDR-073で部分置換） | [ydr-013-fixed-date-next-occurrence-calculation.md](ydr-013-fixed-date-next-occurrence-calculation.md) |
| YDR-014 | 二種類の一意制約と条件付き更新で重複完了を防ぐ | Accepted | [ydr-014-unique-constraints-and-conditional-update.md](ydr-014-unique-constraints-and-conditional-update.md) |
| YDR-015 | Occurrenceを状態、ActivityLogを履歴とし、安全な条件で完了取消する | Accepted | [ydr-015-occurrence-state-activitylog-history-safe-undo.md](ydr-015-occurrence-state-activitylog-history-safe-undo.md) |
| YDR-016 | 「回ごとに残す」方式の導入時に過去分を自動生成しない | Accepted | [ydr-016-no-backfill-on-per-occurrence-mode.md](ydr-016-no-backfill-on-per-occurrence-mode.md) |
| YDR-017 | 厳密な期限とメンテナンスの推奨期間を区別する | Superseded by YDR-027(推奨期間内の開始条件の部分のみ) | [ydr-017-strict-deadline-vs-maintenance-recommended-window.md](ydr-017-strict-deadline-vs-maintenance-recommended-window.md) |
| YDR-018 | アカウント単位のニックネームを家庭内Member表示名と同一概念として扱う | Accepted | [ydr-018-account-nickname-as-member-display-name.md](ydr-018-account-nickname-as-member-display-name.md) |
| YDR-019 | 家族招待の発行・受諾・失効ライフサイクルを固定する | Superseded by YDR-023 | [ydr-019-invitation-lifecycle.md](ydr-019-invitation-lifecycle.md) |
| YDR-020 | 担当者・実施者・操作主体を区別し、保存先を固定する | Accepted | [ydr-020-assignee-performer-actor.md](ydr-020-assignee-performer-actor.md) |
| YDR-021 | 定例日基準Todoの暦規則とタイムゾーンを固定する | Accepted | [ydr-021-recurring-calendar-rules.md](ydr-021-recurring-calendar-rules.md) |
| YDR-022 | Cloudflare Workers + D1へ移行し、家庭間分離をアプリ層で実装する | Accepted | [ydr-022-cloudflare-workers-d1-migration.md](ydr-022-cloudflare-workers-d1-migration.md) |
| YDR-023 | 公開登録を閉じ、招待限定のアカウント作成と最小のパスワード運用を採用する | Superseded by YDR-024(招待token搬送方式の部分のみ) | [ydr-023-invitation-only-account-lifecycle.md](ydr-023-invitation-only-account-lifecycle.md) |
| YDR-024 | 招待の生tokenをquery stringではなくURL fragmentで搬送する | Accepted | [ydr-024-invitation-token-in-url-fragment.md](ydr-024-invitation-token-in-url-fragment.md) |
| YDR-025 | PBKDF2の反復回数をCloudflare Workersの実行上限(10万回)に合わせる | Accepted | [ydr-025-pbkdf2-iterations-within-workers-limit.md](ydr-025-pbkdf2-iterations-within-workers-limit.md) |
| YDR-026 | 実施記録の訂正を追記型の訂正イベントとして記録し、有効値を読み取り時に解決する | Accepted | [ydr-026-completion-correction-events.md](ydr-026-completion-correction-events.md) |
| YDR-027 | メンテナンス推奨期間の「そろそろ」表示を進捗率80%から開始する | Superseded by YDR-034(80%しきい値を維持した4状態化) | [ydr-027-maintenance-reminder-progress-ratio.md](ydr-027-maintenance-reminder-progress-ratio.md) |
| YDR-028 | ManagedItemの大分類、詳しい種類、タグの役割を分離する | Superseded by YDR-029(初期の表示ラベルの部分のみ) | [ydr-028-managed-item-kind-item-type-tags.md](ydr-028-managed-item-kind-item-type-tags.md) |
| YDR-029 | 大分類の表示ラベルを登録時に選びやすい短い表現へ揃える | Superseded by YDR-035 | [ydr-029-managed-item-kind-labels.md](ydr-029-managed-item-kind-labels.md) |
| YDR-030 | 一回限りTodoだけ予定日未定のOccurrenceを許す | Superseded by YDR-031(ホーム表示先の部分のみ)、YDR-046(一回限りTodoへの限定の部分のみ) | [ydr-030-undated-one-time-task-occurrences.md](ydr-030-undated-one-time-task-occurrences.md) |
| YDR-031 | 予定日未定Todoをホームの要対応表示から外し、Todo一覧で扱う | Superseded by YDR-046(manualへの予定日設定の部分のみ) | [ydr-031-undated-todos-out-of-home.md](ydr-031-undated-todos-out-of-home.md) |
| YDR-032 | 毎月の定例日指定に「月末」を固定日1〜31とは別の意味として追加する | Accepted | [ydr-032-monthly-day-month-end.md](ydr-032-monthly-day-month-end.md) |
| YDR-033 | ManagedItemの開始時期をstarted_onへ段階移行し、大分類ごとの言葉で表示する | Accepted | [ydr-033-managed-item-started-on.md](ydr-033-managed-item-started-on.md) |
| YDR-034 | メンテナンスTodoを推奨期間の進み具合に応じた4状態でホームへ表示する | Accepted | [ydr-034-maintenance-home-progress-states.md](ydr-034-maintenance-home-progress-states.md) |
| YDR-035 | ManagedItemの大分類を備品、サービス、支払い・手続きの3択にする | Superseded by YDR-036 | [ydr-035-retire-other-managed-item-kind.md](ydr-035-retire-other-managed-item-kind.md) |
| YDR-036 | ManagedItemの大分類を備品、サービス・契約の2択にする | Accepted | [ydr-036-merge-service-obligation-kinds.md](ydr-036-merge-service-obligation-kinds.md) |
| YDR-037 | 固定間隔の繰り返しを起点日と間隔日数が決める候補列として定義する | Accepted（前倒し後の固定間隔の次回計算の起点はYDR-073で部分置換） | [ydr-037-fixed-interval-recurrence.md](ydr-037-fixed-interval-recurrence.md) |
| YDR-038 | 完了日基準Todoの月・年単位を対象月の月末へ補正する | Accepted | [ydr-038-completion-calendar-intervals.md](ydr-038-completion-calendar-intervals.md) |
| YDR-039 | 繰り返しTodoの現在回、次回以降、過去回を分けて安全に編集する | Superseded by YDR-046(manualの編集画面の分割の部分のみ)（現在回の予定日を変更しないという制限はYDR-073で部分置換） | [ydr-039-safe-recurring-todo-edit.md](ydr-039-safe-recurring-todo-edit.md) |
| YDR-040 | 複数候補を持つ定例日ルールを候補指定の和集合として定義する | Accepted | [ydr-040-multi-candidate-calendar-rules.md](ydr-040-multi-candidate-calendar-rules.md) |
| YDR-041 | 詳しい種類のAI提案を明示操作の入力補助に限定し、提案と採用結果を家庭内へ記録する | Accepted | [ydr-041-ai-item-type-suggestion.md](ydr-041-ai-item-type-suggestion.md) |
| YDR-042 | 横断検索を名前一致で対象へ到達する常設機能として定義し、下部ナビゲーションの4項目目に置く | Superseded by YDR-043(検索結果の操作部分のみ) | [ydr-042-cross-cutting-search.md](ydr-042-cross-cutting-search.md) |
| YDR-043 | 横断検索の結果から既存の在庫変更とTodo完了を行えるようにする | Superseded by YDR-044(「お気に入り」の名称部分のみ) | [ydr-043-cross-search-quick-actions.md](ydr-043-cross-search-quick-actions.md) |
| YDR-044 | よく使う消耗品を「ピン留め」と呼び、DB名を段階移行する | Accepted | [ydr-044-consumable-pinning-terminology.md](ydr-044-consumable-pinning-terminology.md) |
| YDR-045 | 通常UIを1系統のコンパクト表示に統一し、初心者向けの説明は初回ヒントとヘルプへ置く | Accepted | [ydr-045-compact-ui-with-first-run-hints.md](ydr-045-compact-ui-with-first-run-hints.md) |
| YDR-046 | 必要になったら繰り返すTodoを予定日未定Occurrenceの連鎖として表す | Accepted | [ydr-046-manual-recurrence-todos.md](ydr-046-manual-recurrence-todos.md) |
| YDR-047 | Todoのメモを実施ごとの記録ではなくTaskRuleの手順として持つ | Accepted | [ydr-047-todo-note-on-task-rule.md](ydr-047-todo-note-on-task-rule.md) |
| YDR-048 | ManagedItemのタグを家庭単位のマスタと多対多の関連として保存する | Accepted | [ydr-048-managed-item-tags.md](ydr-048-managed-item-tags.md) |
| YDR-049 | 会話操作を認証された共通ユースケースへ集約する | Accepted | [ydr-049-conversation-command-boundary.md](ydr-049-conversation-command-boundary.md) |
| YDR-050 | YAMORUが通知候補を決定し会話連携先へ届ける | Accepted（v0.21.0のEvents優先だけYDR-070で置換） | [ydr-050-conversation-reminders.md](ydr-050-conversation-reminders.md) |
| YDR-051 | 必達日を各回の予定・目安とは独立した暦日として持つ | Accepted（YDR-031/046のホーム除外を部分置換） | [ydr-051-occurrence-hard-deadline.md](ydr-051-occurrence-hard-deadline.md) |
| YDR-052 | 外部クライアントの認可をD1上のOAuth 2.1認可サーバーとして実装し、許可したCIMDクライアントだけを受け付ける | Accepted（受付の既定値と追加許可はYDR-072で部分置換） | [ydr-052-oauth-authorization-server-on-d1.md](ydr-052-oauth-authorization-server-on-d1.md) |
| YDR-053 | 会話読み取りのrevisionを家庭世代で保守的に管理する | Accepted | [ydr-053-conversation-read-revisions.md](ydr-053-conversation-read-revisions.md) |
| YDR-054 | 外部commandの受付記録を業務更新と同じD1 batchで確定させる | Accepted（追加確認の未対応の記述をYDR-062で置換） | [ydr-054-integration-command-receipts.md](ydr-054-integration-command-receipts.md) |
| YDR-055 | 通知候補の発生区間と差分を永続化する | Accepted | [ydr-055-attention-candidate-intervals.md](ydr-055-attention-candidate-intervals.md) |
| YDR-056 | 個人の通知設定と配信判定を共有予定から分離する | Accepted | [ydr-056-personal-notification-policy.md](ydr-056-personal-notification-policy.md) |
| YDR-057 | 在庫の観測と補充を分け、訂正を追記する | Accepted | [ydr-057-stock-observation-and-refill-history.md](ydr-057-stock-observation-and-refill-history.md) |
| YDR-058 | MCPの回数制限と同時実行枠をD1で共有する | Accepted | [ydr-058-mcp-request-budgets.md](ydr-058-mcp-request-budgets.md) |
| YDR-059 | 通知outboxと走査の進捗をD1に永続化する | Accepted | [ydr-059-durable-notification-outbox.md](ydr-059-durable-notification-outbox.md) |
| YDR-060 | 通知の購読とcallbackの秘密を本人の接続に結び付けて保存する | Accepted（#442のEvents完了条件だけYDR-070で置換） | [ydr-060-event-subscription-boundary.md](ydr-060-event-subscription-boundary.md) |
| YDR-061 | 通知時の元対象を保持し、詳細と再送防止の保存期限を分ける | Accepted | [ydr-061-notification-source-and-retention.md](ydr-061-notification-source-and-retention.md) |
| YDR-062 | 古いpreviewの作り直しで意味のある差分が出た変更だけ、本人の追加確認を必須にする | Accepted | [ydr-062-integration-command-confirmation.md](ydr-062-integration-command-confirmation.md) |
| YDR-063 | 通知の宛先集合と結果を購読の世代ごとに保持する | Accepted（日次の送信単位はYDR-065、#442のEvents完了条件はYDR-070で部分置換） | [ydr-063-notification-recipient-results.md](ydr-063-notification-recipient-results.md) |
| YDR-064 | 署名付き通知のHTTP送信と結果保存を別々に再試行する | Accepted（#442のEvents完了条件だけYDR-070で置換） | [ydr-064-signed-notification-event-jobs.md](ydr-064-signed-notification-event-jobs.md) |
| YDR-065 | 日次まとめの本文と各候補の配信結果を別々に保持する | Accepted（#442のEvents完了条件だけYDR-070で置換） | [ydr-065-daily-notification-groups.md](ydr-065-daily-notification-groups.md) |
| YDR-066 | 通知の送信開始を接続ごとの定期実行の確保へ結び付ける | Accepted（#442のEvents完了条件だけYDR-070で置換） | [ydr-066-scheduled-event-delivery.md](ydr-066-scheduled-event-delivery.md) |
| YDR-067 | 定期取得の候補確保と案内報告を本人・接続・leaseへ束縛する | Accepted（#442のEvents完了条件だけYDR-070で置換） | [ydr-067-periodic-notification-claims.md](ydr-067-periodic-notification-claims.md) |
| YDR-068 | 検査済みIPへのTLS検証にソースから生成したRustlsを使う | Accepted（#442のEvents完了条件だけYDR-070で置換） | [ydr-068-pinned-tls-engine.md](ydr-068-pinned-tls-engine.md) |
| YDR-069 | 検査済みIPのHTTP送信を明示設定されたWorkerで使う | Accepted（#442のEvents完了条件だけYDR-070で置換） | [ydr-069-pinned-http-runtime.md](ydr-069-pinned-http-runtime.md) |
| YDR-070 | v0.21.0は無料運用を維持し、実証した定期取得で通知する | Accepted | [ydr-070-free-polling-first.md](ydr-070-free-polling-first.md) |
| YDR-071 | 通知への返答を保存済みの元対象へ結び付ける | Accepted | [ydr-071-notification-reply-reference.md](ydr-071-notification-reply-reference.md) |
| YDR-072 | ChatGPTを標準許可し、環境変数を追加許可に使う | Accepted | [ydr-072-chatgpt-default-client.md](ydr-072-chatgpt-default-client.md) |
| YDR-073 | 繰り返しTodoの今回の予定を前倒しする | Accepted | [ydr-073-advance-occurrence.md](ydr-073-advance-occurrence.md) |

## 新しい意思決定の追加

新しいYDRは、この一覧への追記と、対応する個別ファイルの追加を同じ変更内で行う。既存のAcceptedな判断を変更する場合は、新しいYDRを追加する。全面置換は双方の`supersedes`/`superseded_by`、部分置換は双方の`partially_supersedes`/`partially_superseded_by`に置き換える判断の範囲を明記する。
