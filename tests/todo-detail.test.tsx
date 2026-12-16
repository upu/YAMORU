// @vitest-environment jsdom
import "@testing-library/jest-dom/vitest";

import { cleanup, render, screen, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

const {
  getD1ContextMock,
  listConsumablesForTaskRuleMock,
  loadActorNameMock,
  loadHouseholdMembersMock,
  loadTodoDetailMock,
  notFoundMock,
  requireUserMock,
} = vi.hoisted(() => ({
  getD1ContextMock: vi.fn(),
  listConsumablesForTaskRuleMock: vi.fn(),
  loadActorNameMock: vi.fn(),
  loadHouseholdMembersMock: vi.fn(),
  loadTodoDetailMock: vi.fn(),
  notFoundMock: vi.fn(() => {
    throw new Error("NEXT_NOT_FOUND");
  }),
  requireUserMock: vi.fn(),
}));

vi.mock("../src/lib/auth/current-user", () => ({ requireUser: requireUserMock }));
vi.mock("../src/lib/d1/context", () => ({ getD1Context: getD1ContextMock }));
vi.mock("../src/lib/d1/todos", () => ({ loadTodoDetail: loadTodoDetailMock }));
vi.mock("../src/lib/d1/consumables", () => ({
  listConsumablesForTaskRule: listConsumablesForTaskRuleMock,
}));
vi.mock("../src/lib/d1/profiles", () => ({
  FALLBACK_OTHER_MEMBER_NAME: "メンバー",
  FALLBACK_SELF_ACTOR_NAME: "自分",
  loadActorName: loadActorNameMock,
  loadHouseholdMembers: loadHouseholdMembersMock,
}));
vi.mock("next/navigation", () => ({ notFound: notFoundMock }));
vi.mock("../src/features/todos/actions/completion", () => ({
  undoMaintenanceTaskCompletion: vi.fn(),
}));
vi.mock("../src/features/todos/actions/correction", () => ({
  correctCompletionOccurredAt: vi.fn(),
  correctCompletionPerformer: vi.fn(),
}));

import TodoDetailPage, {
  TodoDetailContent,
  type TodoDetailData,
} from "../src/app/todos/[id]/page";

const MEMBERS = [
  { nickname: "ぽっぷ", userId: "user-1" },
  { nickname: "たろう", userId: "user-2" },
];

function todo(overrides: Partial<TodoDetailData> = {}): TodoDetailData {
  return {
    assigneeUserId: null,
    completion: null,
    consumables: [],
    dueAt: "2026-09-01T15:00:00.000Z",
    id: "occurrence-1",
    isCompleted: false,
    isMaintenance: false,
    managedItemId: "item-1",
    managedItemName: "猫の浄水器",
    note: null,
    recurrenceBasis: "once",
    recurrenceLabel: "繰り返しなし",
    scheduledFor: "2026-09-01T15:00:00.000Z",
    taskRuleId: "rule-1",
    title: "フィルターの申請",
    ...overrides,
  };
}

function completedTodo(overrides: Partial<TodoDetailData> = {}): TodoDetailData {
  return todo({
    completion: {
      occurredAt: "2026-09-03T15:00:00.000Z",
      performedByUserId: "user-2",
      performerName: "たろう",
    },
    isCompleted: true,
    ...overrides,
  });
}

function renderDetail(data: TodoDetailData) {
  return render(
    <TodoDetailContent
      actorName="ぽっぷ"
      currentUserId="user-1"
      members={MEMBERS}
      todo={data}
    />,
  );
}

function pendingRow(overrides: Record<string, unknown> = {}) {
  return {
    assignee_user_id: null,
    completed_activity_log_id: null,
    deadline_kind: "strict",
    due_at: "2026-09-01T15:00:00.000Z",
    id: "occurrence-1",
    interval_anchor_on: null,
    interval_count: null,
    interval_unit: null,
    managed_item_id: null,
    managed_item_name: null,
    occurred_at: null,
    performed_by_user_id: null,
    recommended_start_offset: 0,
    recommended_start_value: null,
    recommended_unit: null,
    recommended_until_offset: 0,
    recommended_until_value: null,
    recurrence_basis: "once",
    scheduled_for: "2026-09-01T15:00:00.000Z",
    schedule_kind: null,
    schedule_specs: null,
    status: "pending",
    task_rule_id: "rule-1",
    title: "通知書が届いたら申請",
    ...overrides,
  };
}

beforeEach(() => {
  vi.clearAllMocks();
  requireUserMock.mockResolvedValue({ id: "user-1" });
  getD1ContextMock.mockResolvedValue({ db: {}, session: { userId: "user-1" } });
  loadHouseholdMembersMock.mockResolvedValue(MEMBERS);
  listConsumablesForTaskRuleMock.mockResolvedValue([]);
});

afterEach(cleanup);

describe("未完了Todoの詳細(TodoDetailContent)", () => {
  it("メンテナンスTodoでは関連する消耗品を参照し、追加操作へ進める", () => {
    renderDetail(todo({
      consumables: [{
        id: "consumable-1",
        name: "交換フィルター",
        stockStatus: "available",
      }],
      isMaintenance: true,
    }));

    const section = screen.getByRole("region", { name: "関連する消耗品" });
    expect(within(section).getByRole("link", { name: "交換フィルター" }))
      .toHaveAttribute("href", "/consumables/consumable-1");
    expect(within(section).getByRole("button", { name: "消耗品を追加" }))
      .toBeInTheDocument();
  });

  it("期限のあるTodoでは関連付け編集を表示しない", () => {
    renderDetail(todo({
      consumables: [{
        id: "consumable-1",
        name: "交換フィルター",
        stockStatus: "available",
      }],
    }));

    const section = screen.getByRole("region", { name: "関連する消耗品" });
    expect(within(section).getByRole("link", { name: "交換フィルター" }))
      .toBeInTheDocument();
    expect(within(section).queryByRole("button", { name: "消耗品を追加" }))
      .not.toBeInTheDocument();
  });

  // Issue #395: 期限のあるTodoはDBが関連を持てないため、関連も追加導線もない。
  // 見出しだけが残る空カードを置かない。
  it("期限のあるTodoで関連する消耗品が0件なら、カードごと表示しない", () => {
    renderDetail(todo());

    expect(screen.queryByRole("region", { name: "関連する消耗品" }))
      .not.toBeInTheDocument();
  });

  // Issue #392: 担当は読み取り専用の一項目ではなく、その場で変更できる操作に
  // なった(値はそちらのselectが示す)。ここでは内容側の項目だけを見る。
  it("Todo名、状態、繰り返し、関連する管理対象、予定日を表示する", () => {
    renderDetail(todo({ assigneeUserId: "user-1" }));

    expect(screen.getByRole("heading", { level: 1, name: "フィルターの申請" }))
      .toBeInTheDocument();
    expect(screen.getByText("未完了")).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "猫の浄水器" })).toHaveAttribute(
      "href",
      "/managed-items/item-1",
    );
    expect(screen.getByText("繰り返しなし")).toBeInTheDocument();
    expect(screen.getByText("2026年9月2日")).toBeInTheDocument();
  });

  // Issue #391: 詳細画面の戻る導線を備品・消耗品とそろえ、Todo一覧を固定の
  // 戻り先としてページ最上部に置く(#264では置かない判断だった)。
  it("ページ最上部からTodo一覧へ戻れる", () => {
    renderDetail(todo());

    const backNav = screen.getByRole("navigation", { name: "ページ移動" });
    expect(within(backNav).getByRole("link", { name: "← Todo一覧へ戻る" }))
      .toHaveAttribute("href", "/todos");
  });

  // Issue #244: Todo名直下の言い直し説明文は表示しない。
  it("Todo名直下に画面内容を言い直す説明文を表示しない", () => {
    renderDetail(todo());

    expect(
      screen.queryByText("このTodoの内容と、いまの予定・担当を確認できます。"),
    ).not.toBeInTheDocument();
  });

  it("管理対象がなければ関連なしと表示する", () => {
    renderDetail(todo({ managedItemId: null, managedItemName: null }));

    // Issue #395: 関連付けがないTodoでは、その行自体を置かない。
    expect(screen.queryByText("関連する管理対象なし")).not.toBeInTheDocument();
    expect(screen.queryByText("関連する管理対象")).not.toBeInTheDocument();
    expect(screen.queryByRole("link", { name: "猫の浄水器" })).not.toBeInTheDocument();
  });

  it("予定日未定のTodoは予定日を未定として表示する", () => {
    renderDetail(todo({ dueAt: null, scheduledFor: null }));

    expect(screen.getByText("このTodoを取り下げる")).toBeInTheDocument();
    expect(screen.getByText("未定")).toBeInTheDocument();
  });

  it.each([
    todo(),
    completedTodo({ dueAt: null, scheduledFor: null }),
    todo({ dueAt: null, scheduledFor: null, mustCompleteBy: "2026-10-01" }),
    todo({ dueAt: null, scheduledFor: null, recurrenceBasis: "manual" }),
  ])("期限あり・完了済み・繰り返しには取り下げを出さない %#", (item) => {
    renderDetail(item);
    expect(screen.queryByText("このTodoを取り下げる")).not.toBeInTheDocument();
  });

  // Issue #329 / YDR-047
  it("メモがあれば独立した節で改行を保ったまま表示する", () => {
    renderDetail(todo({ note: "除去剤を1本入れる。\n水だけで2回すすぐ。" }));

    const section = screen.getByRole("region", { name: "メモ" });
    expect(section).toHaveTextContent("除去剤を1本入れる。");
    expect(section).toHaveTextContent("水だけで2回すすぐ。");
  });

  it("メモ未設定のTodoではメモの節自体を置かない", () => {
    renderDetail(todo());

    expect(screen.queryByRole("region", { name: "メモ" })).not.toBeInTheDocument();
  });

  it("完了済みTodoでも現在のメモを確認できる", () => {
    renderDetail(todo({
      completion: {
        occurredAt: "2026-09-01T15:00:00.000Z",
        performedByUserId: "user-1",
        performerName: "ぽっぷ",
      },
      isCompleted: true,
      note: "除去剤を1本入れる。",
    }));

    expect(screen.getByRole("region", { name: "メモ" }))
      .toHaveTextContent("除去剤を1本入れる。");
  });

  // Issue #325 / YDR-046: 予定日を持たない方式であることは「繰り返し」の行が
  // 伝えるため、「予定日: 未定」を重ねて出さない。
  it("必要になったら繰り返すTodoは繰り返し方だけを示し、予定日の行を出さない", () => {
    renderDetail(todo({
      dueAt: null,
      recurrenceBasis: "manual",
      recurrenceLabel: "必要になったら繰り返す",
      scheduledFor: null,
    }));

    expect(screen.getByText("必要になったら繰り返す")).toBeInTheDocument();
    expect(screen.queryByText("予定日")).not.toBeInTheDocument();
    expect(screen.queryByText("未定")).not.toBeInTheDocument();
  });

  it("延期して期限が予定日とずれているときだけ現在の期限を表示する", () => {
    const { unmount } = renderDetail(todo());
    expect(screen.queryByText("現在の期限")).not.toBeInTheDocument();
    unmount();

    renderDetail(todo({ dueAt: "2026-09-10T15:00:00.000Z" }));
    expect(screen.getByText("現在の期限")).toBeInTheDocument();
    expect(screen.getByText("2026年9月11日")).toBeInTheDocument();
  });

  it("完了日基準Todoでは推奨期間の上限として期限を表示し、推奨期間を確認できる", () => {
    renderDetail(todo({
      dueAt: "2026-09-30T15:00:00.000Z",
      isMaintenance: true,
      recurrenceBasis: "completion",
      recurrenceLabel: "完了から4〜8週間後",
    }));

    expect(screen.getByText("推奨期間の上限")).toBeInTheDocument();
    expect(screen.getByText("完了から4〜8週間後")).toBeInTheDocument();
  });

  it("繰り返しなし・未完了Todoでは、Todoの内容の見出し横から編集画面へ移動でき、実施記録の修正は出さない", () => {
    renderDetail(todo());

    expect(screen.getByRole("link", { name: "Todoを編集" })).toHaveAttribute(
      "href",
      "/todos/occurrence-1/edit",
    );
    expect(screen.queryByRole("button", { name: /修正/u })).not.toBeInTheDocument();
  });

  it("未完了の繰り返しTodoも同じ編集画面へ移動できる", () => {
    renderDetail(todo({ recurrenceBasis: "calendar", recurrenceLabel: "毎月末" }));

    expect(screen.getByRole("link", { name: "Todoを編集" })).toHaveAttribute(
      "href",
      "/todos/occurrence-1/edit",
    );
  });

  // Issue #227 / YDR-032、#244で「繰り返し」の一項目へ統合。
  it("定例日基準Todoでは実際の定例条件を繰り返しの一項目として表示する", () => {
    renderDetail(todo({ recurrenceBasis: "calendar", recurrenceLabel: "毎月末" }));

    expect(screen.getByText("繰り返し")).toBeInTheDocument();
    expect(screen.getByText("毎月末")).toBeInTheDocument();
  });
});

