"use server";

import { revalidatePath } from "next/cache";
import { createClient } from "@/lib/supabase/server";

export type ActionResult = {
  ok: boolean;
  message: string;
};

export type CsvImportRow = {
  stock_code: string;
  name: string;
  unit: string;
  unit_price: number;
  reorder_threshold: number;
  date: string;
  type: "SALE" | "PURCHASE";
  quantity: number;
  note?: string;
};

export async function seedDemoToko(storeId: string, days = 40): Promise<ActionResult> {
  if (!storeId) {
    return { ok: false, message: "ID toko tidak valid." };
  }

  const supabase = await createClient();
  const { data, error } = await supabase.rpc("admin_seed_store_demo", {
    p_store_id: storeId,
    p_days: days,
  });

  if (error) {
    return { ok: false, message: `Gagal membuat data demo: ${error.message}` };
  }

  const res = (data ?? {}) as { products_created?: number; transactions_created?: number };
  revalidatePath("/toko");
  revalidatePath("/dasbor");
  return {
    ok: true,
    message: `Berhasil! ${res.products_created ?? 0} produk baru dan ${res.transactions_created ?? 0} transaksi demo (${days} hari) ditambahkan.`,
  };
}

export async function importCsvToko(storeId: string, rows: CsvImportRow[]): Promise<ActionResult> {
  if (!storeId) {
    return { ok: false, message: "ID toko tidak valid." };
  }
  if (!rows || rows.length === 0) {
    return { ok: false, message: "File CSV kosong atau format baris tidak valid." };
  }

  const supabase = await createClient();
  const { data, error } = await supabase.rpc("admin_import_store_data", {
    p_store_id: storeId,
    p_items: rows,
  });

  if (error) {
    return { ok: false, message: `Gagal import CSV: ${error.message}` };
  }

  const res = (data ?? {}) as { products_created?: number; transactions_created?: number };
  revalidatePath("/toko");
  revalidatePath(`/toko/${storeId}`);
  revalidatePath("/dasbor");
  return {
    ok: true,
    message: `Import selesai! ${res.products_created ?? 0} produk baru dan ${res.transactions_created ?? 0} transaksi berhasil dimasukkan.`,
  };
}

export async function hapusProdukToko(storeId: string, productId: string): Promise<ActionResult> {
  if (!productId) {
    return { ok: false, message: "ID produk tidak valid." };
  }

  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_delete_product", {
    p_product_id: productId,
  });

  if (error) {
    return { ok: false, message: `Gagal menghapus produk: ${error.message}` };
  }

  revalidatePath("/toko");
  revalidatePath(`/toko/${storeId}`);
  revalidatePath("/dasbor");
  return { ok: true, message: "Produk dan riwayat terkait berhasil dihapus." };
}

export async function hapusTransaksiToko(storeId: string, transactionId: string): Promise<ActionResult> {
  if (!transactionId) {
    return { ok: false, message: "ID transaksi tidak valid." };
  }

  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_delete_transaction", {
    p_transaction_id: transactionId,
  });

  if (error) {
    return { ok: false, message: `Gagal menghapus transaksi: ${error.message}` };
  }

  revalidatePath("/toko");
  revalidatePath(`/toko/${storeId}`);
  revalidatePath("/dasbor");
  return { ok: true, message: "Transaksi berhasil dihapus dan stok produk telah disesuaikan." };
}

export async function hapusSemuaDataToko(storeId: string): Promise<ActionResult> {
  if (!storeId) {
    return { ok: false, message: "ID toko tidak valid." };
  }

  const supabase = await createClient();
  const { error } = await supabase.rpc("admin_clear_store_data", {
    p_store_id: storeId,
  });

  if (error) {
    return { ok: false, message: `Gagal menghapus semua data toko: ${error.message}` };
  }

  revalidatePath("/toko");
  revalidatePath(`/toko/${storeId}`);
  revalidatePath("/dasbor");
  return { ok: true, message: "Semua produk, transaksi, dan prediksi toko berhasil dihapus." };
}
