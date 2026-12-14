import { Card, Cell, DataTable, PageHeader, Pemberitahuan, Pill, Row, StatCard } from "@/components/ui";
import { formatAngka, formatDesimal, formatPersen, formatWaktu } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

type ModelMeta = {
  id: string;
  name: string;
  version: string;
  algorithm: string;
  mape: number | null;
  rmse: number | null;
  mae: number | null;
};

type ForecastRow = {
  id: string;
  product_id: string;
  horizon_days: number;
  days_until_stockout: number | null;
  avg_daily_demand: number | null;
  generated_at: string;
  products:
    | { name: string; stock_code: string; unit: string; current_stock: number }
    | { name: string; stock_code: string; unit: string; current_stock: number }[]
    | null;
  stores:
    | { store_name: string; profiles: { name: string } | { name: string }[] | null }
    | { store_name: string; profiles: { name: string } | { name: string }[] | null }[]
    | null;
  ml_models: ModelMeta | ModelMeta[] | null;
};

const TARGET_MAPE = 20;

const FIVE_MODELS = [
  { key: "SARIMA", label: "SARIMA", desc: "Musiman + autokorelasi mingguan" },
  { key: "SARIMA_TREND", label: "SARIMA-Trend", desc: "Pola musiman dengan tren naik/turun" },
  { key: "SEASONAL_NAIVE", label: "Seasonal Naive", desc: "Mengikuti hari yang sama minggu lalu" },
  { key: "MOVING_AVERAGE", label: "Moving Average", desc: "Rata-rata bergerak 7 hari terakhir" },
  { key: "NAIVE", label: "Naive", desc: "Mengikuti permintaan hari terakhir" },
] as const;

function firstOf<T>(v: T | T[] | null | undefined): T | null {
  if (!v) return null;
  return Array.isArray(v) ? v[0] ?? null : v;
}

function normalizeModelKey(m: ModelMeta | null): string {
  const raw = `${m?.algorithm ?? ""} ${m?.name ?? ""}`.toUpperCase();
  if (raw.includes("TREND")) return "SARIMA_TREND";
  if (raw.includes("SEASONAL")) return "SEASONAL_NAIVE";
  if (raw.includes("MOVING")) return "MOVING_AVERAGE";
  if (raw.includes("NAIVE") || raw.includes("DUMMY")) return "NAIVE";
  if (raw.includes("SARIMA") || raw.includes("ARIMA")) return "SARIMA";
  return "SARIMA";
}

function modelLabel(m: ModelMeta | null): string {
  if (!m) return "Otomatis";
  const key = normalizeModelKey(m);
  return FIVE_MODELS.find((x) => x.key === key)?.label ?? m.algorithm;
}

