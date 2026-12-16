"use client";

import { useActionState, useState } from "react";
import type { ShoppingItem } from "../lib/d1/shopping";
import { addItem, finishItem } from "./shopping-actions";
import styles from "./shopping-candidates.module.css";

export function ShoppingItemForm({ item }: { item?: ShoppingItem }) {
  const [error, submit, pending] = useActionState(item ? finishItem : addItem, "");
  return (
    <form action={submit} aria-label={item?.name ?? "買い物を追加"} className={styles.form}>
      {item ? (
        <>
          <input name="id" type="hidden" value={item.id} />
          <button disabled={pending} name="intent" value="bought">買った</button>
          <button disabled={pending} name="intent" value="withdrawn">取り下げる</button>
        </>
      ) : (
        <>
          <input aria-label="今回だけ買うもの" name="name" placeholder="今回だけ買うもの" required />
          <button disabled={pending} type="submit">追加</button>
        </>
      )}
      {error && <span role="alert">{error}</span>}
    </form>
  );
}

export function ShoppingHeader({ count }: { count: number }) {
  const [open, setOpen] = useState(false);
  return (
    <>
      <div className={`section-heading ${styles.heading}`}>
        <h2 id="shopping-candidates-title">買っておきたいもの</h2>
        <span aria-label={`${String(count)}件`} className="count">{count}</span>
        <button
          aria-expanded={open}
          aria-label={open ? "入力欄を閉じる" : "今回だけ買うものを追加"}
          className={styles.toggle}
          onClick={() => { setOpen(!open); }}
          type="button"
        >
          {open ? "−" : "＋"}
        </button>
      </div>
      {open && <ShoppingItemForm />}
    </>
  );
}
