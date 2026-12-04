import Link from "next/link";
import { Card, Cell, DataTable, PageHeader, Paginasi, Pemberitahuan, Pill, Row, type Nada } from "@/components/ui";
import { formatAngka, formatWaktu } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

const TIPE: { kode: string; label: string; nada: Nada }[] = [
  { kode: "RESTOCK_ALERT", label: "Restock alert", nada: "warn" },
  { kode: "LOW_STOCK", label: "Low stock", nada: "warn" },
  { kode: "OUT_OF_STOCK", label: "Out of stock", nada: "danger" },
  { kode: "WEEKLY_REPORT", label: "Weekly report", nada: "muted" },
];

const PER_HALAMAN = 20;

type Notif = {
  id: string;
  type: string;
  title: string;
  message: string;
  is_read: boolean;
  sent_at: string;
  profiles: { name: string } | { name: string }[] | null;
};

function namaPengguna(profiles: Notif["profiles"]) {
  if (!profiles) return "—";
  const p = Array.isArray(profiles) ? profiles[0] : profiles;
  return p?.name ?? "—";
}

export default async function NotifikasiPage({
  searchParams,
}: {
  searchParams: Promise<{ tipe?: string; halaman?: string }>;
}) {
  const { tipe = "", halaman: halamanParam = "1" } = await searchParams;
  const aktif = TIPE.find((t) => t.kode === tipe) ? tipe : "";
  const halaman = Math.max(1, Number.parseInt(halamanParam, 10) || 1);
  const dari = (halaman - 1) * PER_HALAMAN;
  const supabase = await createClient();

  let query = supabase
    .from("notifications")
    .select("id, type, title, message, is_read, sent_at, profiles(name)", { count: "exact" })
    .order("sent_at", { ascending: false })
    .range(dari, dari + PER_HALAMAN - 1);
  if (aktif) query = query.eq("type", aktif);

  const [daftar, total, belumBaca] = await Promise.all([
    query,
    supabase.from("notifications").select("id", { count: "exact", head: true }),
    supabase.from("notifications").select("id", { count: "exact", head: true }).eq("is_read", false),
  ]);

  const rows = (daftar.data ?? []) as Notif[];
  const jumlahFilter = daftar.count ?? 0;
  const totalHalaman = Math.max(1, Math.ceil(jumlahFilter / PER_HALAMAN));
  const filter = [{ kode: "", label: "Semua" }, ...TIPE.map((t) => ({ kode: t.kode, label: t.label }))];

  const pemberitahuan = [
    ...(daftar.error ? [`Data gagal dimuat: ${daftar.error.message}`] : []),
    ...(total.error ? [`Jumlah total gagal dimuat: ${total.error.message}`] : []),
    ...(belumBaca.error ? [`Jumlah belum dibaca gagal dimuat: ${belumBaca.error.message}`] : []),
  ];

  return (
    <>
      <PageHeader
        title="Log notifikasi"
        subtitle={`${formatAngka(total.count)} notifikasi terkirim · ${formatAngka(belumBaca.count)} belum dibaca`}
      />

      <Pemberitahuan pesan={pemberitahuan} />

      <nav className="mb-4 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-border bg-surface p-3">
        <div className="flex flex-wrap gap-2">
          {filter.map((f) => (
            <Link
              key={f.kode || "semua"}
              href={f.kode ? `/notifikasi?tipe=${f.kode}` : "/notifikasi"}
              className={`h-9 rounded-lg px-4 text-xs leading-9 transition ${
                aktif === f.kode ? "bg-primary-soft font-semibold text-primary" : "font-medium text-muted hover:bg-bg"
              }`}
            >
              {f.label}
            </Link>
          ))}
        </div>
        <a
          href={`/notifikasi/export${aktif ? `?tipe=${aktif}` : ""}`}
          className="h-9 rounded-lg border border-border bg-surface px-4 text-xs font-semibold leading-9 text-primary hover:bg-bg"
        >
          Ekspor CSV
        </a>
      </nav>

      <Card
        title="Riwayat notifikasi"
        subtitle={`Menampilkan ${formatAngka(rows.length)} dari ${formatAngka(jumlahFilter)} notifikasi, urut terbaru`}
      >
        <DataTable kolom={["Waktu", "Pengguna", "Tipe", "Judul", "Status"]} kosong={rows.length === 0}>
          {rows.map((n) => {
            const info = TIPE.find((t) => t.kode === n.type);
            return (
              <Row key={n.id}>
                <Cell className="text-muted">{formatWaktu(n.sent_at)}</Cell>
                <Cell className="font-semibold">{namaPengguna(n.profiles)}</Cell>
                <Cell>
                  <Pill nada={info?.nada ?? "muted"}>{info?.label ?? n.type}</Pill>
                </Cell>
                <Cell>
                  <p className="font-medium">{n.title}</p>
                  <p className="text-xs text-muted">{n.message}</p>
                </Cell>
                <Cell>
                  <Pill nada={n.is_read ? "primary" : "success"}>{n.is_read ? "Dibaca" : "Terkirim"}</Pill>
                </Cell>
              </Row>
            );
          })}
        </DataTable>
        <Paginasi
          halaman={halaman}
          totalHalaman={totalHalaman}
          buatHref={(h) => `/notifikasi?${new URLSearchParams({ ...(aktif ? { tipe: aktif } : {}), halaman: String(h) })}`}
        />
      </Card>
    </>
  );
}
