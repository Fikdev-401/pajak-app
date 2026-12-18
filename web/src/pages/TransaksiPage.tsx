import React, { useEffect, useMemo, useState } from 'react';
import { Search, RefreshCw } from 'lucide-react';
import { formatRupiah, formatTanggalId } from '../constants/wilayah';
import { fetchTransaksiList } from '../services/api';
import type { TransaksiItem } from '../types';

export const TransaksiPage: React.FC = () => {
  const [items, setItems] = useState<TransaksiItem[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState('ALL');

  const loadData = async () => {
    setLoading(true);
    setError(null);
    try {
      const data = await fetchTransaksiList();
      setItems(data);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat daftar transaksi.');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  const filtered = useMemo(() => {
    return items.filter((tx) => {
      if (statusFilter !== 'ALL' && tx.status !== statusFilter) return false;
      if (search.trim()) {
        const q = search.trim().toLowerCase();
        return (
          tx.kodeStruk.toLowerCase().includes(q) ||
          (tx.wajibPajakNama || '').toLowerCase().includes(q) ||
          (tx.pesta?.namaPesta || '').toLowerCase().includes(q) ||
          (tx.pesta?.kecamatan || '').toLowerCase().includes(q)
        );
      }
      return true;
    });
  }, [items, search, statusFilter]);

  return (
    <div className="space-y-5">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div>
          <h1 className="text-xl font-bold text-slate-900">Data Transaksi Pajak</h1>
          <p className="text-xs text-slate-500 mt-0.5">
            Daftar seluruh transaksi setoran pajak Tangkean Sura&apos; (Mode Lihat)
          </p>
        </div>

        <button
          type="button"
          onClick={loadData}
          disabled={loading}
          className="inline-flex items-center gap-2 self-start rounded-xl bg-[#0A3678] hover:bg-[#0D47A1] px-4 py-2 text-xs font-semibold text-white cursor-pointer"
        >
          <RefreshCw className={`h-4 w-4 ${loading ? 'animate-spin' : ''}`} />
          <span>Muat Ulang</span>
        </button>
      </div>

      {/* Filter Bar */}
      <div className="bg-white rounded-2xl border border-slate-200/80 p-4 shadow-xs flex flex-wrap gap-3 items-center">
        <div className="relative flex-1 min-w-[220px]">
          <Search className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Cari kode struk, wajib pajak, nama pesta, atau kecamatan..."
            className="w-full rounded-xl border border-slate-300 bg-slate-50 pl-9 pr-3.5 py-2 text-xs sm:text-sm focus:bg-white focus:border-[#0D47A1] focus:outline-none"
          />
        </div>

        <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          className="rounded-xl border border-slate-300 bg-slate-50 px-3.5 py-2 text-xs sm:text-sm font-medium text-slate-800 focus:border-[#0D47A1] focus:outline-none"
        >
          <option value="ALL">Semua Status</option>
          <option value="LUNAS">LUNAS</option>
          <option value="PENDING">PENDING</option>
          <option value="VOID">VOID</option>
        </select>
      </div>

      {error && (
        <div className="rounded-xl bg-amber-50 border border-amber-200 px-4 py-3 text-xs text-amber-800">
          {error}
        </div>
      )}

      {/* Table */}
      <div className="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
        <div className="overflow-x-auto">
          <table className="w-full text-xs text-left border-collapse">
            <thead>
              <tr className="bg-[#0A3678] text-white">
                <th className="py-2.5 px-3 font-semibold text-center w-10">No</th>
                <th className="py-2.5 px-3 font-semibold">Kode Struk</th>
                <th className="py-2.5 px-3 font-semibold">Tanggal</th>
                <th className="py-2.5 px-3 font-semibold">Wajib Pajak</th>
                <th className="py-2.5 px-3 font-semibold">Nama Pesta</th>
                <th className="py-2.5 px-3 font-semibold">Kecamatan</th>
                <th className="py-2.5 px-3 font-semibold">Jenis Hewan</th>
                <th className="py-2.5 px-3 font-semibold">Metode</th>
                <th className="py-2.5 px-3 font-semibold text-right">Nominal</th>
                <th className="py-2.5 px-3 font-semibold text-center">Status</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100">
              {filtered.length === 0 ? (
                <tr>
                  <td colSpan={10} className="py-10 text-center text-slate-400">
                    {loading ? 'Memuat transaksi...' : 'Tidak ada transaksi yang sesuai.'}
                  </td>
                </tr>
              ) : (
                filtered.map((tx, idx) => (
                  <tr key={tx.id} className="hover:bg-blue-50/40">
                    <td className="py-2.5 px-3 text-center text-slate-500 tabular-nums">
                      {idx + 1}
                    </td>
                    <td className="py-2.5 px-3 font-mono font-semibold text-slate-800">
                      {tx.kodeStruk}
                    </td>
                    <td className="py-2.5 px-3 whitespace-nowrap text-slate-600">
                      {formatTanggalId(tx.paidAt || tx.createdAt)}
                    </td>
                    <td className="py-2.5 px-3 text-slate-700">
                      {tx.wajibPajakNama || tx.pesta?.namaPemilik || '-'}
                    </td>
                    <td className="py-2.5 px-3 font-medium text-slate-800">
                      {tx.pesta?.namaPesta || '-'}
                    </td>
                    <td className="py-2.5 px-3 text-slate-600">
                      {tx.pesta?.kecamatan || '-'}
                    </td>
                    <td className="py-2.5 px-3 text-slate-700">{tx.jenisHewan}</td>
                    <td className="py-2.5 px-3 text-slate-600">{tx.metode}</td>
                    <td className="py-2.5 px-3 text-right font-bold text-[#0A3678] tabular-nums">
                      {formatRupiah(tx.nominal)}
                    </td>
                    <td className="py-2.5 px-3 text-center">
                      <span
                        className={`inline-flex rounded-full px-2 py-0.5 text-[11px] font-semibold ${
                          tx.status === 'LUNAS'
                            ? 'bg-emerald-50 text-emerald-700'
                            : tx.status === 'VOID'
                              ? 'bg-red-50 text-red-700'
                              : 'bg-amber-50 text-amber-700'
                        }`}
                      >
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
