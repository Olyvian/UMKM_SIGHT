import Link from "next/link";
import { Card, Cell, DataTable, PageHeader, Pemberitahuan, Pill, Row } from "@/components/ui";
import { formatAngka, formatTanggal } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";
import { StoreDataButton } from "./store-data-modal";

type Toko = {
  id: string;
  store_name: string;
  address: string | null;
  phone: string | null;
  alert_threshold_days: number;
  notify_low_stock: boolean;
  notify_out_of_stock: boolean;
  notify_weekly_report: boolean;
  created_at: string;
  profiles: { name: string; is_active: boolean } | { name: string; is_active: boolean }[] | null;
  products: { count: number }[];
};

function pemilik(profiles: Toko["profiles"]) {
  if (!profiles) return null;
  return Array.isArray(profiles) ? profiles[0] ?? null : profiles;
}

export default async function TokoPage() {
  const supabase = await createClient();

  const { data, error, count } = await supabase
    .from("stores")
    .select(
      "id, store_name, address, phone, alert_threshold_days, notify_low_stock, notify_out_of_stock, notify_weekly_report, created_at, profiles!inner(name, is_active, role), products(count)",
      { count: "exact" },
    )
    .eq("profiles.role", "OWNER")
    .order("created_at", { ascending: false })
    .limit(100);

  const rows = (data ?? []) as unknown as Toko[];

  return (
    <>
      <PageHeader
        title="Toko"
        subtitle={`${formatAngka(count)} toko terdaftar · kelola data demo & import CSV untuk testing ML user`}
      />

      <Pemberitahuan pesan={error ? [`Data toko gagal dimuat: ${error.message}`] : []} />

      <Card title="Daftar toko" subtitle="Menampilkan hingga 100 toko, urut terbaru">
        <DataTable kolom={["Toko", "Pemilik", "Produk", "Ambang alert", "Notifikasi aktif", "Dibuat", "Aksi"]} kosong={rows.length === 0} colSpan={7}>
          {rows.map((t) => {
            const p = pemilik(t.profiles);
            const notifAktif = [t.notify_low_stock && "Low stock", t.notify_out_of_stock && "Out of stock", t.notify_weekly_report && "Mingguan"]
              .filter(Boolean)
              .join(", ");
            return (
              <Row key={t.id}>
                <Cell>
                  <p className="font-semibold">{t.store_name}</p>
                  <p className="text-xs text-muted">{t.address || t.phone || "Alamat belum diisi"}</p>
                </Cell>
                <Cell>
                  <div className="flex items-center gap-2">
                    <span>{p?.name ?? "—"}</span>
                    {p && <Pill nada={p.is_active ? "success" : "muted"}>{p.is_active ? "Aktif" : "Nonaktif"}</Pill>}
                  </div>
                </Cell>
                <Cell>{formatAngka(t.products?.[0]?.count ?? 0)}</Cell>
                <Cell>{t.alert_threshold_days} hari</Cell>
                <Cell className="text-muted">{notifAktif || "Tidak ada"}</Cell>
                <Cell className="text-muted">{formatTanggal(t.created_at)}</Cell>
                <Cell>
                  <div className="flex items-center gap-2">
                    <Link
                      href={`/toko/${t.id}`}
                      className="rounded-lg border border-border bg-surface px-3 py-1.5 text-xs font-semibold text-text transition hover:bg-track"
                    >
                      Kelola
                    </Link>
                    <StoreDataButton storeId={t.id} storeName={t.store_name} ownerName={p?.name ?? "Pemilik"} />
                  </div>
                </Cell>
              </Row>
            );
          })}
        </DataTable>
      </Card>
    </>
  );
}
