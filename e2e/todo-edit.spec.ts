import {
  E2E_OWNER_USER_ID,
  expect,
  login,
  seedManagedItem,
  seedOwnerHousehold,
  test,
} from "./support/fixtures";
import { createIntervalTask, createOneTimeTask } from "../src/lib/d1/todos";
import { addDaysToTokyoDateUtcIso, PHASE_ONE_TIME_ZONE } from "../src/app/time-zone";

const ORIGINAL_TITLE = "通知書が届いたら申請";
const EDITED_TITLE = "申請書を郵送する";
const MANAGED_ITEM_NAME = "リビングのエアコン";

let managedItemId: string;

// アプリと同じAsia/Tokyoの暦日で、date入力へ渡すYYYY-MM-DDを作る。
// en-CAはYYYY-MM-DD形式を返す。
function toTokyoDateString(date: Date): string {
  return new Intl.DateTimeFormat("en-CA", {
    day: "2-digit",
    month: "2-digit",
    timeZone: PHASE_ONE_TIME_ZONE,
    year: "numeric",
  }).format(date);
}

function tokyoDateStringAfter(days: number): string {
  const iso = addDaysToTokyoDateUtcIso(toTokyoDateString(new Date()), days);
  if (iso === null) throw new Error("予定日を計算できなかった");
  return toTokyoDateString(new Date(iso));
}

async function seedUndatedTodo(db: D1Database): Promise<void> {
  await seedOwnerHousehold(db);
  // Issue #357: 分類そのものは確かめないため、有効な分類はfixturesへ任せる。
  managedItemId = await seedManagedItem(db, MANAGED_ITEM_NAME);
  // 予定日未定・管理対象なし・担当なしのTodoから編集を始める(YDR-030)。
  await createOneTimeTask(db, { userId: "owner" }, {
    managedItemId: null,
    scheduledFor: null,
    title: ORIGINAL_TITLE,
  });
}

test.beforeEach(async ({ db }) => {
  await seedUndatedTodo(db);
});

test("Todo一覧からTodo詳細を開き、名前・予定日・担当・管理対象を編集して各画面へ反映する", async ({
  page,
}) => {
  await login(page);

  await page.goto("/todos");
  await page.getByRole("link", { name: ORIGINAL_TITLE }).click();
  await expect(page).toHaveURL(/\/todos\/[^/]+$/u);
  await expect(page.getByRole("heading", { level: 1, name: ORIGINAL_TITLE })).toBeVisible();
  const summary = page.getByRole("region", { name: "Todoの内容" });
  // Issue #395: 関連付けがないTodoでは、その行自体を置かない。
  await expect(summary.getByText("関連する管理対象")).toHaveCount(0);
  await expect(summary.getByText("未定", { exact: true })).toBeVisible();
  // Issue #392: 担当は「Todoの内容」の読み取り専用の項目ではなく、その場で
  // 変更できる操作として持つ。未設定は「誰でも可」を選んだ状態。
  await expect(page.getByLabel(`${ORIGINAL_TITLE}の担当`)).toHaveValue("");
  const detailUrl = page.url();

  // キャンセルでは保存しない。
  await page.getByRole("link", { name: "編集" }).click();
  await page.getByLabel("Todo名").fill("保存しない名前");
  await page.getByRole("link", { name: "キャンセル" }).click();
  await expect(page).toHaveURL(detailUrl);
  await expect(page.getByRole("heading", { level: 1, name: ORIGINAL_TITLE })).toBeVisible();

  await page.getByRole("link", { name: "編集" }).click();
  await page.getByLabel("Todo名").fill(EDITED_TITLE);
  await page.getByLabel("予定日").fill(tokyoDateStringAfter(3));
  await page.getByLabel("担当").selectOption({ label: "家族Aさん" });
  await page.getByRole("searchbox", { name: "管理対象を検索" }).fill("エアコン");
  await page.getByRole("radio", { name: MANAGED_ITEM_NAME }).check();
  await page.getByRole("button", { name: "変更を保存" }).click();

  await expect(page).toHaveURL(detailUrl);
  await expect(page.getByRole("heading", { level: 1, name: EDITED_TITLE })).toBeVisible();
  await expect(summary.getByRole("link", { name: MANAGED_ITEM_NAME })).toBeVisible();
  await expect(summary.getByText("未定", { exact: true })).toHaveCount(0);
  await expect(page.getByLabel(`${EDITED_TITLE}の担当`)).toHaveValue(E2E_OWNER_USER_ID);

  // ホーム(近日)と管理対象の詳細にも、変更後の内容が反映される。
  await page.goto("/");
  await expect(page.getByRole("link", { name: EDITED_TITLE })).toBeVisible();
  await page.goto(`/managed-items/${managedItemId}`);
  await expect(page.getByText(EDITED_TITLE, { exact: true })).toBeVisible();
});

test("繰り返しTodoの今回の予定日と期限を一緒に前倒しする", async ({ db, page }) => {
  await createIntervalTask(db, { userId: E2E_OWNER_USER_ID }, {
    title: "家族で点検", managedItemId: null, intervalUnit: "week", intervalCount: 1,
    intervalAnchorOn: tokyoDateStringAfter(7),
  });
  await login(page);
  await page.goto("/todos");
  await page.getByRole("link", { name: "家族で点検" }).click();
  await page.getByRole("link", { name: "編集" }).click();
  const earlier = tokyoDateStringAfter(3);
  await page.getByLabel("今回の予定日").fill(earlier);
  await page.getByLabel("現在の期限").fill(earlier);
  await page.getByRole("region", { name: "今回のTodo" }).locator("button[type=submit]").click();
  await page.getByRole("link", { name: "編集" }).click();
  await expect(page.getByLabel("今回の予定日")).toHaveValue(earlier);
  await expect(page.getByLabel("現在の期限")).toHaveValue(earlier);
});
