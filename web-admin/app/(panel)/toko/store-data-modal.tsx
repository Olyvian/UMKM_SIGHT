"use client";

import { useState, useTransition } from "react";
import { Download, Sparkles, Upload, X } from "lucide-react";
import { importCsvToko, seedDemoToko, type CsvImportRow } from "./actions";

function parseCsvLine(line: string): string[] {
  const result: string[] = [];
  let cur = "";
  let inQuotes = false;
  for (let i = 0; i < line.length; i++) {
    const ch = line[i];
    if (ch === '"') {
      inQuotes = !inQuotes;
    } else if ((ch === "," || ch === ";") && !inQuotes) {
      result.push(cur.trim());
      cur = "";
    } else {
      cur += ch;
    }
  }
  result.push(cur.trim());
  return result;
}

function parseCsvText(text: string): CsvImportRow[] {
  const lines = text
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean);
  if (lines.length < 2) return [];

  const headers = parseCsvLine(lines[0]).map((h) => h.toLowerCase());
  const idx = (name: string) => headers.indexOf(name);

  const iCode = idx("stock_code");
  const iName = idx("name");
  const iUnit = idx("unit");
  const iPrice = idx("unit_price");
  const iThresh = idx("reorder_threshold");
  const iDate = idx("date");
  const iType = idx("type");
  const iQty = idx("quantity");
  const iNote = idx("note");

  if (iName < 0 || iDate < 0 || iType < 0 || iQty < 0) {
    throw new Error("Header CSV wajib memiliki: name, date, type, quantity");
  }

  const rows: CsvImportRow[] = [];
  for (let r = 1; r < lines.length; r++) {
    const cols = parseCsvLine(lines[r]);
    const name = cols[iName] ?? "";
    const date = cols[iDate] ?? "";
    const rawType = (cols[iType] ?? "SALE").toUpperCase();
    const type: "SALE" | "PURCHASE" = rawType === "PURCHASE" || rawType === "IN" ? "PURCHASE" : "SALE";
    const quantity = Math.max(0, Math.round(Number(cols[iQty] ?? 0)));
    if (!name || !date || quantity <= 0) continue;

    rows.push({
      stock_code: (iCode >= 0 ? cols[iCode] : "") || `CSV-${name.slice(0, 6).toUpperCase().replace(/\s+/g, "")}`,
      name,
      unit: (iUnit >= 0 ? cols[iUnit] : "") || "pcs",
      unit_price: iPrice >= 0 ? Math.max(0, Number(cols[iPrice] ?? 0)) : 0,
      reorder_threshold: iThresh >= 0 ? Math.max(0, Math.round(Number(cols[iThresh] ?? 5))) : 5,
      date,
      type,
      quantity,
      note: iNote >= 0 ? cols[iNote] : undefined,
    });
  }
  return rows;
}

