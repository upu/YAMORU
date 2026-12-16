import { requireCurrentHouseholdId, type D1Session } from "./authorization";

export type ShoppingItem = { id: string; name: string };

export async function listShoppingItems(db: D1Database, session: D1Session) {
  const householdId = await requireCurrentHouseholdId(db, session);
  const rows = await db.prepare(
    "SELECT id, name FROM shopping_items WHERE household_id = ?1 AND status = 'pending' ORDER BY created_at, id",
  ).bind(householdId).all<ShoppingItem>();
  return rows.results;
}

export async function addShoppingItem(db: D1Database, session: D1Session, input: string) {
  const householdId = await requireCurrentHouseholdId(db, session);
  const name = input.trim();
  if (!name || name.includes("\0") || Array.from(name).length > 100) {
    throw new RangeError("品名は1〜100文字で入力してください。");
  }
  const id = crypto.randomUUID();
  await db.prepare("INSERT INTO shopping_items (id, household_id, name) VALUES (?1, ?2, ?3)")
    .bind(id, householdId, name).run();
  return id;
}

export async function finishShoppingItem(
  db: D1Database,
  session: D1Session,
  id: string,
  status: "bought" | "withdrawn",
) {
  const householdId = await requireCurrentHouseholdId(db, session);
  const result = await db.prepare(
    `UPDATE shopping_items SET status = ?1, resolved_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
      WHERE id = ?2 AND household_id = ?3 AND status = 'pending'`,
  ).bind(status, id, householdId).run();
  return result.meta.changes > 0;
}
