import { Clock } from "lucide-react";
import { Card, Cell, DataTable, PageHeader, Pemberitahuan, Pill, Row, StatCard } from "@/components/ui";
import { formatDesimal, formatPersen, formatWaktu } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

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

const TARGET_MAPE = 20;

export default async function ModelPage() {
  const supabase = await createClient();

  const { data, error } = await supabase
    .from("ml_models")
    .select("id, name, version, algorithm, mape, rmse, mae, is_active, trained_at")
    .order("created_at", { ascending: false })
    .limit(20);

  const models = (data ?? []) as Model[];
  const aktif = models.find((m) => m.is_active) ?? null;
  const dilatih = models.filter((m) => m.trained_at !== null);
  const tren = dilatih.filter((m) => m.mape !== null).slice(0, 5).reverse();
  const maksMape = Math.max(TARGET_MAPE, ...tren.map((m) => m.mape ?? 0));
  const terakhirLatih = dilatih[0];

  return (
    <>
      <PageHeader title="Model & forecast" subtitle="Pantau performa dan latih ulang model peramalan" />

      <Pemberitahuan pesan={error ? [`Data model gagal dimuat: ${error.message}`] : []} />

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

        <Card title="Latih ulang model" subtitle="">
          <p className="text-xs leading-relaxed text-muted">
            Model baru hanya diaktifkan otomatis bila MAPE ≤ {TARGET_MAPE}%.
          </p>
          <button
            type="button"
            disabled
            className="mt-5 h-11 w-full cursor-not-allowed rounded-lg bg-primary/40 text-[13px] font-semibold text-white"
          >
            Latih ulang sekarang
          </button>
          <div className="mt-3 flex items-center gap-2 rounded-lg bg-primary-soft px-3 py-2.5 text-[11px] text-muted">
            <Clock size={15} strokeWidth={1.7} className="shrink-0 text-primary" />
            {terakhirLatih
              ? `Pelatihan terakhir ${formatWaktu(terakhirLatih.trained_at)}`
              : "Belum pernah dilatih. Endpoint pelatihan belum tersedia."}
          </div>
        </Card>
      </div>
    </>
  );
}