function downloadTemplateCsv() {
  const header = "stock_code,name,unit,unit_price,reorder_threshold,date,type,quantity,note";
  const rows: string[] = [header];
  const today = new Date();
  const specs = [
    { code: "TEST-TREND", name: "Kopi Arabika 200g", unit: "bungkus", price: 25000, thresh: 8, mode: "trend" },
    { code: "TEST-MUSIM", name: "Roti Tawar Spesial", unit: "bungkus", price: 15000, thresh: 10, mode: "seasonal" },
    { code: "TEST-RATA", name: "Gula Pasir 1kg", unit: "bungkus", price: 17000, thresh: 10, mode: "ma" },
    { code: "TEST-STABIL", name: "Air Mineral 600ml", unit: "dus", price: 38000, thresh: 6, mode: "naive" },
  ] as const;

  for (const s of specs) {
    for (let d = 42; d >= 1; d--) {
      const dt = new Date(today);
      dt.setDate(today.getDate() - d);
      const iso = dt.toISOString().slice(0, 10);
      if (d === 42 || d % 7 === 0) {
        rows.push(`${s.code},${s.name},${s.unit},${s.price},${s.thresh},${iso},PURCHASE,70,Restock mingguan`);
      }
      const dow = dt.getDay();
      let qty = 4;
      if (s.mode === "trend") qty = Math.max(1, 2 + Math.floor((42 - d) / 5) + (d % 2));
      else if (s.mode === "seasonal") qty = dow === 0 ? 15 : dow === 6 ? 13 : dow === 5 ? 8 : 3;
      else if (s.mode === "ma") qty = 4 + ((d * 7 + 3) % 5);
      else qty = d <= 14 ? 7 : 4;
      rows.push(`${s.code},${s.name},${s.unit},${s.price},${s.thresh},${iso},SALE,${qty},Penjualan harian`);
    }
  }
  const blob = new Blob([rows.join("\n")], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = "template-import-umkm-sight-variasi.csv";
  a.click();
  URL.revokeObjectURL(url);
}

export function StoreDataButton({
  storeId,
  storeName,
  ownerName,
}: {
  storeId: string;
  storeName: string;
  ownerName: string;
}) {
  const [open, setOpen] = useState(false);
  const [tab, setTab] = useState<"demo" | "csv">("demo");
  const [days, setDays] = useState(40);
  const [csvRows, setCsvRows] = useState<CsvImportRow[] | null>(null);
  const [fileName, setFileName] = useState("");
  const [feedback, setFeedback] = useState<{ ok: boolean; message: string } | null>(null);
  const [isPending, startTransition] = useTransition();

  function handleFileChange(e: React.ChangeEvent<HTMLInputElement>) {
    setFeedback(null);
    const file = e.target.files?.[0];
    if (!file) return;
    setFileName(file.name);
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const parsed = parseCsvText(String(reader.result ?? ""));
        if (parsed.length === 0) {
          setCsvRows(null);
          setFeedback({ ok: false, message: "Tidak ada baris transaksi valid yang terbaca dari CSV." });
        } else {
          setCsvRows(parsed);
        }
      } catch (err) {
        setCsvRows(null);
        setFeedback({ ok: false, message: err instanceof Error ? err.message : "Format CSV tidak valid." });
      }
    };
    reader.readAsText(file);
  }

  function handleSeedDemo() {
    setFeedback(null);
    startTransition(async () => {
      const res = await seedDemoToko(storeId, days);
      setFeedback(res);
    });
  }

  function handleImportCsv() {
    if (!csvRows || csvRows.length === 0) return;
    setFeedback(null);
    startTransition(async () => {
      const res = await importCsvToko(storeId, csvRows);
      setFeedback(res);
    });
  }

  return (
    <>
      <button
        type="button"
        onClick={() => {
          setFeedback(null);
          setOpen(true);
        }}
        className="inline-flex items-center gap-1.5 rounded-lg border border-border bg-surface px-3 py-1.5 text-xs font-semibold text-primary transition hover:bg-primary-soft"
      >
        <Upload className="h-3.5 w-3.5" />
        Isi Data
      </button>

      {open && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
          <div className="w-full max-w-lg rounded-xl border border-border bg-surface p-5 shadow-xl">
            <div className="flex items-start justify-between gap-3">
              <div>
                <h3 className="text-base font-bold text-text">Upload / Seed Data Toko</h3>
                <p className="mt-0.5 text-xs text-muted">
                  {storeName} · Pemilik: {ownerName}
                </p>
              </div>
              <button
                type="button"
                onClick={() => setOpen(false)}
                className="rounded-lg p-1 text-muted hover:bg-track hover:text-text"
              >
                <X className="h-4 w-4" />
              </button>
            </div>

            <div className="mt-4 flex gap-2 border-b border-border pb-3">
              <button
                type="button"
                onClick={() => {
                  setTab("demo");
                  setFeedback(null);
                }}
                className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold ${
                  tab === "demo" ? "bg-primary text-white" : "bg-track text-muted hover:text-text"
                }`}
              >
                <Sparkles className="h-3.5 w-3.5" />
                Data Demo Otomatis
              </button>
              <button
                type="button"
                onClick={() => {
                  setTab("csv");
                  setFeedback(null);
                }}
                className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold ${
                  tab === "csv" ? "bg-primary text-white" : "bg-track text-muted hover:text-text"
                }`}
              >
                <Upload className="h-3.5 w-3.5" />
                Upload File CSV
              </button>
            </div>

            {tab === "demo" ? (
              <div className="mt-4 space-y-4">
                <p className="text-xs leading-relaxed text-muted">
                  Cocok untuk demo langsung: otomatis menambahkan <strong>4 produk UMKM</strong> (Beras 5kg, Minyak 1L, Gula 1kg, Kopi 200g) beserta riwayat penjualan &amp; stok masuk harian agar ML langsung bisa memprediksi di HP user.
                </p>

                <div>
                  <label className="block text-xs font-semibold text-text">Rentang riwayat transaksi</label>
                  <select
                    value={days}
                    onChange={(e) => setDays(Number(e.target.value))}
                    disabled={isPending}
                    className="mt-1.5 w-full rounded-lg border border-border bg-surface px-3 py-2 text-xs text-text"
                  >
                    <option value={35}>35 hari terakhir (minimum ML)</option>
                    <option value={40}>40 hari terakhir (direkomendasikan)</option>
                    <option value={60}>60 hari terakhir</option>
                  </select>
                </div>

                <button
                  type="button"
                  onClick={handleSeedDemo}
                  disabled={isPending}
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-primary px-4 py-2.5 text-xs font-semibold text-white transition hover:opacity-90 disabled:opacity-50"
                >
                  <Sparkles className="h-4 w-4" />
                  {isPending ? "Sedang mengisi data..." : `Generate Data Demo (${days} Hari)`}
                </button>
              </div>
            ) : (
              <div className="mt-4 space-y-4">
                <div className="flex items-center justify-between gap-2 rounded-lg border border-border bg-head px-3 py-2.5">
                  <div className="text-xs text-muted">
                    Butuh contoh format CSV?
                  </div>
                  <button
                    type="button"
                    onClick={downloadTemplateCsv}
                    className="inline-flex items-center gap-1.5 text-xs font-semibold text-primary hover:underline"
                  >
                    <Download className="h-3.5 w-3.5" />
                    Download Template 40 Hari
                  </button>
                </div>

                <div>
                  <label className="block text-xs font-semibold text-text">Pilih file CSV</label>
                  <input
                    type="file"
                    accept=".csv,text/csv"
                    onChange={handleFileChange}
                    disabled={isPending}
                    className="mt-1.5 block w-full rounded-lg border border-border bg-surface p-2 text-xs text-muted file:mr-3 file:rounded-md file:border-0 file:bg-primary-soft file:px-3 file:py-1.5 file:text-xs file:font-semibold file:text-primary"
                  />
                  {csvRows && (
                    <p className="mt-1.5 text-xs text-success">
                      {fileName}: <strong>{csvRows.length} baris</strong> transaksi siap di-import.
                    </p>
                  )}
                </div>

                <button
                  type="button"
                  onClick={handleImportCsv}
                  disabled={isPending || !csvRows}
                  className="inline-flex w-full items-center justify-center gap-2 rounded-lg bg-primary px-4 py-2.5 text-xs font-semibold text-white transition hover:opacity-90 disabled:opacity-50"
                >
                  <Upload className="h-4 w-4" />
                  {isPending ? "Mengimport CSV..." : "Import CSV ke Toko Ini"}
                </button>
              </div>
            )}

            {feedback && (
              <div
                className={`mt-4 rounded-lg px-3 py-2.5 text-xs font-medium ${
                  feedback.ok ? "bg-success-bg text-success" : "bg-danger-bg text-danger"
                }`}
              >
                {feedback.message}
              </div>
            )}
          </div>
        </div>
      )}
    </>
  );
}
