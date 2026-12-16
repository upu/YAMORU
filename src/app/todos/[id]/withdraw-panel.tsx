"use client";

import { useActionState } from "react";
import { withdrawTodo } from "./actions";

export function WithdrawPanel({ id, title, managedItemId }: {
  id: string;
  title: string;
  managedItemId: string | null;
}) {
  const [error, submit, pending] = useActionState(withdrawTodo.bind(null, id, title, managedItemId), "");
  return (
    <details className="detail-card">
      <summary>このTodoを取り下げる</summary>
      <p>「{title}」を未完了の一覧から外します。完了記録は残りません。元には戻せません。</p>
      <form action={submit}>
        <button type="submit" disabled={pending}>取り下げる</button>
        {error && <p role="alert">{error}</p>}
      </form>
    </details>
  );
}
