import { env } from "cloudflare:workers";
import { expect, it } from "vitest";

import { applyMigrationsAfter, applyMigrationsThrough } from "./test-support/migrations";
import { addShoppingItem, finishShoppingItem, listShoppingItems } from "./shopping";

it("既存の家庭内だけで単発品目を共有し、購入と取り下げは一度だけ確定する", async () => {
  const db = env.DB;
  await applyMigrationsThrough(db, "0047_notification_poll_claims");
  await db.batch([
    db.prepare("INSERT INTO households(id,name) VALUES ('a','A'),('b','B')"),
    db.prepare("INSERT INTO users(id,email) VALUES ('a','a@example.com'),('b','b@example.com'),('c','c@example.com')"),
    db.prepare("INSERT INTO household_members(household_id,user_id) VALUES ('a','a'),('a','c'),('b','b')"),
  ]);
  await applyMigrationsAfter(db, "0047_notification_poll_claims");
  const a = { userId: "a" };
  const b = { userId: "b" };
  const c = { userId: "c" };
  await expect(listShoppingItems(db, null)).rejects.toThrow();
  await expect(addShoppingItem(db, { userId: "unknown" }, "塩")).rejects.toThrow();
  await expect(addShoppingItem(db, a, "　")).rejects.toThrow();
  const id = await addShoppingItem(db, a, " ナンプラー ");
  expect(await listShoppingItems(db, b)).toEqual([]);
  expect(await finishShoppingItem(db, b, id, "bought")).toBe(false);
  expect(await listShoppingItems(db, c)).toEqual([{ id, name: "ナンプラー" }]);
  expect(await finishShoppingItem(db, c, id, "bought")).toBe(true);
  expect(await finishShoppingItem(db, a, id, "withdrawn")).toBe(false);
  const second = await addShoppingItem(db, a, "塩");
  expect(await finishShoppingItem(db, a, second, "withdrawn")).toBe(true);
  expect(await listShoppingItems(db, a)).toEqual([]);
  expect(await db.prepare("SELECT status FROM shopping_items ORDER BY status").all().then(r => r.results))
    .toEqual([{ status: "bought" }, { status: "withdrawn" }]);
  for (const table of ["consumables", "task_occurrences"]) {
    expect(await db.prepare("SELECT count(*) FROM " + table).first("count(*)")).toBe(0);
  }
  await db.prepare("DELETE FROM households WHERE id='a'").run();
  expect(await db.prepare("SELECT count(*) FROM shopping_items").first("count(*)")).toBe(0);
});
