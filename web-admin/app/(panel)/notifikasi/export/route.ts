import { NextResponse, type NextRequest } from "next/server";
import { formatWaktu } from "@/lib/format";
import { createClient } from "@/lib/supabase/server";

const TIPE_VALID = ["RESTOCK_ALERT", "LOW_STOCK", "OUT_OF_STOCK", "WEEKLY_REPORT"];
const BATAS_EKSPOR = 5000;

function escapeCsv(value: string) {
  return `"${value.replace(/"/g, '""')}"`;
}

export async function GET(request: NextRequest) {
  const tipe = request.nextUrl.searchParams.get("tipe") ?? "";
  const supabase = await createClient();

  let query = supabase
    .from("notifications")
    .select("sent_at, type, title, message, is_read, profiles(name)")
    .order("sent_at", { ascending: false })
    .limit(BATAS_EKSPOR);
  if (TIPE_VALID.includes(tipe)) query = query.eq("type", tipe);

  const { data, error } = await query;
  if (error) {
    return NextResponse.json({ error: "Gagal mengambil data notifikasi." }, { status: 500 });
  }

  const baris = (data ?? []).map((n) => {
    const profil = Array.isArray(n.profiles) ? n.profiles[0] : n.profiles;
    return [
      formatWaktu(n.sent_at),
      profil?.name ?? "",
      n.type,
      n.title,
      n.message,
      n.is_read ? "Dibaca" : "Terkirim",
    ]
      .map((cell) => escapeCsv(String(cell)))
      .join(",");
  });

  const csv = ["Waktu,Pengguna,Tipe,Judul,Pesan,Status", ...baris].join("\n");
  const nama = `notifikasi${TIPE_VALID.includes(tipe) ? `-${tipe.toLowerCase()}` : ""}.csv`;

  return new NextResponse(`\uFEFF${csv}`, {
    headers: {
      "Content-Type": "text/csv; charset=utf-8",
      "Content-Disposition": `attachment; filename="${nama}"`,
    },
  });
}