describe("完了済みTodoの詳細(TodoDetailContent、Issue #205)", () => {
  it("完了状態と、現在有効な実施日・実施者を表示する", () => {
    renderDetail(completedTodo());

    expect(screen.getByText("完了")).toBeInTheDocument();
    expect(screen.getByText("2026年9月4日")).toBeInTheDocument();
    expect(screen.getByText("たろう")).toBeInTheDocument();
    // 完了済みTodoでは担当ではなく実施者を示す。
    expect(screen.queryByText("担当")).not.toBeInTheDocument();
  });

  // Issue #391: 完了済みTodoの詳細も同じ位置・同じ表現で戻れる。
  it("ページ最上部からTodo一覧へ戻れる", () => {
    renderDetail(completedTodo());

    expect(screen.getByRole("link", { name: "← Todo一覧へ戻る" }))
      .toHaveAttribute("href", "/todos");
  });

  it("実施記録の修正から訂正と完了取消を選べる", () => {
    renderDetail(completedTodo());

    expect(
      screen.getByRole("heading", { name: "実施記録を修正" }),
    ).toBeInTheDocument();
    expect(
      screen.getByRole("button", { name: "フィルターの申請を修正" }),
    ).toBeInTheDocument();
  });

  it("完了済みTodoの内容編集は出さない", () => {
    renderDetail(completedTodo());

    expect(
      screen.queryByRole("link", { name: "Todoを編集" }),
    ).not.toBeInTheDocument();
    expect(screen.queryByText(/繰り返しのあるTodoの内容は/u)).not.toBeInTheDocument();
  });

  it("管理対象に紐づかない完了済みTodoも同じ画面で扱える", () => {
    renderDetail(completedTodo({ managedItemId: null, managedItemName: null }));

    // Issue #395: 関連付けがないTodoでは、その行自体を置かない。
    expect(screen.queryByText("関連する管理対象なし")).not.toBeInTheDocument();
    expect(screen.queryByText("関連する管理対象")).not.toBeInTheDocument();
    expect(
      screen.getByRole("button", { name: "フィルターの申請を修正" }),
    ).toBeInTheDocument();
  });

  // Issue #244: 未完了・完了済みのどちらでも、同じ表現で繰り返し条件を確認できる。
  it("完了済みTodoでも未完了と同じ表現で繰り返し条件を表示する", () => {
    renderDetail(completedTodo({
      recurrenceBasis: "completion",
      recurrenceLabel: "完了から4〜8週間後",
    }));

    expect(screen.getByText("繰り返し")).toBeInTheDocument();
    expect(screen.getByText("完了から4〜8週間後")).toBeInTheDocument();
  });
});

