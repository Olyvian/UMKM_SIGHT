import { BarChart3, ShieldCheck } from "lucide-react";
import { login } from "./actions";

const PESAN_ERROR: Record<string, string> = {
  kredensial: "Email atau kata sandi salah.",
  "bukan-admin": "Akun ini tidak memiliki akses admin.",
};

export default async function LoginPage({
  searchParams,
}: {
  searchParams: Promise<{ error?: string }>;
}) {
  const { error } = await searchParams;

  return (
    <main className="flex min-h-screen bg-surface">
      <aside className="relative hidden w-[600px] shrink-0 overflow-hidden bg-primary p-12 text-white lg:flex lg:flex-col">
        <div className="flex items-center gap-3">
          <div className="flex h-10 w-10 items-center justify-center rounded-[10px] bg-white text-primary">
            <BarChart3 size={22} strokeWidth={1.7} />
          </div>
          <div>
            <p className="text-[17px] font-bold">UMKM Sight</p>
            <p className="text-[11px] font-medium text-[#cbd9f2]">Admin Panel</p>
          </div>
        </div>

        <div className="mt-auto mb-auto">
          <h1 className="text-[38px] font-bold leading-tight">
            Kelola toko UMKM
            <br />
            dalam satu panel.
          </h1>
          <p className="mt-5 max-w-[400px] text-sm leading-relaxed text-[#d7e3f7]">
            Pantau pengguna, performa model peramalan, dan log notifikasi restock dari satu tempat.
          </p>
        </div>

        <p className="text-[11px] text-[#b6c8e8]">© 2026 UMKM Sight · Panel internal</p>

        <div className="pointer-events-none absolute -bottom-20 left-[430px] h-80 w-80 rounded-full bg-[#1e5cbc]" />
        <div className="pointer-events-none absolute -bottom-24 -left-24 h-64 w-64 rounded-full bg-[#1e5cbc]" />
      </aside>

      <section className="flex flex-1 items-center justify-center p-8">
        <div className="w-full max-w-[400px]">
          <h2 className="text-[26px] font-bold text-text">Masuk ke panel admin</h2>
          <p className="mt-2 text-[13px] text-muted">Gunakan akun admin yang diberikan tim.</p>

          {error && PESAN_ERROR[error] && (
            <p className="mt-6 rounded-lg bg-danger-bg px-4 py-3 text-[13px] text-danger">
              {PESAN_ERROR[error]}
            </p>
          )}

          <form action={login} className="mt-8 flex flex-col gap-5">
            <label className="flex flex-col gap-1.5">
              <span className="text-xs font-medium text-muted">Email admin</span>
              <input
                name="email"
                type="email"
                required
                autoComplete="email"
                placeholder="admin@umkmsight.id"
                className="h-[42px] rounded-lg border border-border bg-surface px-3 text-[13px] outline-none placeholder:text-tertiary focus:border-primary"
              />
            </label>

            <label className="flex flex-col gap-1.5">
              <span className="text-xs font-medium text-muted">Kata sandi</span>
              <input
                name="password"
                type="password"
                required
                autoComplete="current-password"
                placeholder="••••••••••"
                className="h-[42px] rounded-lg border border-border bg-surface px-3 text-[13px] outline-none placeholder:text-tertiary focus:border-primary"
              />
            </label>

            <button
              type="submit"
              className="mt-2 h-[46px] rounded-lg bg-primary text-[13px] font-semibold text-white transition hover:bg-primary-dark"
            >
              Masuk
            </button>
          </form>

          <div className="mt-6 flex items-center gap-2.5 rounded-lg bg-primary-soft px-4 py-3">
            <ShieldCheck size={16} strokeWidth={1.7} className="text-primary" />
            <p className="text-[11px] text-muted">
              Akun admin dibuat oleh tim, bukan registrasi mandiri.
            </p>
          </div>
        </div>
      </section>
    </main>
  );
}
