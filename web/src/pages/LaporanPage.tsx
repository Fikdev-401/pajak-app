import React, { useEffect, useMemo, useState } from 'react';
import {
  Printer,
  FileDown,
  Search,
  RefreshCw,
  Calendar,
  MapPin,
  Users,
  Sparkles,
  Flame,
  Landmark,
} from 'lucide-react';
import {
  KECAMATAN_TANA_TORAJA,
  NAMA_BULAN,
  formatRupiah,
  formatTanggalId,
  getMonthRange,
} from '../constants/wilayah';
import {
  fetchPestaList,
  fetchRekapKecamatan,
  fetchRekapPenyetor,
} from '../services/api';
import type {
  PestaItem,
  RekapKecamatanResponse,
  RekapPenyetorResponse,
} from '../types';
import { DonutChart } from '../components/DonutChart';
import {
  exportPemasukanPestaPdf,
  exportRekapKecamatanPdf,
  exportRekapKelurahanPdf,
  type KecamatanSummaryRow,
} from '../utils/pdfExport';

type LaporanTab = 'kecamatan' | 'kelurahan' | 'pesta';

interface LaporanPageProps {
  bulan: number;
  tahun: number;
  onChangePeriode: (bulan: number, tahun: number) => void;
  initialTab?: LaporanTab;
}

const TAHUN_OPTIONS = Array.from({ length: 6 }, (_, i) => new Date().getFullYear() - 3 + i);