export default async function ModelPage() {
  const supabase = await createClient();

  const { data: forecastData, error } = await supabase
    .from("forecasts")
    .select(
      "id, product_id, horizon_days, days_until_stockout, avg_daily_demand, generated_at, products!inner(name, stock_code, unit, current_stock), stores!inner(store_name, profiles!inner(name)), ml_models(id, name, version, algorithm, mape, rmse, mae)",
    )
    .order("generated_at", { ascending: false })
    .limit(120);

  const rawRows = (forecastData ?? []) as unknown as ForecastRow[];

  // Ambil 1 prediksi terbaru per produk agar ringkasan tidak terhitung ganda.
  const latestByProduct = new Map<string, ForecastRow>();
  for (const r of rawRows) {
    if (!latestByProduct.has(r.product_id)) {
      latestByProduct.set(r.product_id, r);
    }
  }
  const latestForecasts = Array.from(latestByProduct.values());

  // Hitung ringkasan performa untuk 5 model
  const modelStats = FIVE_MODELS.map((spec) => {
    const matched = latestForecasts.filter((f) => normalizeModelKey(firstOf(f.ml_models)) === spec.key);
    const mapes = matched.map((f) => firstOf(f.ml_models)?.mape).filter((v): v is number => v != null);
    const rmses = matched.map((f) => firstOf(f.ml_models)?.rmse).filter((v): v is number => v != null);
    const maes = matched.map((f) => firstOf(f.ml_models)?.mae).filter((v): v is number => v != null);
    const avg = (arr: number[]) => (arr.length > 0 ? arr.reduce((a, b) => a + b, 0) / arr.length : null);
    return {
      ...spec,
      count: matched.length,
      avgMape: avg(mapes),
      avgRmse: avg(rmses),
      avgMae: avg(maes),
    };
  });

  const allMapes = latestForecasts
    .map((f) => firstOf(f.ml_models)?.mape)
    .filter((v): v is number => v != null);
  const globalAvgMape = allMapes.length > 0 ? allMapes.reduce((a, b) => a + b, 0) / allMapes.length : null;
  const topModel = [...modelStats].sort((a, b) => b.count - a.count)[0];

  return (
    <>
      <PageHeader
        title="Model & forecast"
        subtitle="Ringkasan performa 5 model ML dan riwayat penggunaan model per produk & toko"
      />

      <Pemberitahuan pesan={error ? [`Data prediksi gagal dimuat: ${error.message}`] : []} />

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <StatCard
          label="Produk terprediksi"
          value={formatAngka(latestForecasts.length)}
          delta={`${formatAngka(rawRows.length)} total riwayat prediksi`}
          tone="primary"
        />
        <StatCard
          label="Rata-rata MAPE"
          value={formatPersen(globalAvgMape)}
          delta={
            globalAvgMape == null
              ? "Belum ada metrik MAPE"
              : globalAvgMape <= TARGET_MAPE
                ? `Di bawah target ${TARGET_MAPE}%`
                : `Di atas target ${TARGET_MAPE}%`
          }
          tone={globalAvgMape == null ? "muted" : globalAvgMape <= TARGET_MAPE ? "success" : "danger"}
        />
        <StatCard
          label="Model terbanyak dipakai"
          value={topModel && topModel.count > 0 ? topModel.label : "—"}
          delta={topModel && topModel.count > 0 ? `Dipakai di ${topModel.count} produk` : "Belum ada prediksi"}
          tone={topModel && topModel.count > 0 ? "success" : "muted"}
        />
      </div>

      <div className="mt-4 space-y-4">
        <Card
          title="Ringkasan performa 5 model"
          subtitle="Agregasi penggunaan dan rata-rata galat (MAPE, RMSE, MAE) dari seluruh produk aktif"
        >
          <DataTable kolom={["Model", "Karakteristik", "Produk", "Rata-rata MAPE", "RMSE", "MAE", "Evaluasi"]}>
            {modelStats.map((m) => (
              <Row key={m.key}>
                <Cell>
                  <Pill nada={m.count > 0 ? "primary" : "muted"}>{m.label}</Pill>
                </Cell>
                <Cell className="text-muted">{m.desc}</Cell>
                <Cell className="font-semibold">{formatAngka(m.count)}</Cell>
                <Cell>{formatPersen(m.avgMape)}</Cell>
                <Cell>{formatDesimal(m.avgRmse)}</Cell>
                <Cell>{formatDesimal(m.avgMae)}</Cell>
                <Cell>
                  {m.avgMape == null ? (
                    <Pill nada="muted">Belum terpakai</Pill>
                  ) : m.avgMape <= TARGET_MAPE ? (
                    <Pill nada="success">Layak (≤ {TARGET_MAPE}%)</Pill>
                  ) : (
                    <Pill nada="warn">Perlu tinjau</Pill>
                  )}
                </Cell>
              </Row>
            ))}
          </DataTable>
        </Card>

        <Card
          title="Riwayat model per user & produk"
          subtitle={`Menampilkan ${formatAngka(rawRows.length)} riwayat prediksi terbaru lintas toko`}
        >
          <DataTable
            kolom={["Produk", "Toko / Pemilik", "Model Dipakai", "MAPE", "Permintaan/Hari", "Estimasi Habis", "Dihitung"]}
            kosong={rawRows.length === 0}
            colSpan={7}
          >
            {rawRows.map((f) => {
              const p = firstOf(f.products);
              const s = firstOf(f.stores);
              const owner = firstOf(s?.profiles);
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
                  <Cell>
                    <p className="font-medium">{s?.store_name ?? "—"}</p>
                    <p className="text-xs text-muted">{owner?.name ?? "—"}</p>
                  </Cell>
                  <Cell>
                    <Pill nada="primary">{modelLabel(m)}</Pill>
                  </Cell>
                  <Cell>{formatPersen(m?.mape)}</Cell>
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
