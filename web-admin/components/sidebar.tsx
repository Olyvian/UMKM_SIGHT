"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { BarChart3, Bell, LayoutGrid, LogOut, Settings, Store, Users } from "lucide-react";
import { keluar } from "@/app/keluar/actions";

const MENU = [
  { href: "/dasbor", label: "Dasbor", icon: LayoutGrid },
  { href: "/pengguna", label: "Pengguna", icon: Users },
  { href: "/toko", label: "Toko", icon: Store },
  { href: "/model", label: "Model & Forecast", icon: BarChart3 },
  { href: "/notifikasi", label: "Notifikasi", icon: Bell },
  { href: "/pengaturan", label: "Pengaturan", icon: Settings },
];

export function Sidebar({ name }: { name: string }) {
  const pathname = usePathname();
  const inisial = name.trim().charAt(0).toUpperCase() || "A";

  return (
    <aside className="fixed inset-y-0 left-0 flex w-[232px] flex-col border-r border-border bg-surface">
      <div className="flex items-center gap-3 px-5 pt-6">
        <div className="flex h-[34px] w-[34px] items-center justify-center rounded-[9px] bg-primary text-white">
          <BarChart3 size={20} strokeWidth={1.7} />
        </div>
        <div>
          <p className="text-[15px] font-bold text-text">UMKM Sight</p>
          <p className="text-[11px] font-medium text-muted">Admin Panel</p>
        </div>
      </div>

      <nav className="mt-7 flex flex-col gap-1 px-3">
        {MENU.map(({ href, label, icon: Icon }) => {
          const aktif = pathname.startsWith(href);
          return (
            <Link
              key={href}
              href={href}
              className={`relative flex h-10 items-center gap-3 rounded-lg px-3 text-[13px] transition ${
                aktif
                  ? "bg-primary-soft font-semibold text-primary"
                  : "text-muted hover:bg-bg"
              }`}
            >
              {aktif && <span className="absolute left-0 top-2.5 h-5 w-[3px] rounded-full bg-primary" />}
              <Icon size={18} strokeWidth={1.7} className={aktif ? "text-primary" : "text-tertiary"} />
              {label}
            </Link>
          );
        })}
      </nav>

      <div className="mt-auto border-t border-border px-4 py-5">
        <div className="flex items-center gap-3">
          <div className="flex h-[34px] w-[34px] items-center justify-center rounded-full bg-primary-soft text-[13px] font-bold text-primary">
            {inisial}
          </div>
          <div className="min-w-0 flex-1">
            <p className="truncate text-[13px] font-semibold text-text">{name}</p>
            <p className="text-[11px] text-muted">Admin</p>
          </div>
          <form action={keluar}>
            <button
              type="submit"
              title="Keluar"
              className="flex h-8 w-8 items-center justify-center rounded-md text-tertiary transition hover:bg-bg hover:text-primary"
            >
              <LogOut size={18} strokeWidth={1.7} />
            </button>
          </form>
        </div>
      </div>
    </aside>
  );
}
