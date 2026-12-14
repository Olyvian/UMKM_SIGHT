import { Card, Cell, DataTable, PageHeader, Pemberitahuan, Pill, Row, StatCard } from "@/components/ui";
import { formatAngka, formatDesimal, formatPersen, formatWaktu } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";
import { RetrainModelButton } from "./retrain-button";

type Model = {
  id: string;
  name: string;
  version: string;
  algorithm: string;
  mape: number | null;
  rmse: number | null;
  mae: number | null;
  is_active: boolean;
  trained_at: string | null;
};

type ForecastRow = {
  id: string;
  horizon_days: number;
  days_until_stockout: number | null;
  avg_daily_demand: number | null;
  generated_at: string;
  products: { name: string; stock_code: string; unit: string; current_stock: number } | { name: string; stock_code: string; unit: string; current_stock: number }[] | null;
  stores: { store_name: string } | { store_name: string }[] | null;
  ml_models: { name: string; algorithm: string; version: string } | { name: string; algorithm: string; version: string }[] | null;
};

function firstOf<T>(v: T | T[] | null): T | null {
  if (!v) return null;
  return Array.isArray(v) ? v[0] ?? null : v;
}

const TARGET_MAPE = 20;

export default async function ModelPage() {
  const supabase = await createClient();

  const [{ data, error }, { data: forecastData, error: forecastErr }] = await Promise.all([
    supabase
      .from("ml_models")
      .select("id, name, version, algorithm, mape, rmse, mae, is_active, trained_at")
      .order("created_at", { ascending: false })
      .limit(20),
    supabase
      .from("forecasts")
      .select("id, horizon_days, days_until_stockout, avg_daily_demand, generated_at, products!inner(name, stock_code, unit, current_stock), stores!inner(store_name), ml_models(name, algorithm, version)")
      .order("generated_at", { ascending: false })
      .limit(30),
  ]);

  const models = (data ?? []) as Model[];
  const forecasts = (forecastData ?? []) as unknown as ForecastRow[];
  const aktif = models.find((m) => m.is_active) ?? null;
  const dilatih = models.filter((m) => m.trained_at !== null);
  const tren = dilatih.filter((m) => m.mape !== null).slice(0, 5).reverse();
  const maksMape = Math.max(TARGET_MAPE, ...tren.map((m) => m.mape ?? 0));
  const errors = [
    error ? `Data model gagal dimuat: ${error.message}` : null,
    forecastErr ? `Data prediksi gagal dimuat: ${forecastErr.message}` : null,
  ].filter(Boolean) as string[];

  return (
    <>
      <div className="mb-6 flex flex-wrap items-start justify-between gap-4">
        <PageHeader title="Model & forecast" subtitle="Pantau performa model global dan prediksi aktif per produk" />
        <RetrainModelButton />
      </div>

      <Pemberitahuan pesan={errors} />

      <div className="grid grid-cols-3 gap-4">
        <StatCard
          label="MAPE model aktif"
          value={formatPersen(aktif?.mape)}
          delta={
            aktif?.mape == null
              ? "Belum ada model aktif"
              : aktif.mape <= TARGET_MAPE
                ? `Di bawah target ${TARGET_MAPE}%`
                : `Di atas target ${TARGET_MAPE}%`
          }
          tone={aktif?.mape == null ? "muted" : aktif.mape <= TARGET_MAPE ? "success" : "danger"}
        />
        <StatCard label="RMSE" value={formatDesimal(aktif?.rmse)} delta="Unit per hari" />
        <StatCard label="MAE" value={formatDesimal(aktif?.mae)} delta="Rata-rata error harian" />
      </div>

      <div className="mt-4 grid grid-cols-[1fr_384px] gap-4">
        <Card title="Riwayat model" subtitle={`${models.length} versi terakhir`}>
          <DataTable kolom={["Versi", "Algoritma", "MAPE", "RMSE", "MAE", "Dilatih", "Status"]} kosong={models.length === 0}>
            {models.map((m) => (
              <Row key={m.id}>
                <Cell className="font-semibold">{m.version}</Cell>
                <Cell>{m.algorithm}</Cell>
                <Cell>{formatPersen(m.mape)}</Cell>
                <Cell>{formatDesimal(m.rmse)}</Cell>
                <Cell>{formatDesimal(m.mae)}</Cell>
                <Cell className="text-muted">{formatWaktu(m.trained_at)}</Cell>
                <Cell>
                  {m.is_active ? (
                    <Pill nada="success">Aktif</Pill>
                  ) : (
                    <Pill nada="muted">Arsip</Pill>
                  )}
                </Cell>
              </Row>
            ))}
          </DataTable>
        </Card>

        <Card title="Tren MAPE" subtitle={`Batas kelayakan ${TARGET_MAPE}%`}>
          {tren.length === 0 ? (
            <p className="text-[13px] text-muted">Belum ada model yang sudah dilatih.</p>
          ) : (
            <div className="flex flex-col gap-3">
              {tren.map((m) => (
                <div key={m.id} className="flex items-center gap-3 text-xs">
                  <span className="w-14 font-medium text-muted">v{m.version}</span>
                  <div className="h-2.5 flex-1 rounded-full bg-track">
                    <div
                      className={`h-2.5 rounded-full ${(m.mape ?? 0) <= TARGET_MAPE ? "bg-primary" : "bg-danger"}`}
                      style={{ width: `${((m.mape ?? 0) / maksMape) * 100}%` }}
                    />
                  </div>
                  <span className="w-14 text-right font-semibold text-text">{formatPersen(m.mape)}</span>
                </div>
              ))}
              <p className="mt-2 border-t border-border pt-3 text-[11px] text-tertiary">
                Model baru hanya layak aktif bila MAPE ≤ {TARGET_MAPE}%.
              </p>
            </div>
          )}
        </Card>

        <Card title="Log pelatihan" subtitle="Aktivitas pelatihan terakhir">
          <DataTable kolom={["Waktu", "Model", "Keterangan"]} kosong={dilatih.length === 0} colSpan={3}>
            {dilatih.slice(0, 5).map((m) => (
              <Row key={m.id}>
                <Cell className="font-semibold">{formatWaktu(m.trained_at)}</Cell>
                <Cell className="text-muted">{m.algorithm} v{m.version}</Cell>
                <Cell>{m.is_active ? "Sedang aktif" : "Disimpan sebagai arsip"}</Cell>
              </Row>
            ))}
          </DataTable>
        </Card>

      </div>

      <div className="mt-4">
        <Card
          title="Prediksi aktif per produk"
          subtitle={`Menampilkan ${formatAngka(forecasts.length)} hasil prediksi terbaru dari ML Service`}
        >
          <DataTable
            kolom={["Produk", "Toko", "Model", "Rata-rata/Hari", "Estimasi Habis", "Dihitung"]}
            kosong={forecasts.length === 0}
            colSpan={6}
          >
            {forecasts.map((f) => {
              const p = firstOf(f.products);
              const s = firstOf(f.stores);
              const m = firstOf(f.ml_models);
              const days = f.days_until_stockout;
              const badge =
                days === null
                  ? { label: `Aman (> ${f.horizon_days} hr)`, nada: "success" as const }
                  : days <= 0
                    ? { label: "Habis hari ini", nada: "danger" as const }
                    : days <= 3
                      ? { label: `${days} hari lagi`, nada: "danger" as const }
                      : days <= 7
                        ? { label: `${days} hari lagi`, nada: "warn" as const }
                        : { label: `${days} hari lagi`, nada: "success" as const };
              return (
                <Row key={f.id}>
                  <Cell>
                    <p className="font-semibold">{p?.name ?? "—"}</p>
                    <p className="text-xs text-muted">
                      {p?.stock_code ?? ""} · Stok {formatAngka(p?.current_stock ?? 0)} {p?.unit ?? "pcs"}
                    </p>
                  </Cell>
                  <Cell>{s?.store_name ?? "—"}</Cell>
                  <Cell>
                    <Pill nada="primary">{m ? `${m.algorithm} v${m.version}` : "Otomatis"}</Pill>
                  </Cell>
                  <Cell>
                    {f.avg_daily_demand !== null ? `${formatDesimal(f.avg_daily_demand)} ${p?.unit ?? "pcs"}` : "—"}
                  </Cell>
                  <Cell>
                    <Pill nada={badge.nada}>{badge.label}</Pill>
                  </Cell>
                  <Cell className="text-muted">{formatWaktu(f.generated_at)}</Cell>
                </Row>
              );
            })}
          </DataTable>
        </Card>
      </div>
    </>
  );
}
