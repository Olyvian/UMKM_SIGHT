export type Nada = "primary" | "success" | "warn" | "danger" | "muted";

const NADA_CLASS: Record<Nada, string> = {
  primary: "bg-primary-soft text-primary",
  success: "bg-success-bg text-success",
  warn: "bg-warn-bg text-warn",
  danger: "bg-danger-bg text-danger",
  muted: "bg-track text-muted",
};

export function Pill({
  children,
  nada = "muted",
}: {
  children: React.ReactNode;
  nada?: Nada;
}) {
  return (
    <span
      className={`inline-flex h-[22px] items-center rounded-full px-2.5 text-[11px] font-semibold uppercase tracking-wide ${NADA_CLASS[nada]}`}
    >
      {children}
    </span>
  );
}

export function PageHeader({ title, subtitle }: { title: string; subtitle?: string }) {
  return (
    <header className="mb-6">
      <h1 className="text-[22px] font-bold text-text">{title}</h1>
      {subtitle && <p className="mt-1 text-xs text-muted">{subtitle}</p>}
    </header>
  );
}

export function StatCard({
  label,
  value,
  delta,
  tone = "muted",
}: {
  label: string;
  value: string;
  delta?: string;
  tone?: Nada;
}) {
  const warna = tone === "success" ? "text-success" : tone === "warn" ? "text-warn" : tone === "danger" ? "text-danger" : "text-muted";
  return (
    <div className="flex min-h-[104px] flex-col justify-between rounded-xl border border-border bg-surface p-[18px]">
      <p className="text-xs font-medium text-muted">{label}</p>
      <p className="text-[26px] font-bold text-text">{value}</p>
      {delta && <p className={`text-[11px] font-semibold ${warna}`}>{delta}</p>}
    </div>
  );
}

export function Card({
  title,
  subtitle,
  children,
  className = "",
  aksi,
}: {
  title: string;
  subtitle?: string;
  children: React.ReactNode;
  className?: string;
  aksi?: React.ReactNode;
}) {
  return (
    <section className={`flex flex-col rounded-xl border border-border bg-surface ${className}`}>
      <div className="flex items-start justify-between gap-4 px-5 pt-[18px]">
        <div>
          <h2 className="text-[15px] font-semibold text-text">{title}</h2>
          {subtitle && <p className="mt-1 text-xs text-muted">{subtitle}</p>}
        </div>
        {aksi}
      </div>
      <div className="flex-1 px-5 pb-5 pt-4">{children}</div>
    </section>
  );
}

export function DataTable({
  kolom,
  children,
  kosong,
  colSpan,
}: {
  kolom: string[];
  children: React.ReactNode;
  kosong?: boolean;
  colSpan?: number;
}) {
  return (
    <div className="overflow-x-auto rounded-lg border border-border">
      <table className="w-full min-w-[640px] border-collapse text-left text-[13px]">
        <thead className="bg-head">
          <tr>
            {kolom.map((k) => (
              <th key={k} className="px-4 py-3 text-[11px] font-semibold text-muted">
                {k}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {kosong ? (
            <tr>
              <td colSpan={colSpan ?? kolom.length} className="px-4 py-8 text-center text-muted">
                Belum ada data.
              </td>
            </tr>
          ) : (
            children
          )}
        </tbody>
      </table>
    </div>
  );
}

export function Pemberitahuan({
  pesan,
  nada = "danger",
}: {
  pesan: string[];
  nada?: "danger" | "success";
}) {
  if (pesan.length === 0) return null;
  const warna = nada === "danger" ? "bg-danger-bg text-danger" : "bg-success-bg text-success";
  return (
    <div className={`mb-4 rounded-lg px-4 py-3 text-[13px] ${warna}`}>
      {pesan.map((p, i) => (
        <p key={i}>{p}</p>
      ))}
    </div>
  );
}

export function Paginasi({
  halaman,
  totalHalaman,
  buatHref,
}: {
  halaman: number;
  totalHalaman: number;
  buatHref: (halaman: number) => string;
}) {
  if (totalHalaman <= 1) return null;
  const tombol = "h-9 rounded-lg border border-border bg-surface px-4 text-xs font-semibold text-primary hover:bg-bg";
  return (
    <nav className="mt-4 flex items-center justify-between text-xs text-muted">
      <span>
        Halaman {halaman} dari {totalHalaman}
      </span>
      <div className="flex gap-2">
        {halaman > 1 && (
          <a href={buatHref(halaman - 1)} className={`flex items-center ${tombol}`}>
            Sebelumnya
          </a>
        )}
        {halaman < totalHalaman && (
          <a href={buatHref(halaman + 1)} className={`flex items-center ${tombol}`}>
            Berikutnya
          </a>
        )}
      </div>
    </nav>
  );
}

export function Row({ children }: { children: React.ReactNode }) {
  return <tr className="border-t border-border transition-colors hover:bg-bg/60">{children}</tr>;
}

export function Cell({
  children,
  className = "",
}: {
  children: React.ReactNode;
  className?: string;
}) {
  return <td className={`px-4 py-3 align-middle text-text ${className}`}>{children}</td>;
}
