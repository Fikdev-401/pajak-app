import React, { useEffect, useState } from 'react';
import {
  FileBarChart2,
  ReceiptText,
  Database,
  ArrowRight,
  Landmark,
  CheckCircle2,
} from 'lucide-react';
import { formatRupiah, formatTanggalId, getMonthRange } from '../constants/wilayah';
import { fetchRekapKecamatan, fetchTransaksiList } from '../services/api';
import type { RekapKecamatanResponse, TransaksiItem, User } from '../types';
import type { NavKey } from '../components/Layout';

interface BerandaPageProps {
  user: User;
  bulan: number;
  tahun: number;
  onNavigate: (nav: NavKey) => void;
}

export const BerandaPage: React.FC<BerandaPageProps> = ({
  user,
  bulan,
  tahun,
  onNavigate,
}) => {
  const [rekap, setRekap] = useState<RekapKecamatanResponse | null>(null);
  const [recentTx, setRecentTx] = useState<TransaksiItem[]>([]);
  const [loading, setLoading] = useState(true);

  const periode = getMonthRange(bulan, tahun);

  useEffect(() => {
    let active = true;
    setLoading(true);
    Promise.all([
      fetchRekapKecamatan({ dari: periode.dari, sampai: periode.sampai }).catch(() => null),
      fetchTransaksiList().catch(() => [] as TransaksiItem[]),
    ])
      .then(([rek, tx]) => {
        if (!active) return;
        setRekap(rek);
        setRecentTx(tx.slice(0, 8));
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [periode.dari, periode.sampai]);

  return (
    <div className="space-y-6">
      {/* Welcome Banner */}
      <div className="rounded-2xl bg-gradient-to-r from-[#0A3678] to-[#0D47A1] p-6 text-white shadow-md flex flex-col md:flex-row md:items-center md:justify-between gap-4">
        <div>
          <div className="text-xs font-semibold uppercase tracking-wider text-amber-300">
            Selamat Datang di Portal Web Report
          </div>
          <h1 className="mt-1 text-xl sm:text-2xl font-extrabold">
            {user.name || user.email}
          </h1>
          <p className="mt-1 text-xs sm:text-sm text-blue-100">
            Ringkasan penerimaan pajak adat Tangkean Sura&apos; Kabupaten Tana Toraja periode{' '}
            <span className="font-semibold text-white">{periode.label}</span>.
          </p>
        </div>

        <button
          type="button"
          onClick={() => onNavigate('laporan')}
          className="inline-flex items-center gap-2 self-start md:self-center rounded-xl bg-white text-[#0A3678] hover:bg-blue-50 px-4 py-2.5 text-xs sm:text-sm font-bold shadow-sm transition-colors cursor-pointer"
        >
          <FileBarChart2 className="h-4 w-4" />
          <span>Buka Laporan Lengkap</span>
          <ArrowRight className="h-4 w-4" />
        </button>
      </div>

      {/* Quick KPIs */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
          <div className="flex items-center justify-between text-xs font-semibold text-slate-500">
            <span>Total Penerimaan</span>
            <Landmark className="h-4 w-4 text-[#0A3678]" />
          </div>
          <div className="mt-2 text-lg font-extrabold text-[#0A3678] tabular-nums">
            {loading ? '...' : formatRupiah(rekap?.ringkasan.totalPenerimaan || 0)}
          </div>
          <div className="mt-1 text-[11px] text-slate-400">Periode {periode.label}</div>
        </div>

        <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
          <div className="text-xs font-semibold text-slate-500">Pajak Rambu Tuka</div>
          <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
            {loading ? '...' : formatRupiah(rekap?.ringkasan.rambuTukaNominal || 0)}
          </div>
          <div className="mt-1 text-[11px] text-slate-400">
            {rekap?.ringkasan.rambuTukaPesta || 0} pesta
          </div>
        </div>

        <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
          <div className="text-xs font-semibold text-slate-500">Pajak Rambu Solo&apos;</div>
          <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
            {loading ? '...' : formatRupiah(rekap?.ringkasan.rambuSoloNominal || 0)}
          </div>
          <div className="mt-1 text-[11px] text-slate-400">
            {rekap?.ringkasan.rambuSoloPesta || 0} pesta
          </div>
        </div>

        <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs">
          <div className="text-xs font-semibold text-slate-500">Total Pesta Tercatat</div>
          <div className="mt-2 text-lg font-extrabold text-slate-900 tabular-nums">
            {loading ? '...' : rekap?.ringkasan.totalPesta || 0}
          </div>
          <div className="mt-1 text-[11px] text-slate-400">
            {rekap?.ringkasan.kerbauCount || 0} Kerbau • {rekap?.ringkasan.babiCount || 0} Babi
          </div>
        </div>
      </div>

      {/* Quick Navigation Cards */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <button
          type="button"
          onClick={() => onNavigate('laporan')}
          className="text-left bg-white hover:border-[#0D47A1] rounded-2xl border border-slate-200 p-5 shadow-xs transition-all cursor-pointer group"
        >
          <div className="h-10 w-10 rounded-xl bg-blue-50 text-[#0A3678] flex items-center justify-center">
            <FileBarChart2 className="h-5 w-5" />
          </div>
          <h3 className="mt-3 text-sm font-bold text-slate-900 group-hover:text-[#0A3678]">
            Laporan Rekapitulasi &amp; Cetak PDF
          </h3>
          <p className="mt-1 text-xs text-slate-500">
            Lihat rekap per kecamatan, kelurahan/lembang, dan pemasukan per pesta.
          </p>
        </button>

        <button
          type="button"
          onClick={() => onNavigate('transaksi')}
          className="text-left bg-white hover:border-[#0D47A1] rounded-2xl border border-slate-200 p-5 shadow-xs transition-all cursor-pointer group"
        >
          <div className="h-10 w-10 rounded-xl bg-emerald-50 text-emerald-700 flex items-center justify-center">
            <ReceiptText className="h-5 w-5" />
          </div>
          <h3 className="mt-3 text-sm font-bold text-slate-900 group-hover:text-[#0A3678]">
            Pantau Transaksi Setoran
          </h3>
          <p className="mt-1 text-xs text-slate-500">
            Telusuri seluruh transaksi pembayaran pajak daerah secara read-only.
          </p>
        </button>

        <button
          type="button"
          onClick={() => onNavigate('master')}
          className="text-left bg-white hover:border-[#0D47A1] rounded-2xl border border-slate-200 p-5 shadow-xs transition-all cursor-pointer group"
        >
          <div className="h-10 w-10 rounded-xl bg-amber-50 text-amber-700 flex items-center justify-center">
            <Database className="h-5 w-5" />
          </div>
          <h3 className="mt-3 text-sm font-bold text-slate-900 group-hover:text-[#0A3678]">
            Master Data Pesta &amp; Tarif
          </h3>
          <p className="mt-1 text-xs text-slate-500">
            Periksa daftar pesta terdaftar dan tarif resmi Tangkean Sura&apos;.
          </p>
        </button>
      </div>

      {/* Recent Transactions */}
      <div className="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
        <div className="px-5 py-3.5 border-b border-slate-200 flex items-center justify-between">
          <h2 className="text-sm font-bold text-slate-900">Transaksi Terbaru</h2>
          <button
            type="button"
            onClick={() => onNavigate('transaksi')}
            className="text-xs font-semibold text-[#0D47A1] hover:underline cursor-pointer"
          >
            Lihat semua
          </button>
        </div>
        <div className="overflow-x-auto">
          <table className="w-full text-xs text-left border-collapse">
            <thead>
              <tr className="bg-slate-50 text-slate-600 border-b border-slate-200">
                <th className="py-2.5 px-4 font-semibold">Kode Struk</th>
                <th className="py-2.5 px-4 font-semibold">Tanggal</th>
                <th className="py-2.5 px-4 font-semibold">Wajib Pajak</th>
                <th className="py-2.5 px-4 font-semibold">Jenis</th>
                <th className="py-2.5 px-4 font-semibold text-right">Nominal</th>
                <th className="py-2.5 px-4 font-semibold text-center">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {recentTx.length === 0 ? (
                <tr>
                  <td colSpan={6} className="py-8 text-center text-slate-400">
                    {loading ? 'Memuat transaksi...' : 'Belum ada data transaksi.'}
                  </td>
                </tr>
              ) : (
                recentTx.map((tx) => (
                  <tr key={tx.id} className="hover:bg-slate-50">
                    <td className="py-2.5 px-4 font-mono font-semibold text-slate-700">
                      {tx.kodeStruk}
                    </td>
                    <td className="py-2.5 px-4 text-slate-600">
                      {formatTanggalId(tx.paidAt || tx.createdAt)}
                    </td>
                    <td className="py-2.5 px-4 text-slate-800 font-medium">
                      {tx.wajibPajakNama || tx.pesta?.namaPemilik || '-'}
                    </td>
                    <td className="py-2.5 px-4 text-slate-700">{tx.jenisHewan}</td>
                    <td className="py-2.5 px-4 text-right font-bold text-[#0A3678] tabular-nums">
                      {formatRupiah(tx.nominal)}
                    </td>
                    <td className="py-2.5 px-4 text-center">
                      <span className="inline-flex items-center gap-1 rounded-full bg-emerald-50 px-2 py-0.5 text-[11px] font-semibold text-emerald-700">
                        <CheckCircle2 className="h-3 w-3" />
                        {tx.status}
                      </span>
                    </td>
                  </tr>
                ))
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
};