describe("Todo詳細(TodoDetailPage、サーバーコンポーネント)", () => {
  // Issue #392: 担当予定者の名前は担当のselectがメンバー一覧から解決するため、
  // 取得経路では現在の担当のuser_idがそのまま渡ることを確かめる。
  it("現在の家庭のTodoを読み出し、現在の担当を選択済みで表示する", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({ assignee_user_id: "user-2" }));
    loadActorNameMock.mockResolvedValue("ぽっぷ");

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(loadTodoDetailMock).toHaveBeenCalledWith(
      {},
      { userId: "user-1" },
      "occurrence-1",
    );
    expect(screen.getByRole("heading", { level: 1, name: "通知書が届いたら申請" }))
      .toBeInTheDocument();
    expect(screen.getByLabelText("通知書が届いたら申請の担当")).toHaveValue("user-2");
  });

  it("完了済みTodoでは訂正後の実施日時と実施者名を表示する(YDR-026)", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      completed_activity_log_id: "log-1",
      // 訂正済みの有効値がloadTodoDetailから返る。
      occurred_at: "2026-08-20T15:00:00.000Z",
      performed_by_user_id: "user-2",
      status: "completed",
    }));
    loadActorNameMock.mockResolvedValue("たろう");

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("完了")).toBeInTheDocument();
    expect(screen.getByText("2026年8月21日")).toBeInTheDocument();
    expect(screen.getByText("たろう")).toBeInTheDocument();
    expect(loadActorNameMock).toHaveBeenCalledWith(
      {},
      { userId: "user-1" },
      "user-2",
      "メンバー",
    );
  });

  it("毎月末の定例日基準Todoでは「毎月末」を表示する(Issue #227 / YDR-032)", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      recurrence_basis: "calendar",
      schedule_kind: "monthly_day",
      schedule_specs: JSON.stringify([{
        dayOfMonth: 31,
        dayOfWeek: 0,
        kind: "monthly_day",
        month: 0,
        monthEnd: 1,
        weekLast: 0,
        weekOfMonth: 0,
      }]),
    }));

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("繰り返し")).toBeInTheDocument();
    expect(screen.getByText("毎月末")).toBeInTheDocument();
  });

  // Issue #99 / YDR-037
  it("固定間隔Todoでは起点日と間隔を繰り返しの一項目として表示する", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      interval_anchor_on: "2026-08-01",
      interval_count: 10,
      interval_unit: "day",
      recurrence_basis: "interval",
    }));

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("繰り返し")).toBeInTheDocument();
    expect(screen.getByText("8月1日から10日ごと")).toBeInTheDocument();
  });

  it("2週ごとの固定間隔Todoは隔週と分かるように表示する", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      interval_anchor_on: "2026-08-03",
      interval_count: 2,
      interval_unit: "week",
      recurrence_basis: "interval",
    }));

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("8月3日から2週間ごと(隔週)")).toBeInTheDocument();
  });

  // Issue #244: 保存済みのrecommended_start_offset/recommended_until_offsetから
  // 推奨期間を組み立てる(loadTodoDetailへの追加取得)。
  it("完了日基準Todoでは推奨開始・上限の日数から具体的な推奨期間を表示する", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      deadline_kind: "maintenance",
      recommended_start_offset: 28,
      recommended_until_offset: 56,
      recurrence_basis: "completion",
    }));

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("完了から4〜8週間後")).toBeInTheDocument();
  });

  it("完了日基準Todoの推奨期間が7で割り切れない場合は日数で表示する", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      deadline_kind: "maintenance",
      recommended_start_offset: 10,
      recommended_until_offset: 20,
      recurrence_basis: "completion",
    }));

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("完了から10〜20日後")).toBeInTheDocument();
  });

  it("完了日基準Todoの推奨開始と上限が同じ場合は値を重複させない", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      deadline_kind: "maintenance",
      recommended_start_offset: 28,
      recommended_until_offset: 28,
      recurrence_basis: "completion",
    }));

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("完了から4週間後")).toBeInTheDocument();
  });

  it("完了日基準Todoの月単位を日数へ言い換えず表示する", async () => {
    loadTodoDetailMock.mockResolvedValue(pendingRow({
      deadline_kind: "maintenance",
      recommended_start_value: 1,
      recommended_unit: "month",
      recommended_until_value: 2,
      recurrence_basis: "completion",
    }));

    render(await TodoDetailPage({ params: Promise.resolve({ id: "occurrence-1" }) }));

    expect(screen.getByText("完了から1〜2か月後")).toBeInTheDocument();
  });

  it("他家庭のTodoは見つからないものとして扱う", async () => {
    loadTodoDetailMock.mockResolvedValue(null);

    await expect(
      TodoDetailPage({ params: Promise.resolve({ id: "occurrence-x" }) }),
    ).rejects.toThrow("NEXT_NOT_FOUND");
    expect(notFoundMock).toHaveBeenCalled();
    expect(loadActorNameMock).not.toHaveBeenCalled();
  });
});
