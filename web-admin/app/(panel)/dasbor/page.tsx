import { Card, Cell, DataTable, PageHeader, Pemberitahuan, Pill, Row, StatCard } from "@/components/ui";
import { formatAngka, formatPersen, formatTanggal, hariKeKey } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

const HARI = 86_400_000;

const JENIS_NOTIF: Record<string, { label: string; warna: string }> = {
  RESTOCK_ALERT: { label: "Restock alert", warna: "bg-danger" },
  LOW_STOCK: { label: "Low stock", warna: "bg-warn" },
  OUT_OF_STOCK: { label: "Out of stock", warna: "bg-primary" },
  WEEKLY_REPORT: { label: "Weekly report", warna: "bg-success" },
};

type Watch = {
  product_name: string;
  store_name: string;
  unit: string;
  current_stock: number;
  status: "HABIS" | "RESTOCK" | "PANTAU";
  days_until_stockout: number | null;
};

export default async function DasborPage() {
  const supabase = await createClient();
  const now = Date.now();
  const awal7 = new Date(now - 7 * HARI).toISOString();
  const awal14 = new Date(now - 14 * HARI).toISOString();

  const [
    pemilikAktif,
    totalPengguna,
    adminCount,
    tx7,
    txSebelumnya,
    notifTotal,
    notifBelumBaca,
    watchRes,
    penjualanHarian,
    notifTipe,
    modelAktif,
    forecastTerakhir,
  ] = await Promise.all([
    supabase.from("profiles").select("id", { count: "exact", head: true }).eq("role", "OWNER").eq("is_active", true),
    supabase.from("profiles").select("id", { count: "exact", head: true }),
    supabase.from("profiles").select("id", { count: "exact", head: true }).eq("role", "ADMIN"),
    supabase.from("transactions").select("id", { count: "exact", head: true }).eq("transaction_type", "SALE").gte("transaction_date", awal7),
    supabase.from("transactions").select("id", { count: "exact", head: true }).eq("transaction_type", "SALE").gte("transaction_date", awal14).lt("transaction_date", awal7),
    supabase.from("notifications").select("id", { count: "exact", head: true }),
    supabase.from("notifications").select("id", { count: "exact", head: true }).eq("is_read", false),
    supabase
      .from("admin_restock_watch")
      .select("product_name, store_name, unit, current_stock, status, days_until_stockout")
      .in("status", ["HABIS", "RESTOCK"])
      .order("current_stock", { ascending: true })
      .limit(6),
    supabase.rpc("admin_daily_sales", { p_days: 7 }),
    supabase.rpc("admin_notification_counts", { p_days: 30 }),
    supabase.from("ml_models").select("name, version, algorithm, mape").eq("is_active", true).limit(1).maybeSingle(),
    supabase.from("forecasts").select("generated_at").order("generated_at", { ascending: false }).limit(1).maybeSingle(),
  ]);

  const galat = [
    pemilikAktif, totalPengguna, adminCount, tx7, txSebelumnya, notifTotal,
    notifBelumBaca, watchRes, penjualanHarian, notifTipe, modelAktif, forecastTerakhir,
  ]
    .map((r) => r.error?.message)
    .filter((m): m is string => Boolean(m))
    .map((m) => `Sebagian data gagal dimuat: ${m}`);

  const jumlah7 = tx7.count ?? 0;
  const jumlahSebelumnya = txSebelumnya.count ?? 0;
  const selisih = jumlahSebelumnya === 0 ? null : ((jumlah7 - jumlahSebelumnya) / jumlahSebelumnya) * 100;
  const deltaTx = selisih === null ? "Belum ada pembanding" : `${selisih >= 0 ? "+" : ""}${formatPersen(selisih)} vs pekan lalu`;

  const penjualanPerHari = new Map<string, number>();
  for (const row of (penjualanHarian.data ?? []) as { day: string; total: number }[]) {
    penjualanPerHari.set(row.day, Number(row.total));
  }
  const hari7 = Array.from({ length: 7 }, (_, i) => {
    const tanggal = new Date(now - (6 - i) * HARI);
    return {
      label: new Intl.DateTimeFormat("id-ID", { weekday: "short", timeZone: "Asia/Jakarta" }).format(tanggal),
      nilai: penjualanPerHari.get(hariKeKey(tanggal)) ?? 0,
    };
  });
  const maksHarian = Math.max(1, ...hari7.map((h) => h.nilai));

  const hitungTipe = new Map<string, number>();
  for (const row of (notifTipe.data ?? []) as { type: string; total: number }[]) {
    hitungTipe.set(row.type, Number(row.total));
  }
  const totalTipe = [...hitungTipe.values()].reduce((a, b) => a + b, 0);

  const watch = (watchRes.data ?? []) as Watch[];
  const model = modelAktif.data;

  return (
    <>
      <PageHeader title="Dasbor" subtitle={`Ringkasan seluruh toko · ${formatTanggal(new Date(now).toISOString())}`} />

      <Pemberitahuan pesan={galat} />

      <div className="grid grid-cols-4 gap-4">
        <StatCard label="Pemilik toko aktif" value={formatAngka(pemilikAktif.count)} delta={`${formatAngka(adminCount.count)} admin terdaftar`} />
        <StatCard label="Pengguna terdaftar" value={formatAngka(totalPengguna.count)} delta="Seluruh akun" />
        <StatCard label="Transaksi 7 hari" value={formatAngka(jumlah7)} delta={deltaTx} tone={selisih !== null && selisih < 0 ? "danger" : "success"} />
        <StatCard label="Notifikasi terkirim" value={formatAngka(notifTotal.count)} delta={`${formatAngka(notifBelumBaca.count)} belum dibaca`} />
      </div>

      <div className="mt-4 grid grid-cols-[1fr_384px] gap-4">
        <Card title="Toko perlu perhatian" subtitle="Stok habis atau diprediksi habis dalam ≤ 3 hari">
          <DataTable kolom={["Toko", "Produk", "Sisa stok", "Status"]} kosong={watch.length === 0} colSpan={4}>
            {watch.map((w, i) => (
              <Row key={i}>
                <Cell className="font-semibold">{w.store_name}</Cell>
                <Cell className="text-muted">{w.product_name}</Cell>
                <Cell>{formatAngka(w.current_stock)} {w.unit}</Cell>
                <Cell>
                  <Pill nada={w.status === "HABIS" ? "danger" : "warn"}>
                    {w.days_until_stockout !== null && w.days_until_stockout > 0
                      ? `Habis ${w.days_until_stockout} hari`
                      : w.status === "HABIS" ? "Habis" : "Restock"}
                  </Pill>
                </Cell>
              </Row>
            ))}
          </DataTable>
        </Card>

        <Card title="Distribusi notifikasi" subtitle="30 hari terakhir">
          {totalTipe === 0 ? (
            <p className="text-[13px] text-muted">Belum ada notifikasi.</p>
          ) : (
            <div className="flex flex-col gap-4">
              {Object.entries(JENIS_NOTIF).map(([kode, info]) => {
                const n = hitungTipe.get(kode) ?? 0;
                const persen = Math.round((n / totalTipe) * 100);
                return (
                  <div key={kode}>
                    <div className="flex justify-between text-xs">
                      <span className="font-medium text-text">{info.label}</span>
                      <span className="font-semibold text-muted">{persen}%</span>
                    </div>
                    <div className="mt-2 h-1.5 rounded-full bg-track">
                      <div className={`h-1.5 rounded-full ${info.warna}`} style={{ width: `${persen}%` }} />
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </Card>

        <Card title="Transaksi 7 hari" subtitle={`Total ${formatAngka(jumlah7)} transaksi penjualan`}>
          <div className="flex h-[200px] items-end gap-3">
            {hari7.map((h, i) => (
              <div key={i} className="flex flex-1 flex-col items-center justify-end gap-2">
                <span className="text-[11px] font-semibold text-text">{formatAngka(h.nilai)}</span>
                <div
                  className="w-full rounded-t-md bg-primary"
                  style={{ height: `${Math.max(4, (h.nilai / maksHarian) * 150)}px` }}
                />
                <span className="text-[11px] font-medium text-muted">{h.label}</span>
              </div>
            ))}
          </div>
        </Card>

        <Card title="Status sistem" subtitle={`Forecast terakhir: ${formatTanggal(forecastTerakhir.data?.generated_at)}`}>
          <dl className="flex flex-col gap-4 text-[13px]">
            <div>
              <dt className="text-xs font-medium text-muted">Model aktif</dt>
              <dd className="font-semibold text-text">
                {model ? `${model.algorithm} v${model.version}` : "Belum ada model aktif"}
              </dd>
            </div>
            <div>
              <dt className="text-xs font-medium text-muted">MAPE model</dt>
              <dd className="font-semibold text-text">{model ? formatPersen(model.mape) : "—"}</dd>
            </div>
          </dl>
        </Card>
      </div>
    </>
  );
}
