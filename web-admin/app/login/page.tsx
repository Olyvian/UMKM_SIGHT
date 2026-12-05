import { BarChart3 } from "lucide-react";
import { FormLogin } from "@/components/form-login";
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
            <p role="alert" className="mt-6 rounded-lg bg-danger-bg px-4 py-3 text-[13px] text-danger">
              {PESAN_ERROR[error]}
            </p>
          )}

          <FormLogin action={login} />

        </div>
      </section>
    </main>
  );
}
