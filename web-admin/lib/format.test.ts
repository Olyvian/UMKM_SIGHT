import { describe, expect, it } from "vitest";
import { formatAngka, formatDesimal, formatPersen, formatTanggal, formatWaktu, hariKeKey } from "./format";

describe("formatAngka", () => {
  it("memakai pemisah ribuan Indonesia", () => {
    expect(formatAngka(1284)).toBe("1.284");
  });

  it("mengembalikan strip untuk nilai kosong", () => {
    expect(formatAngka(null)).toBe("—");
    expect(formatAngka(undefined)).toBe("—");
  });
});

describe("formatDesimal dan formatPersen", () => {
  it("memakai koma sebagai pemisah desimal", () => {
    expect(formatDesimal(4.21)).toBe("4,21");
    expect(formatPersen(12.84)).toBe("12,8%");
  });

  it("mengembalikan strip untuk nilai kosong", () => {
    expect(formatPersen(null)).toBe("—");
  });
});

describe("formatTanggal dan formatWaktu", () => {
  it("mengembalikan strip untuk tanggal kosong", () => {
    expect(formatTanggal(null)).toBe("—");
    expect(formatWaktu("")).toBe("—");
  });

  it("menampilkan tanggal dalam bahasa Indonesia", () => {
    expect(formatTanggal("2026-12-04T12:00:00Z")).toMatch(/Des 2026/);
  });
});

describe("hariKeKey", () => {
  it("memakai tanggal zona Asia/Jakarta", () => {
    expect(hariKeKey("2026-12-04T20:00:00Z")).toBe("2026-12-05");
    expect(hariKeKey("2026-12-04T10:00:00Z")).toBe("2026-12-04");
  });
});
