"use client";

import { useTransition } from "react";
import { Trash2 } from "lucide-react";
import { hapusProdukToko, hapusSemuaDataToko, hapusTransaksiToko } from "../actions";

export function DeleteProductButton({
  storeId,
  productId,
  productName,
}: {
  storeId: string;
  productId: string;
  productName: string;
}) {
  const [isPending, startTransition] = useTransition();

  function handleDelete() {
    if (!confirm(`Hapus produk "${productName}" beserta semua riwayat transaksi dan prediksinya?`)) {
      return;
    }
    startTransition(async () => {
      const res = await hapusProdukToko(storeId, productId);
      if (!res.ok) alert(res.message);
    });
  }

  return (
    <button
      type="button"
      onClick={handleDelete}
      disabled={isPending}
      className="inline-flex items-center gap-1 rounded-md border border-danger/30 bg-danger-bg px-2.5 py-1 text-xs font-semibold text-danger transition hover:opacity-80 disabled:opacity-50"
    >
      <Trash2 className="h-3.5 w-3.5" />
      {isPending ? "Menghapus..." : "Hapus"}
    </button>
  );
}

export function DeleteTransactionButton({
  storeId,
  transactionId,
  invoiceNo,
}: {
  storeId: string;
  transactionId: string;
  invoiceNo: string;
}) {
  const [isPending, startTransition] = useTransition();

  function handleDelete() {
    if (!confirm(`Hapus transaksi "${invoiceNo}"? Stok produk akan otomatis disesuaikan kembali.`)) {
      return;
    }
    startTransition(async () => {
      const res = await hapusTransaksiToko(storeId, transactionId);
      if (!res.ok) alert(res.message);
    });
  }

  return (
    <button
      type="button"
      onClick={handleDelete}
      disabled={isPending}
      className="inline-flex items-center gap-1 rounded-md border border-danger/30 bg-danger-bg px-2.5 py-1 text-xs font-semibold text-danger transition hover:opacity-80 disabled:opacity-50"
    >
      <Trash2 className="h-3.5 w-3.5" />
      {isPending ? "Menghapus..." : "Hapus"}
    </button>
  );
}

export function ClearStoreDataButton({
  storeId,
  storeName,
}: {
  storeId: string;
  storeName: string;
}) {
  const [isPending, startTransition] = useTransition();

  function handleClear() {
    if (
      !confirm(
        `Hapus SEMUA produk, transaksi, mutasi stok, dan prediksi milik "${storeName}"? Tindakan ini tidak bisa dibatalkan.`,
      )
    ) {
      return;
    }
    startTransition(async () => {
      const res = await hapusSemuaDataToko(storeId);
      if (!res.ok) alert(res.message);
    });
  }

  return (
    <button
      type="button"
      onClick={handleClear}
      disabled={isPending}
      className="inline-flex items-center gap-1.5 rounded-lg border border-danger/30 bg-danger-bg px-3 py-1.5 text-xs font-semibold text-danger transition hover:opacity-80 disabled:opacity-50"
    >
      <Trash2 className="h-3.5 w-3.5" />
      {isPending ? "Menghapus..." : "Hapus Semua Data"}
    </button>
  );
}
