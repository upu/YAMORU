"use server";

import { revalidatePath } from "next/cache";
import { getD1Context } from "../lib/d1/context";
import { addShoppingItem, finishShoppingItem } from "../lib/d1/shopping";

export async function addItem(_previous: string, form: FormData) {
  const name = form.get("name");
  if (typeof name !== "string") return "品名を入力してください。";
  const { db, session } = await getD1Context();
  try {
    await addShoppingItem(db, session, name);
  } catch (error) {
    if (error instanceof RangeError) return "品名は1〜100文字で入力してください。";
    return "買い物を追加できませんでした。時間をおいてもう一度お試しください。";
  }
  revalidatePath("/");
  return "";
}

export async function finishItem(_previous: string, form: FormData) {
  const id = form.get("id");
  const intent = form.get("intent");
  if (typeof id !== "string" || (intent !== "bought" && intent !== "withdrawn")) {
    return "買い物を選び直してください。";
  }
  const { db, session } = await getD1Context();
  try {
    await finishShoppingItem(db, session, id, intent);
  } catch {
    return "買い物を更新できませんでした。時間をおいてもう一度お試しください。";
  }
  revalidatePath("/");
  return "";
}
