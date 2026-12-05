import { Card, Cell, DataTable, PageHeader, Pemberitahuan, Row } from "@/components/ui";
import { TombolKirim } from "@/components/tombol-kirim";
import { formatWaktu } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";
import { ubahNama, ubahSandi } from "./actions";

type Audit = {
  id: number;
  action: string;
  detail: Record<string, unknown>;
  created_at: string;
  actor: { name: string } | { name: string }[] | null;
  target: { name: string } | { name: string }[] | null;
};

const LABEL_AKSI: Record<string, string> = {
  SET_ROLE: "Ubah peran",
  SET_ACTIVE: "Ubah status akun",
};

function nama(relasi: Audit["actor"]) {
  if (!relasi) return "—";
  const r = Array.isArray(relasi) ? relasi[0] : relasi;
  return r?.name ?? "—";
}

function ringkasDetail(a: Audit) {
  if (a.action === "SET_ROLE") return `${String(a.detail.dari)} → ${String(a.detail.ke)}`;
  if (a.action === "SET_ACTIVE") return a.detail.aktif ? "Diaktifkan" : "Dinonaktifkan";
  return "";
}

const INPUT = "h-10 w-full rounded-lg border border-border bg-surface px-3 text-[13px] outline-none focus:border-primary";
const TOMBOL = "h-10 rounded-lg bg-primary px-5 text-[13px] font-semibold text-white hover:bg-primary-dark";

export default async function PengaturanPage({
  searchParams,
}: {
  searchParams: Promise<{ galat?: string; ok?: string }>;
}) {
  const { galat, ok } = await searchParams;
  const supabase = await createClient();

  const {
    data: { user },
  } = await supabase.auth.getUser();

  const [profil, audit] = await Promise.all([
    supabase.from("profiles").select("name, role").eq("id", user?.id ?? "").single(),
    supabase
      .from("admin_audit_log")
      .select("id, action, detail, created_at, actor:profiles!actor_id(name), target:profiles!target_id(name)")
      .order("created_at", { ascending: false })
      .limit(20),
  ]);

  const logs = (audit.data ?? []) as unknown as Audit[];

  return (
    <>
      <PageHeader title="Pengaturan" subtitle="Profil admin dan riwayat perubahan akun" />

      {galat && <Pemberitahuan pesan={[galat]} />}
      {ok && !galat && <Pemberitahuan nada="success" pesan={[ok]} />}
      <Pemberitahuan pesan={profil.error ? [`Profil gagal dimuat: ${profil.error.message}`] : []} />
      <Pemberitahuan pesan={audit.error ? [`Log aktivitas gagal dimuat: ${audit.error.message}`] : []} />

      <div className="grid grid-cols-2 gap-4">
        <Card title="Profil admin" subtitle={`Email: ${user?.email ?? "—"}`}>
          <form action={ubahNama} className="flex flex-col gap-4">
            <label className="flex flex-col gap-1.5">
              <span className="text-xs font-medium text-muted">Nama tampilan</span>
              <input name="nama" required minLength={2} defaultValue={profil.data?.name ?? ""} className={INPUT} />
            </label>
            <TombolKirim className={TOMBOL} pending="Menyimpan…">Simpan nama</TombolKirim>
          </form>
        </Card>

        <Card title="Ganti kata sandi" subtitle="Minimal 8 karakter">
          <form action={ubahSandi} className="flex flex-col gap-4">
            <label className="flex flex-col gap-1.5">
              <span className="text-xs font-medium text-muted">Kata sandi baru</span>
              <input name="sandi" type="password" required minLength={8} autoComplete="new-password" className={INPUT} />
            </label>
            <label className="flex flex-col gap-1.5">
              <span className="text-xs font-medium text-muted">Ulangi kata sandi</span>
              <input name="ulang" type="password" required minLength={8} autoComplete="new-password" className={INPUT} />
            </label>
            <TombolKirim className={TOMBOL} pending="Menyimpan…">Ganti kata sandi</TombolKirim>
          </form>
        </Card>
      </div>

      <div className="mt-4">
        <Card title="Aktivitas admin" subtitle="20 perubahan terakhir pada akun pengguna">
          <DataTable kolom={["Waktu", "Admin", "Aksi", "Akun", "Perubahan"]} kosong={logs.length === 0} colSpan={5}>
            {logs.map((a) => (
              <Row key={a.id}>
                <Cell className="text-muted">{formatWaktu(a.created_at)}</Cell>
                <Cell className="font-semibold">{nama(a.actor)}</Cell>
                <Cell>{LABEL_AKSI[a.action] ?? a.action}</Cell>
                <Cell>{nama(a.target)}</Cell>
                <Cell className="text-muted">{ringkasDetail(a)}</Cell>
              </Row>
            ))}
          </DataTable>
        </Card>
      </div>
    </>
  );
}
