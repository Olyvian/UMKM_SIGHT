import { keluar } from "@/app/keluar/actions";

export default function AksesDitolak() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-bg p-8">
      <div className="w-full max-w-[400px] rounded-xl border border-border bg-surface p-8 text-center">
        <h1 className="text-lg font-bold text-text">Akses ditolak</h1>
        <p className="mt-2 text-[13px] text-muted">
          Akun ini bukan admin. Gunakan akun admin yang diberikan tim.
        </p>
        <form action={keluar} className="mt-6">
          <button
            type="submit"
            className="h-[42px] w-full rounded-lg bg-primary text-[13px] font-semibold text-white hover:bg-primary-dark"
          >
            Keluar
          </button>
        </form>
      </div>
    </main>
  );
}
