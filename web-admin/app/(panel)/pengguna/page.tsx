import { Card, Cell, DataTable, PageHeader, Paginasi, Pemberitahuan, Pill, Row, type Nada } from "@/components/ui";
import { formatAngka, formatTanggal } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";
import { ubahPeran, ubahStatus } from "./actions";

type Profil = {
  id: string;
  name: string;
  role: "OWNER" | "ADMIN";
  is_active: boolean;
  created_at: string;
  stores: { store_name: string } | { store_name: string }[] | null;
};

const PER_HALAMAN = 20;

const TOMBOL_AKSI =
  "h-8 rounded-md border border-border bg-surface px-3 text-[11px] font-semibold text-primary hover:bg-bg";

function namaToko(stores: Profil["stores"]) {
  if (!stores) return "—";
  const toko = Array.isArray(stores) ? stores[0] : stores;
  return toko?.store_name ?? "—";
}

export default async function PenggunaPage({
  searchParams,
}: {
  searchParams: Promise<{ q?: string; peran?: string; halaman?: string; galat?: string; ok?: string }>;
}) {
  const { q = "", peran = "", halaman: halamanParam = "1", galat, ok } = await searchParams;
  const kataCari = q.replace(/[%_,()]/g, "").trim();
  const halaman = Math.max(1, Number.parseInt(halamanParam, 10) || 1);
  const dari = (halaman - 1) * PER_HALAMAN;
  const supabase = await createClient();

  let query = supabase
    .from("profiles")
    .select("id, name, role, is_active, created_at, stores(store_name)", { count: "exact" })
    .order("created_at", { ascending: false })
    .range(dari, dari + PER_HALAMAN - 1);

  if (kataCari) query = query.ilike("name", `%${kataCari}%`);
  if (peran === "OWNER" || peran === "ADMIN") query = query.eq("role", peran);

  const [daftar, semua, owner, admin, { data: { user } }] = await Promise.all([
    query,
    supabase.from("profiles").select("id", { count: "exact", head: true }),
    supabase.from("profiles").select("id", { count: "exact", head: true }).eq("role", "OWNER"),
    supabase.from("profiles").select("id", { count: "exact", head: true }).eq("role", "ADMIN"),
    supabase.auth.getUser(),
  ]);

  const rows = (daftar.data ?? []) as Profil[];
  const totalFilter = daftar.count ?? 0;
  const totalHalaman = Math.max(1, Math.ceil(totalFilter / PER_HALAMAN));
  const kembaliKe = `/pengguna?${new URLSearchParams({ ...(kataCari ? { q: kataCari } : {}), ...(peran ? { peran } : {}), halaman: String(halaman) })}`;

  const pemberitahuan = [
    ...(galat ? [`Gagal: ${galat}`] : []),
    ...(daftar.error ? [`Data gagal dimuat: ${daftar.error.message}`] : []),
  ];

  return (
    <>
      <PageHeader
        title="Kelola pengguna"
        subtitle={`${formatAngka(semua.count)} akun · ${formatAngka(owner.count)} pemilik toko · ${formatAngka(admin.count)} admin`}
      />

      <Pemberitahuan pesan={pemberitahuan} />
      {ok && !galat && <Pemberitahuan nada="success" pesan={[ok === "peran" ? "Peran akun diperbarui." : "Status akun diperbarui."]} />}

      <form method="get" className="mb-4 flex flex-wrap items-center gap-3 rounded-xl border border-border bg-surface p-4">
        <input
          name="q"
          defaultValue={kataCari}
          placeholder="Cari nama pengguna"
          className="h-10 w-80 rounded-lg border border-border bg-bg px-3 text-[13px] outline-none placeholder:text-tertiary focus:border-primary"
        />
        <select
          name="peran"
          defaultValue={peran}
          className="h-10 rounded-lg border border-border bg-surface px-3 text-[13px] outline-none focus:border-primary"
        >
          <option value="">Peran: Semua</option>
          <option value="OWNER">Pemilik toko</option>
          <option value="ADMIN">Admin</option>
        </select>
        <button
          type="submit"
          className="h-10 rounded-lg bg-primary px-5 text-[13px] font-semibold text-white hover:bg-primary-dark"
        >
          Terapkan
        </button>
      </form>

      <Card
        title="Daftar akun"
        subtitle={`Menampilkan ${rows.length} dari ${formatAngka(totalFilter)} akun, urut terbaru`}
      >
        <DataTable kolom={["Pengguna", "Peran", "Toko", "Terdaftar", "Status", "Aksi"]} kosong={rows.length === 0} colSpan={6}>
          {rows.map((p) => {
            const nada: Nada = p.role === "ADMIN" ? "danger" : "primary";
            const adalahSaya = p.id === user?.id;
            return (
              <Row key={p.id}>
                <Cell className="font-semibold">
                  {p.name}
                  {adalahSaya && <span className="ml-2 text-[11px] font-medium text-muted">(Anda)</span>}
                </Cell>
                <Cell>
                  <Pill nada={nada}>{p.role === "ADMIN" ? "Admin" : "Owner"}</Pill>
                </Cell>
                <Cell className="text-muted">{p.role === "ADMIN" ? "—" : namaToko(p.stores)}</Cell>
                <Cell className="text-muted">{formatTanggal(p.created_at)}</Cell>
                <Cell>
                  <Pill nada={p.is_active ? "success" : "muted"}>{p.is_active ? "Aktif" : "Nonaktif"}</Pill>
                </Cell>
                <Cell>
                  {adalahSaya ? (
                    <span className="text-xs text-tertiary">—</span>
                  ) : (
                    <div className="flex gap-2">
                      <form action={ubahPeran}>
                        <input type="hidden" name="userId" value={p.id} />
                        <input type="hidden" name="role" value={p.role === "ADMIN" ? "OWNER" : "ADMIN"} />
                        <input type="hidden" name="kembali" value={kembaliKe} />
                        <button type="submit" className={TOMBOL_AKSI}>
                          {p.role === "ADMIN" ? "Jadikan owner" : "Jadikan admin"}
                        </button>
                      </form>
                      <form action={ubahStatus}>
                        <input type="hidden" name="userId" value={p.id} />
                        <input type="hidden" name="aktif" value={p.is_active ? "false" : "true"} />
                        <input type="hidden" name="kembali" value={kembaliKe} />
                        <button type="submit" className={TOMBOL_AKSI}>
                          {p.is_active ? "Nonaktifkan" : "Aktifkan"}
                        </button>
                      </form>
                    </div>
                  )}
                </Cell>
              </Row>
            );
          })}
        </DataTable>
        <Paginasi
          halaman={halaman}
          totalHalaman={totalHalaman}
          buatHref={(h) =>
            `/pengguna?${new URLSearchParams({ ...(kataCari ? { q: kataCari } : {}), ...(peran ? { peran } : {}), halaman: String(h) })}`
          }
        />
      </Card>
    </>
  );
}