function normalizeKey(val: string | null | undefined): string {
  return String(val || '')
    .trim()
    .toLowerCase()
    .replace(/['’`]/g, '');
}

export const LaporanPage: React.FC<LaporanPageProps> = ({
  bulan,
  tahun,
  onChangePeriode,
  initialTab = 'kecamatan',
}) => {
  const [activeTab, setActiveTab] = useState<LaporanTab>(initialTab);
  const [draftBulan, setDraftBulan] = useState(bulan);
  const [draftTahun, setDraftTahun] = useState(tahun);
  const [selectedWilayah, setSelectedWilayah] = useState<string>('ALL');
  const [selectedKecPesta, setSelectedKecPesta] = useState<string>('ALL');
  const [searchPesta, setSearchPesta] = useState<string>('');

  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [rekapKecData, setRekapKecData] = useState<RekapKecamatanResponse | null>(null);
  const [rekapPenyetorData, setRekapPenyetorData] = useState<RekapPenyetorResponse | null>(null);
  const [pestaMaster, setPestaMaster] = useState<PestaItem[]>([]);

  useEffect(() => {
    setDraftBulan(bulan);
    setDraftTahun(tahun);
  }, [bulan, tahun]);

  const periode = useMemo(() => getMonthRange(bulan, tahun), [bulan, tahun]);

  const loadData = async (b: number, t: number) => {
    const range = getMonthRange(b, t);
    setLoading(true);
    setError(null);
    try {
      const [kecRes, penyetorRes, pestaRes] = await Promise.all([
        fetchRekapKecamatan({ dari: range.dari, sampai: range.sampai }),
        fetchRekapPenyetor({ dari: range.dari, sampai: range.sampai }),
        fetchPestaList().catch(() => [] as PestaItem[]),
      ]);
      setRekapKecData(kecRes);
      setRekapPenyetorData(penyetorRes);
      setPestaMaster(pestaRes);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat data laporan.');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData(bulan, tahun);
  }, [bulan, tahun]);

  const handleTampilkanData = () => {
    if (draftBulan !== bulan || draftTahun !== tahun) {
      onChangePeriode(draftBulan, draftTahun);
    } else {
      loadData(draftBulan, draftTahun);
    }
  };

  // Map pestaId -> PestaItem for lembang & penanggungjawab lookups
  const pestaById = useMemo(() => {
    const map = new Map<number, PestaItem>();
    for (const p of pestaMaster) {
      map.set(p.id, p);
    }
    return map;
  }, [pestaMaster]);

  // ------------------------------------------------------------------
  // TAB 1: Rekap per Kecamatan (19 Kecamatan + Total)
  // ------------------------------------------------------------------
  const kecamatanSummary = useMemo(() => {
    const map = new Map<string, KecamatanSummaryRow>();
    for (const kec of KECAMATAN_TANA_TORAJA) {
      map.set(normalizeKey(kec), {
        kecamatan: kec,
        jumlahPesta: 0,
        rambuTuka: 0,
        rambuSolo: 0,
        kerbau: 0,
        babi: 0,
        total: 0,
      });
    }

    // Group pesta items by kecamatan
    const items = rekapKecData?.items || [];
    for (const item of items) {
      const kecName = item.kecamatan && item.kecamatan !== '-' ? item.kecamatan : 'Lainnya';
      const key = normalizeKey(kecName);
      if (!map.has(key)) {
        map.set(key, {
          kecamatan: kecName,
          jumlahPesta: 0,
          rambuTuka: 0,
          rambuSolo: 0,
          kerbau: 0,
          babi: 0,
          total: 0,
        });
      }
      const row = map.get(key)!;
      row.jumlahPesta += 1;
      row.total += item.nilaiPajak;
      if (item.kategori === 'RAMBU_TUKA') {
        row.rambuTuka += item.nilaiPajak;
      } else {
        row.rambuSolo += item.nilaiPajak;
      }
    }

    // Add Kerbau & Babi breakdown per kecamatan from penyetor items
    const penyetorItems = rekapPenyetorData?.items || [];
    for (const tx of penyetorItems) {
      const kecName = tx.kecamatan && tx.kecamatan !== '-' ? tx.kecamatan : 'Lainnya';
      const key = normalizeKey(kecName);
      const row = map.get(key);
      if (!row) continue;
      const jenis = tx.jenisTangkeanSura.toUpperCase();
      if (jenis.includes('KERBAU')) {
        row.kerbau += tx.nilaiPajak;
      } else if (jenis.includes('BABI')) {
        row.babi += tx.nilaiPajak;
      }
    }

    const rows = Array.from(map.values());
    const totals = rows.reduce(
      (acc, r) => ({
        jumlahPesta: acc.jumlahPesta + r.jumlahPesta,
        rambuTuka: acc.rambuTuka + r.rambuTuka,
        rambuSolo: acc.rambuSolo + r.rambuSolo,
        kerbau: acc.kerbau + r.kerbau,
        babi: acc.babi + r.babi,
        total: acc.total + r.total,
      }),
      { jumlahPesta: 0, rambuTuka: 0, rambuSolo: 0, kerbau: 0, babi: 0, total: 0 },
    );

    return { rows, totals };
  }, [rekapKecData, rekapPenyetorData]);

  const kpiKec = useMemo(() => {
    const r = rekapKecData?.ringkasan;
    const total = r?.totalPenerimaan || kecamatanSummary.totals.total;
    const rambuTuka = r?.rambuTukaNominal ?? kecamatanSummary.totals.rambuTuka;
    const rambuSolo = r?.rambuSoloNominal ?? kecamatanSummary.totals.rambuSolo;
    const kerbau = r?.kerbauNominal ?? kecamatanSummary.totals.kerbau;
    const babi = r?.babiNominal ?? kecamatanSummary.totals.babi;

    const pct = (val: number) => (total > 0 ? ((val / total) * 100).toFixed(1) : '0.0');

    return {
      total,
      rambuTuka,
      rambuSolo,
      kerbau,
      babi,
      pctTuka: pct(rambuTuka),
      pctSolo: pct(rambuSolo),
      pctKerbau: pct(kerbau),
      pctBabi: pct(babi),
    };
  }, [rekapKecData, kecamatanSummary]);

  // ------------------------------------------------------------------
  // TAB 2: Rekap per Kelurahan / Lembang
  // ------------------------------------------------------------------
  const kelurahanOptions = useMemo(() => {
    const set = new Set<string>();
    for (const p of pestaMaster) {
      if (p.lembang && p.lembang.trim()) set.add(p.lembang.trim());
    }
    for (const k of KECAMATAN_TANA_TORAJA) {
      set.add(k);
    }
    return Array.from(set).sort((a, b) => a.localeCompare(b, 'id'));
  }, [pestaMaster]);

  const kelurahanFilteredItems = useMemo(() => {
    const raw = rekapPenyetorData?.items || [];
    const enriched = raw.map((tx) => {
      const matchedPesta = Array.from(pestaById.values()).find(
        (p) => normalizeKey(p.namaPesta) === normalizeKey(tx.namaPesta),
      );
      const lembang = matchedPesta?.lembang || tx.kecamatan || '-';
      const yangDituju = matchedPesta?.lembang
        ? `${matchedPesta.lembang}, Kec. ${tx.kecamatan}`
        : `Kec. ${tx.kecamatan}`;
      return {
        ...tx,
        lembang,
        yangDituju,
      };
    });

    if (selectedWilayah === 'ALL') return enriched;
    const target = normalizeKey(selectedWilayah);
    return enriched.filter(
      (item) =>
        normalizeKey(item.lembang) === target || normalizeKey(item.kecamatan) === target,
    );
  }, [rekapPenyetorData, pestaById, selectedWilayah]);

  const kelurahanSummary = useMemo(() => {
    let rambuTuka = 0;
    let rambuSolo = 0;
    let pajakKerbau = 0;
    let pajakBabi = 0;
    let totalPenerimaan = 0;
    const penyetorSet = new Set<string>();

    for (const item of kelurahanFilteredItems) {
      penyetorSet.add(item.namaPenyetor.toLowerCase());
      totalPenerimaan += item.nilaiPajak;
      const ket = item.keterangan.toLowerCase();
      if (ket.includes('tuka')) {
        rambuTuka += item.nilaiPajak;
      } else {
        rambuSolo += item.nilaiPajak;
      }
      const jenis = item.jenisTangkeanSura.toUpperCase();
      if (jenis.includes('KERBAU')) pajakKerbau += item.nilaiPajak;
      else if (jenis.includes('BABI')) pajakBabi += item.nilaiPajak;
    }

    return {
      jumlahPenyetor: kelurahanFilteredItems.length,
      unikPenyetor: penyetorSet.size,
      rambuTuka,
      rambuSolo,
      pajakKerbau,
      pajakBabi,
      totalPenerimaan,
    };
  }, [kelurahanFilteredItems]);

  // ------------------------------------------------------------------
  // TAB 3: Pemasukan per Pesta
  // ------------------------------------------------------------------
  const pestaReportRows = useMemo(() => {
    const items = rekapKecData?.items || [];
    const txItems = rekapPenyetorData?.items || [];

    const txStatsByPesta = new Map<string, { kerbau: number; babi: number }>();
    for (const tx of txItems) {
      const k = normalizeKey(tx.namaPesta);
      if (!txStatsByPesta.has(k)) txStatsByPesta.set(k, { kerbau: 0, babi: 0 });
      const st = txStatsByPesta.get(k)!;
      const j = tx.jenisTangkeanSura.toUpperCase();
      if (j.includes('KERBAU')) st.kerbau += 1;
      else if (j.includes('BABI')) st.babi += 1;
    }

    const mapped = items.map((item) => {
      const master = pestaById.get(item.pestaId);
      const stats = txStatsByPesta.get(normalizeKey(item.namaPesta)) || { kerbau: 0, babi: 0 };
      const lokasi = master?.lembang
        ? `${master.lembang}, ${item.kecamatan}`
        : item.kecamatan || '-';
      return {
        pestaId: item.pestaId,
        namaPesta: item.namaPesta,
        kategoriLabel: item.kategoriLabel,
        tanggalAcara: master?.tanggalAcara || item.tanggal,
        penanggungJawab: master?.namaPemilik || '-',
        kecamatan: item.kecamatan,
        lokasi,
        jumlahTransaksi: item.jumlahTransaksi,
        kerbauCount: stats.kerbau,
        babiCount: stats.babi,
        totalPenerimaan: item.nilaiPajak,
      };
    });

    return mapped.filter((row) => {
      if (
        selectedKecPesta !== 'ALL' &&
        normalizeKey(row.kecamatan) !== normalizeKey(selectedKecPesta)
      ) {
        return false;
      }
      if (searchPesta.trim()) {
        const q = searchPesta.trim().toLowerCase();
        return (
          row.namaPesta.toLowerCase().includes(q) ||
          row.penanggungJawab.toLowerCase().includes(q) ||
          row.lokasi.toLowerCase().includes(q)
        );
      }
      return true;
    });
  }, [rekapKecData, rekapPenyetorData, pestaById, selectedKecPesta, searchPesta]);

  const pestaGrandTotal = useMemo(
    () => pestaReportRows.reduce((sum, r) => sum + r.totalPenerimaan, 0),
    [pestaReportRows],
  );

  // Handlers
  const handlePrint = () => {
    window.print();
  };

  const handleExportPdf = () => {
    if (activeTab === 'kecamatan') {
      exportRekapKecamatanPdf({
        periodeLabel: periode.label,
        rows: kecamatanSummary.rows,
        totalRambuTuka: kecamatanSummary.totals.rambuTuka,
        totalRambuSolo: kecamatanSummary.totals.rambuSolo,
        totalKerbau: kecamatanSummary.totals.kerbau,
        totalBabi: kecamatanSummary.totals.babi,
        grandTotal: kecamatanSummary.totals.total,
      });
    } else if (activeTab === 'kelurahan') {
      exportRekapKelurahanPdf({
        periodeLabel: periode.label,
        wilayahLabel:
          selectedWilayah === 'ALL' ? 'Semua Kelurahan / Lembang' : selectedWilayah,
        items: kelurahanFilteredItems.map((it, idx) => ({
          no: idx + 1,
          tanggal: it.tanggal,
          namaPesta: it.namaPesta,
          namaPenyetor: it.namaPenyetor,
          jenisTangkeanSura: it.jenisTangkeanSura,
          nilaiPajak: it.nilaiPajak,
          yangDituju: it.yangDituju,
          keterangan: it.keterangan,
        })),
        pajakKerbau: kelurahanSummary.pajakKerbau,
        pajakBabi: kelurahanSummary.pajakBabi,
        totalPenerimaan: kelurahanSummary.totalPenerimaan,
      });
    } else {
      exportPemasukanPestaPdf({
        periodeLabel: periode.label,
        kecamatanLabel:
          selectedKecPesta === 'ALL' ? 'Semua Kecamatan' : selectedKecPesta,
        rows: pestaReportRows,
        grandTotal: pestaGrandTotal,
      });
    }
  };

  return (
    <div className="space-y-5">
      {/* Page Title & Tabs */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 no-print">
        <div>
          <h1 className="text-xl font-bold text-slate-900">
            Laporan Penerimaan Pajak Adat
          </h1>
          <p className="text-xs text-slate-500 mt-0.5">
            Rekapitulasi resmi Tangkean Sura&apos; Kabupaten Tana Toraja
          </p>
        </div>

        <div className="flex items-center gap-2">
          <button
            type="button"
            onClick={handlePrint}
            className="inline-flex items-center gap-1.5 rounded-xl border border-slate-300 bg-white hover:bg-slate-50 px-3.5 py-2 text-xs font-semibold text-slate-700 shadow-xs transition-colors cursor-pointer"
          >
            <Printer className="h-4 w-4 text-slate-600" />
            <span>Cetak Laporan</span>
          </button>
          <button
            type="button"
            onClick={handleExportPdf}
            className="inline-flex items-center gap-1.5 rounded-xl bg-[#0A3678] hover:bg-[#0D47A1] px-3.5 py-2 text-xs font-semibold text-white shadow-xs transition-colors cursor-pointer"
          >
            <FileDown className="h-4 w-4" />
            <span>Export PDF</span>
          </button>
        </div>
      </div>

      {/* Sub-tabs */}
      <div className="no-print flex flex-wrap gap-2 border-b border-slate-200 pb-3">
        {[
          { key: 'kecamatan' as LaporanTab, label: 'Rekap per Kecamatan' },
          { key: 'kelurahan' as LaporanTab, label: 'Rekap per Kelurahan / Lembang' },
          { key: 'pesta' as LaporanTab, label: 'Pemasukan per Pesta' },
        ].map((tab) => {
          const isActive = activeTab === tab.key;
          return (
            <button
              key={tab.key}
              type="button"
              onClick={() => setActiveTab(tab.key)}
              className={`px-4 py-2 rounded-xl text-xs sm:text-sm font-semibold transition-all cursor-pointer ${
                isActive
                  ? 'bg-[#0A3678] text-white shadow-sm'
                  : 'bg-white text-slate-600 border border-slate-200 hover:bg-slate-50'
              }`}
            >
              {tab.label}
            </button>
          );
        })}
      </div>

      {/* Filter Bar */}
      <div className="no-print bg-white rounded-2xl border border-slate-200/80 shadow-xs p-4 flex flex-wrap items-end gap-3">
        <div>
          <label className="block text-[11px] font-semibold text-slate-500 uppercase tracking-wider mb-1">
            Bulan
          </label>
          <div className="relative">
            <Calendar className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
            <select
              value={draftBulan}
              onChange={(e) => setDraftBulan(Number(e.target.value))}
              className="rounded-xl border border-slate-300 bg-slate-50 pl-9 pr-8 py-2 text-xs sm:text-sm font-medium text-slate-800 focus:border-[#0D47A1] focus:bg-white focus:outline-none"
            >
              {NAMA_BULAN.map((m) => (
                <option key={m.value} value={m.value}>
                  {m.label}
                </option>
              ))}
            </select>
          </div>
        </div>

        <div>
          <label className="block text-[11px] font-semibold text-slate-500 uppercase tracking-wider mb-1">
            Tahun
          </label>
          <select
            value={draftTahun}
            onChange={(e) => setDraftTahun(Number(e.target.value))}
            className="rounded-xl border border-slate-300 bg-slate-50 px-3.5 py-2 text-xs sm:text-sm font-medium text-slate-800 focus:border-[#0D47A1] focus:bg-white focus:outline-none"
          >
            {TAHUN_OPTIONS.map((y) => (
              <option key={y} value={y}>
                {y}
              </option>
            ))}
          </select>
        </div>

        {activeTab === 'kelurahan' && (
          <div className="min-w-[220px]">
            <label className="block text-[11px] font-semibold text-slate-500 uppercase tracking-wider mb-1">
              Kelurahan / Lembang
            </label>
            <div className="relative">
              <MapPin className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2 pointer-events-none" />
              <select
                value={selectedWilayah}
                onChange={(e) => setSelectedWilayah(e.target.value)}
                className="w-full rounded-xl border border-slate-300 bg-slate-50 pl-9 pr-8 py-2 text-xs sm:text-sm font-medium text-slate-800 focus:border-[#0D47A1] focus:bg-white focus:outline-none"
              >
                <option value="ALL">Semua Kelurahan / Lembang</option>
                {kelurahanOptions.map((opt) => (
                  <option key={opt} value={opt}>
                    {opt}
                  </option>
                ))}
              </select>
            </div>
          </div>
        )}

        {activeTab === 'pesta' && (
          <>
            <div className="min-w-[190px]">
              <label className="block text-[11px] font-semibold text-slate-500 uppercase tracking-wider mb-1">
                Kecamatan
              </label>
              <select
                value={selectedKecPesta}
                onChange={(e) => setSelectedKecPesta(e.target.value)}
                className="w-full rounded-xl border border-slate-300 bg-slate-50 px-3.5 py-2 text-xs sm:text-sm font-medium text-slate-800 focus:border-[#0D47A1] focus:bg-white focus:outline-none"
              >
                <option value="ALL">Semua Kecamatan</option>
                {KECAMATAN_TANA_TORAJA.map((k) => (
                  <option key={k} value={k}>
                    {k}
                  </option>
                ))}
              </select>
            </div>

            <div className="flex-1 min-w-[200px]">
              <label className="block text-[11px] font-semibold text-slate-500 uppercase tracking-wider mb-1">
                Cari Pesta / Penanggungjawab
              </label>
              <div className="relative">
                <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  type="text"
                  value={searchPesta}
                  onChange={(e) => setSearchPesta(e.target.value)}
                  placeholder="Ketik nama pesta atau pemilik..."
                  className="w-full rounded-xl border border-slate-300 bg-slate-50 pl-9 pr-3.5 py-2 text-xs sm:text-sm text-slate-800 focus:border-[#0D47A1] focus:bg-white focus:outline-none"
                />
              </div>
            </div>
          </>
        )}

        <button
          type="button"
          onClick={handleTampilkanData}
          disabled={loading}
          className="inline-flex items-center gap-2 rounded-xl bg-[#0D47A1] hover:bg-[#0A3678] disabled:opacity-60 px-4 py-2 text-xs sm:text-sm font-semibold text-white shadow-xs transition-colors cursor-pointer"
        >
          <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} />
          <span>Tampilkan Data</span>
        </button>
      </div>

      {error && (
        <div className="rounded-xl bg-amber-50 border border-amber-200 px-4 py-3 text-xs text-amber-800">
          {error} — Menampilkan data terakhir / kosong. Pastikan server backend aktif di port 4000.
        </div>
      )}

      {/* ============================================================ */}
      {/* TAB 1: REKAP PER KECAMATAN                                   */}
      {/* ============================================================ */}
      {activeTab === 'kecamatan' && (
        <div className="space-y-5">
          {/* 4 KPI Cards */}
          <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-slate-500">Rambu Tuka</span>
                <span className="rounded-full bg-blue-50 px-2 py-0.5 text-[11px] font-bold text-[#0D47A1]">
                  {kpiKec.pctTuka}%
                </span>
              </div>
              <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
                {formatRupiah(kpiKec.rambuTuka)}
              </div>
              <div className="mt-1 text-[11px] text-slate-400">Upacara Syukuran</div>
            </div>

            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-slate-500">Rambu Solo&apos;</span>
                <span className="rounded-full bg-amber-50 px-2 py-0.5 text-[11px] font-bold text-amber-700">
                  {kpiKec.pctSolo}%
                </span>
              </div>
              <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
                {formatRupiah(kpiKec.rambuSolo)}
              </div>
              <div className="mt-1 text-[11px] text-slate-400">Upacara Kedukaan</div>
            </div>

            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-slate-500">Kerbau</span>
                <span className="rounded-full bg-emerald-50 px-2 py-0.5 text-[11px] font-bold text-emerald-700">
                  {kpiKec.pctKerbau}%
                </span>
              </div>
              <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
                {formatRupiah(kpiKec.kerbau)}
              </div>
              <div className="mt-1 text-[11px] text-slate-400">
                {rekapKecData?.ringkasan.kerbauCount ?? 0} ekor tercatat
              </div>
            </div>

            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-slate-500">Babi</span>
                <span className="rounded-full bg-indigo-50 px-2 py-0.5 text-[11px] font-bold text-indigo-700">
                  {kpiKec.pctBabi}%
                </span>
              </div>
              <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
                {formatRupiah(kpiKec.babi)}
              </div>
              <div className="mt-1 text-[11px] text-slate-400">
                {rekapKecData?.ringkasan.babiCount ?? 0} ekor tercatat
              </div>
            </div>
          </div>

          {/* Main 2-column Grid */}
          <div className="grid grid-cols-1 xl:grid-cols-12 gap-5 items-start">
            {/* Left: Table (19 Kecamatan) */}
            <div className="xl:col-span-8 bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
              <div className="px-5 py-3.5 border-b border-slate-200 flex items-center justify-between">
                <div>
                  <h2 className="text-sm font-bold text-slate-900">
                    Rekap per Kecamatan
                  </h2>
                  <p className="text-[11px] text-slate-500">
                    19 Kecamatan Kabupaten Tana Toraja • Periode {periode.label}
                  </p>
                </div>
                <span className="rounded-lg bg-blue-50 px-2.5 py-1 text-[11px] font-semibold text-[#0A3678]">
                  {kecamatanSummary.totals.jumlahPesta} Pesta
                </span>
              </div>

              <div className="overflow-x-auto">
                <table className="w-full text-xs text-left border-collapse">
                  <thead>
                    <tr className="bg-[#0A3678] text-white">
                      <th className="py-2.5 px-3 font-semibold text-center w-10">No</th>
                      <th className="py-2.5 px-3 font-semibold">Kecamatan</th>
                      <th className="py-2.5 px-3 font-semibold text-center">Pesta</th>
                      <th className="py-2.5 px-3 font-semibold text-right">Rambu Tuka</th>
                      <th className="py-2.5 px-3 font-semibold text-right">Rambu Solo&apos;</th>
                      <th className="py-2.5 px-3 font-semibold text-right">Kerbau</th>
                      <th className="py-2.5 px-3 font-semibold text-right">Babi</th>
                      <th className="py-2.5 px-3 font-semibold text-right">Total Penerimaan</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-slate-100">
                    {kecamatanSummary.rows.map((row, idx) => (
                      <tr
                        key={row.kecamatan}
                        className="hover:bg-blue-50/40 transition-colors"
                      >
                        <td className="py-2 px-3 text-center text-slate-500 tabular-nums">
                          {idx + 1}
                        </td>
                        <td className="py-2 px-3 font-semibold text-slate-800">
                          {row.kecamatan}
                        </td>
                        <td className="py-2 px-3 text-center text-slate-600 tabular-nums">
                          {row.jumlahPesta}
                        </td>
                        <td className="py-2 px-3 text-right text-slate-700 tabular-nums">
                          {formatRupiah(row.rambuTuka, false)}
                        </td>
                        <td className="py-2 px-3 text-right text-slate-700 tabular-nums">
                          {formatRupiah(row.rambuSolo, false)}
                        </td>
                        <td className="py-2 px-3 text-right text-slate-700 tabular-nums">
                          {formatRupiah(row.kerbau, false)}
                        </td>
                        <td className="py-2 px-3 text-right text-slate-700 tabular-nums">
                          {formatRupiah(row.babi, false)}
                        </td>
                        <td className="py-2 px-3 text-right font-bold text-[#0A3678] tabular-nums">
                          {formatRupiah(row.total)}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                  <tfoot>
                    <tr className="bg-slate-100 border-t-2 border-slate-300 font-bold text-slate-900">
                      <td colSpan={2} className="py-3 px-3 uppercase tracking-wide">
                        Total Kabupaten Tana Toraja
                      </td>
                      <td className="py-3 px-3 text-center tabular-nums">
                        {kecamatanSummary.totals.jumlahPesta}
                      </td>
                      <td className="py-3 px-3 text-right tabular-nums">
                        {formatRupiah(kecamatanSummary.totals.rambuTuka, false)}
                      </td>
                      <td className="py-3 px-3 text-right tabular-nums">
                        {formatRupiah(kecamatanSummary.totals.rambuSolo, false)}
                      </td>
                      <td className="py-3 px-3 text-right tabular-nums">
                        {formatRupiah(kecamatanSummary.totals.kerbau, false)}
                      </td>
                      <td className="py-3 px-3 text-right tabular-nums">
                        {formatRupiah(kecamatanSummary.totals.babi, false)}
                      </td>
                      <td className="py-3 px-3 text-right text-[#0A3678] tabular-nums">
                        {formatRupiah(kecamatanSummary.totals.total)}
                      </td>
                    </tr>
                  </tfoot>
                </table>
              </div>
            </div>

            {/* Right Column: Total Dark Blue Card, Donut Chart, Jenis Hewan */}
            <div className="xl:col-span-4 space-y-5">
              {/* Dark Blue Total Card */}
              <div className="rounded-2xl bg-gradient-to-br from-[#0A3678] to-[#0D47A1] p-5 text-white shadow-md">
                <div className="flex items-center gap-2 text-xs font-semibold text-blue-200 uppercase tracking-wider">
                  <Landmark className="h-4 w-4 text-amber-300" />
                  <span>Total Penerimaan Pajak Kabupaten Tana Toraja</span>
                </div>
                <div className="mt-3 text-2xl sm:text-3xl font-extrabold tracking-tight tabular-nums">
                  {formatRupiah(kpiKec.total)}
                </div>
                <div className="mt-2 text-xs text-blue-100">
                  Periode {periode.label} • Status Lunas
                </div>
              </div>

              {/* Komposisi Penerimaan Donut */}
              <div className="bg-white rounded-2xl border border-slate-200/80 p-5 shadow-xs">
                <h3 className="text-sm font-bold text-slate-900 mb-3">
                  Komposisi Penerimaan
                </h3>
                <DonutChart
                  rambuTukaNominal={kpiKec.rambuTuka}
                  rambuSoloNominal={kpiKec.rambuSolo}
                />
              </div>

              {/* Rekap Berdasarkan Jenis Hewan */}
              <div className="bg-white rounded-2xl border border-slate-200/80 p-5 shadow-xs space-y-3.5">
                <h3 className="text-sm font-bold text-slate-900">
                  Rekap Berdasarkan Jenis Hewan
                </h3>

                <div>
                  <div className="flex justify-between text-xs mb-1">
                    <span className="font-semibold text-slate-700">Kerbau</span>
                    <span className="font-bold text-slate-900 tabular-nums">
                      {formatRupiah(kpiKec.kerbau)}
                    </span>
                  </div>
                  <div className="h-2.5 w-full rounded-full bg-slate-100 overflow-hidden">
                    <div
                      className="h-full rounded-full bg-[#0A3678]"
                      style={{ width: `${kpiKec.pctKerbau}%` }}
                    />
                  </div>
                </div>

                <div>
                  <div className="flex justify-between text-xs mb-1">
                    <span className="font-semibold text-slate-700">Babi</span>
                    <span className="font-bold text-slate-900 tabular-nums">
                      {formatRupiah(kpiKec.babi)}
                    </span>
                  </div>
                  <div className="h-2.5 w-full rounded-full bg-slate-100 overflow-hidden">
                    <div
                      className="h-full rounded-full bg-amber-500"
                      style={{ width: `${kpiKec.pctBabi}%` }}
                    />
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* ============================================================ */}
      {/* TAB 2: REKAP PER KELURAHAN / LEMBANG                         */}
      {/* ============================================================ */}
      {activeTab === 'kelurahan' && (
        <div className="space-y-5">
          {/* 4 KPI Cards */}
          <div className="grid grid-cols-1 sm:grid-cols-2 xl:grid-cols-4 gap-4">
            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
                <span>Jumlah Penyetor</span>
                <Users className="h-4 w-4 text-[#0D47A1]" />
              </div>
              <div className="mt-2 text-2xl font-extrabold text-slate-900 tabular-nums">
                {kelurahanSummary.jumlahPenyetor}
              </div>
              <div className="mt-1 text-[11px] text-slate-400">
                {kelurahanSummary.unikPenyetor} wajib pajak unik
              </div>
            </div>

            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
                <span>Rambu Tuka&apos;</span>
                <Sparkles className="h-4 w-4 text-emerald-600" />
              </div>
              <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
                {formatRupiah(kelurahanSummary.rambuTuka)}
              </div>
              <div className="mt-1 text-[11px] text-slate-400">Acara Syukuran</div>
            </div>

            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
                <span>Rambu Solo&apos;</span>
                <Flame className="h-4 w-4 text-amber-600" />
              </div>
              <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
                {formatRupiah(kelurahanSummary.rambuSolo)}
              </div>
              <div className="mt-1 text-[11px] text-slate-400">Acara Kedukaan</div>
            </div>

            <div className="bg-[#0A3678] rounded-2xl p-4 text-white shadow-sm">
              <div className="text-xs font-semibold text-blue-200">
                Total Penerimaan Pajak
              </div>
              <div className="mt-2 text-lg font-extrabold tabular-nums">
                {formatRupiah(kelurahanSummary.totalPenerimaan)}
              </div>
              <div className="mt-1 text-[11px] text-blue-200">
                {selectedWilayah === 'ALL' ? 'Semua Wilayah' : selectedWilayah}
              </div>
            </div>
          </div>

          {/* Table */}
          <div className="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
            <div className="px-5 py-3.5 border-b border-slate-200 flex items-center justify-between">
              <div>
                <h2 className="text-sm font-bold text-slate-900">
                  Daftar Penyetor Pajak per Kelurahan / Lembang
                </h2>
                <p className="text-[11px] text-slate-500">
                  Periode {periode.label} •{' '}
                  {selectedWilayah === 'ALL' ? 'Semua Kelurahan / Lembang' : selectedWilayah}
                </p>
              </div>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-xs text-left border-collapse">
                <thead>
                  <tr className="bg-[#0A3678] text-white">
                    <th className="py-2.5 px-3 font-semibold text-center w-10">No</th>
                    <th className="py-2.5 px-3 font-semibold">Tanggal</th>
                    <th className="py-2.5 px-3 font-semibold">Nama Pesta</th>
                    <th className="py-2.5 px-3 font-semibold">Nama Wajib Pajak</th>
                    <th className="py-2.5 px-3 font-semibold">Jenis Tangkean Sura&apos;</th>
                    <th className="py-2.5 px-3 font-semibold text-right">Nilai Pajak (Rp)</th>
                    <th className="py-2.5 px-3 font-semibold">Yang Dituju</th>
                    <th className="py-2.5 px-3 font-semibold">Keterangan</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {kelurahanFilteredItems.length === 0 ? (
                    <tr>
                      <td colSpan={8} className="py-10 text-center text-slate-400">
                        Tidak ada transaksi lunas pada periode dan wilayah yang dipilih.
                      </td>
                    </tr>
                  ) : (
                    kelurahanFilteredItems.map((item, idx) => (
                      <tr key={item.transaksiId} className="hover:bg-blue-50/40">
                        <td className="py-2.5 px-3 text-center text-slate-500 tabular-nums">
                          {idx + 1}
                        </td>
                        <td className="py-2.5 px-3 whitespace-nowrap text-slate-600">
                          {formatTanggalId(item.tanggal)}
                        </td>
                        <td className="py-2.5 px-3 font-semibold text-slate-800">
                          {item.namaPesta}
                        </td>
                        <td className="py-2.5 px-3 text-slate-700">{item.namaPenyetor}</td>
                        <td className="py-2.5 px-3">
                          <span className="inline-flex rounded-md bg-slate-100 px-2 py-0.5 font-medium text-slate-700">
                            {item.jenisTangkeanSura}
                          </span>
                        </td>
                        <td className="py-2.5 px-3 text-right font-bold text-[#0A3678] tabular-nums">
                          {formatRupiah(item.nilaiPajak)}
                        </td>
                        <td className="py-2.5 px-3 text-slate-600">{item.yangDituju}</td>
                        <td className="py-2.5 px-3 text-slate-600">{item.keterangan}</td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>

          {/* Bottom Summary Bar */}
          <div className="grid grid-cols-1 lg:grid-cols-12 gap-4 items-stretch">
            <div className="lg:col-span-8 bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs flex flex-wrap items-center justify-between gap-4">
              <div>
                <div className="text-xs font-bold uppercase tracking-wider text-slate-500">
                  Ringkasan Penerimaan
                </div>
                <div className="text-[11px] text-slate-400">
                  Rincian berdasarkan jenis hewan Tangkean Sura&apos;
                </div>
              </div>
              <div className="flex flex-wrap gap-6">
                <div>
                  <div className="text-[11px] font-medium text-slate-500">Pajak Kerbau</div>
                  <div className="text-base font-extrabold text-slate-900 tabular-nums">
                    {formatRupiah(kelurahanSummary.pajakKerbau)}
                  </div>
                </div>
                <div className="border-l border-slate-200 pl-6">
                  <div className="text-[11px] font-medium text-slate-500">Pajak Babi</div>
                  <div className="text-base font-extrabold text-slate-900 tabular-nums">
                    {formatRupiah(kelurahanSummary.pajakBabi)}
                  </div>
                </div>
              </div>
            </div>

            <div className="lg:col-span-4 rounded-2xl bg-gradient-to-r from-[#0A3678] to-[#0D47A1] p-4 text-white shadow-md flex flex-col justify-center">
              <div className="text-xs font-semibold text-blue-200 uppercase">
                Total Penerimaan
              </div>
              <div className="mt-1 text-xl font-extrabold tabular-nums">
                {formatRupiah(kelurahanSummary.totalPenerimaan)}
              </div>
            </div>
          </div>
        </div>
      )}

      {/* ============================================================ */}
      {/* TAB 3: PEMASUKAN PER PESTA                                   */}
      {/* ============================================================ */}
      {activeTab === 'pesta' && (
        <div className="space-y-5">
          {/* Summary Cards */}
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="text-xs font-semibold text-slate-500">Jumlah Pesta</div>
              <div className="mt-1.5 text-2xl font-extrabold text-slate-900 tabular-nums">
                {pestaReportRows.length}
              </div>
              <div className="mt-0.5 text-[11px] text-slate-400">Acara dengan setoran lunas</div>
            </div>
            <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
              <div className="text-xs font-semibold text-slate-500">Total Transaksi</div>
              <div className="mt-1.5 text-2xl font-extrabold text-slate-900 tabular-nums">
                {pestaReportRows.reduce((s, r) => s + r.jumlahTransaksi, 0)}
              </div>
              <div className="mt-0.5 text-[11px] text-slate-400">Struk lunas tercatat</div>
            </div>
            <div className="rounded-2xl bg-gradient-to-r from-[#0A3678] to-[#0D47A1] p-4 text-white shadow-sm">
              <div className="text-xs font-semibold text-blue-200">
                Total Penerimaan Pesta
              </div>
              <div className="mt-1.5 text-2xl font-extrabold tabular-nums">
                {formatRupiah(pestaGrandTotal)}
              </div>
              <div className="mt-0.5 text-[11px] text-blue-200">Periode {periode.label}</div>
            </div>
          </div>

          {/* Table */}
          <div className="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
            <div className="px-5 py-3.5 border-b border-slate-200">
              <h2 className="text-sm font-bold text-slate-900">
                Laporan Pemasukan per Pesta
              </h2>
              <p className="text-[11px] text-slate-500">
                Rincian pemasukan pajak daerah per acara adat • Periode {periode.label}
              </p>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-xs text-left border-collapse">
                <thead>
                  <tr className="bg-[#0A3678] text-white">
                    <th className="py-2.5 px-3 font-semibold text-center w-10">No</th>
                    <th className="py-2.5 px-3 font-semibold">Nama Pesta</th>
                    <th className="py-2.5 px-3 font-semibold">Kategori</th>
                    <th className="py-2.5 px-3 font-semibold">Tanggal Acara</th>
                    <th className="py-2.5 px-3 font-semibold">Penanggungjawab</th>
                    <th className="py-2.5 px-3 font-semibold">Lokasi</th>
                    <th className="py-2.5 px-3 font-semibold text-center">Jml Tx</th>
                    <th className="py-2.5 px-3 font-semibold text-center">Kerbau</th>
                    <th className="py-2.5 px-3 font-semibold text-center">Babi</th>
                    <th className="py-2.5 px-3 font-semibold text-right">Total Penerimaan</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {pestaReportRows.length === 0 ? (
                    <tr>
                      <td colSpan={10} className="py-10 text-center text-slate-400">
                        Tidak ada data pesta pada filter yang dipilih.
                      </td>
                    </tr>
                  ) : (
                    pestaReportRows.map((row, idx) => (
                      <tr key={row.pestaId} className="hover:bg-blue-50/40">
                        <td className="py-2.5 px-3 text-center text-slate-500 tabular-nums">
                          {idx + 1}
                        </td>
                        <td className="py-2.5 px-3 font-semibold text-slate-800">
                          {row.namaPesta}
                        </td>
                        <td className="py-2.5 px-3">
                          <span
                            className={`inline-flex rounded-full px-2 py-0.5 text-[11px] font-semibold ${
                              row.kategoriLabel.includes('Solo')
                                ? 'bg-amber-50 text-amber-700'
                                : 'bg-blue-50 text-[#0D47A1]'
                            }`}
                          >
                            {row.kategoriLabel}
                          </span>
                        </td>
                        <td className="py-2.5 px-3 whitespace-nowrap text-slate-600">
                          {formatTanggalId(row.tanggalAcara)}
                        </td>
                        <td className="py-2.5 px-3 text-slate-700">{row.penanggungJawab}</td>
                        <td className="py-2.5 px-3 text-slate-600">{row.lokasi}</td>
                        <td className="py-2.5 px-3 text-center tabular-nums">
                          {row.jumlahTransaksi}
                        </td>
                        <td className="py-2.5 px-3 text-center tabular-nums">
                          {row.kerbauCount}
                        </td>
                        <td className="py-2.5 px-3 text-center tabular-nums">
                          {row.babiCount}
                        </td>
                        <td className="py-2.5 px-3 text-right font-bold text-[#0A3678] tabular-nums">
                          {formatRupiah(row.totalPenerimaan)}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
