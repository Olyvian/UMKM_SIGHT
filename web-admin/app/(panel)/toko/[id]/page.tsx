import Link from "next/link";
import { notFound } from "next/navigation";
import { ArrowLeft } from "lucide-react";
import { Card, Cell, DataTable, PageHeader, Pemberitahuan, Pill, Row } from "@/components/ui";
import { formatAngka, formatTanggal } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";
import { StoreDataButton } from "../store-data-modal";
import { ClearStoreDataButton, DeleteProductButton, DeleteTransactionButton } from "./delete-buttons";

type StoreRow = {
  id: string;
  store_name: string;
  address: string | null;
  phone: string | null;
  profiles: { name: string } | { name: string }[] | null;
};

type ProductRow = {
  id: string;
  stock_code: string;
  name: string;
  unit: string;
  current_stock: number;
  reorder_threshold: number;
  is_active: boolean;
};

type TransactionRow = {
  id: string;
  invoice_no: string;
  transaction_type: "SALE" | "PURCHASE";
  transaction_date: string;
  total_amount: number;
  note: string | null;
};

export default async function TokoDetailPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const supabase = await createClient();

  const { data: storeData, error: storeErr } = await supabase
    .from("stores")
    .select("id, store_name, address, phone, profiles!inner(name)")
    .eq("id", id)
    .maybeSingle();

  if (storeErr || !storeData) {
    notFound();
  }

  const store = storeData as unknown as StoreRow;
  const ownerName = Array.isArray(store.profiles)
    ? store.profiles[0]?.name ?? "Pemilik"
    : store.profiles?.name ?? "Pemilik";

  const [{ data: prodData, error: prodErr }, { data: txData, error: txErr }] = await Promise.all([
    supabase
      .from("products")
      .select("id, stock_code, name, unit, current_stock, reorder_threshold, is_active")
      .eq("store_id", id)
      .order("created_at", { ascending: false })
      .limit(100),
    supabase
      .from("transactions")
      .select("id, invoice_no, transaction_type, transaction_date, total_amount, note")
      .eq("store_id", id)
      .order("transaction_date", { ascending: false })
      .limit(100),
  ]);

  const products = (prodData ?? []) as ProductRow[];
  const transactions = (txData ?? []) as TransactionRow[];
  const errors = [
    prodErr ? `Produk gagal dimuat: ${prodErr.message}` : null,
    txErr ? `Transaksi gagal dimuat: ${txErr.message}` : null,
  ].filter(Boolean) as string[];

  return (
    <>
      <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
        <Link
          href="/toko"
          className="inline-flex items-center gap-1.5 text-xs font-semibold text-muted hover:text-text"
        >
          <ArrowLeft className="h-4 w-4" />
          Kembali ke Daftar Toko
        </Link>
        <div className="flex flex-wrap items-center gap-2">
          <ClearStoreDataButton storeId={store.id} storeName={store.store_name} />
          <StoreDataButton storeId={store.id} storeName={store.store_name} ownerName={ownerName} />
        </div>
      </div>

      <PageHeader
        title={store.store_name}
        subtitle={`Pemilik: ${ownerName} · ${store.address || store.phone || "Detail & kelola produk/transaksi toko"}`}
      />

      <Pemberitahuan pesan={errors} />

      <div className="space-y-6">
        <Card title={`Produk (${formatAngka(products.length)})`} subtitle="Hapus produk jika ingin membersihkan data testing user">
          <DataTable kolom={["Produk", "Stok", "Batas Min", "Status", "Aksi"]} kosong={products.length === 0} colSpan={5}>
            {products.map((p) => (
              <Row key={p.id}>
                <Cell>
                  <p className="font-semibold">{p.name}</p>
                  <p className="text-xs text-muted">{p.stock_code}</p>
                </Cell>
                <Cell>
                  {formatAngka(p.current_stock)} {p.unit}
                </Cell>
                <Cell className="text-muted">
                  {formatAngka(p.reorder_threshold)} {p.unit}
                </Cell>
                <Cell>
                  <Pill nada={p.current_stock <= 0 ? "danger" : p.current_stock <= p.reorder_threshold ? "warn" : "success"}>
                    {p.current_stock <= 0 ? "Habis" : p.current_stock <= p.reorder_threshold ? "Menipis" : "Aman"}
                  </Pill>
                </Cell>
                <Cell>
                  <DeleteProductButton storeId={store.id} productId={p.id} productName={p.name} />
                </Cell>
              </Row>
            ))}
          </DataTable>
        </Card>

        <Card title={`Transaksi Terbaru (${formatAngka(transactions.length)})`} subtitle="Menampilkan hingga 100 transaksi terakhir, urut terbaru">
          <DataTable kolom={["Invoice / Catatan", "Tipe", "Tanggal", "Total", "Aksi"]} kosong={transactions.length === 0} colSpan={5}>
            {transactions.map((t) => (
              <Row key={t.id}>
                <Cell>
                  <p className="font-semibold">{t.invoice_no}</p>
                  <p className="text-xs text-muted">{t.note || "—"}</p>
                </Cell>
                <Cell>
                  <Pill nada={t.transaction_type === "SALE" ? "warn" : "primary"}>
                    {t.transaction_type === "SALE" ? "Penjualan" : "Stok Masuk"}
                  </Pill>
                </Cell>
                <Cell className="text-muted">{formatTanggal(t.transaction_date)}</Cell>
                <Cell>Rp {formatAngka(t.total_amount)}</Cell>
                <Cell>
                  <DeleteTransactionButton storeId={store.id} transactionId={t.id} invoiceNo={t.invoice_no} />
                </Cell>
              </Row>
            ))}
          </DataTable>
        </Card>
      </div>
    </>
  );
}
