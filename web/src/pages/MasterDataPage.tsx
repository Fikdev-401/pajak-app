import React, { useEffect, useState } from 'react';
import { RefreshCw, Tag, CalendarDays } from 'lucide-react';
import { formatRupiah, formatTanggalId } from '../constants/wilayah';
import { fetchPestaList, fetchTarifList } from '../services/api';
import type { PestaItem, TarifPajak } from '../types';

export const MasterDataPage: React.FC = () => {
  const [tab, setTab] = useState<'pesta' | 'tarif'>('pesta');
  const [pestaList, setPestaList] = useState<PestaItem[]>([]);
  const [tarifList, setTarifList] = useState<TarifPajak[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const loadData = async () => {
    setLoading(true);
    setError(null);
    try {
      const [pesta, tarif] = await Promise.all([fetchPestaList(), fetchTarifList()]);
      setPestaList(pesta);
      setTarifList(tarif);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat master data.');
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    loadData();
  }, []);

  return (
    <div className="space-y-5">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div>
          <h1 className="text-xl font-bold text-slate-900">Master Data</h1>
          <p className="text-xs text-slate-500 mt-0.5">
            Referensi acara pesta adat dan tarif resmi Tangkean Sura&apos; (Mode Lihat)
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

      {/* Sub-tabs */}
      <div className="flex gap-2">
        <button
          type="button"
          onClick={() => setTab('pesta')}
          className={`inline-flex items-center gap-2 px-4 py-2 rounded-xl text-xs sm:text-sm font-semibold cursor-pointer ${
            tab === 'pesta'
              ? 'bg-[#0A3678] text-white shadow-xs'
              : 'bg-white text-slate-600 border border-slate-200 hover:bg-slate-50'
          }`}
        >
          <CalendarDays className="h-4 w-4" />
          <span>Daftar Pesta ({pestaList.length})</span>
        </button>
        <button
          type="button"
          onClick={() => setTab('tarif')}
          className={`inline-flex items-center gap-2 px-4 py-2 rounded-xl text-xs sm:text-sm font-semibold cursor-pointer ${
            tab === 'tarif'
              ? 'bg-[#0A3678] text-white shadow-xs'
              : 'bg-white text-slate-600 border border-slate-200 hover:bg-slate-50'
          }`}
        >
          <Tag className="h-4 w-4" />
          <span>Tarif Pajak ({tarifList.length})</span>
        </button>
      </div>

      {error && (
        <div className="rounded-xl bg-amber-50 border border-amber-200 px-4 py-3 text-xs text-amber-800">
          {error}
        </div>
      )}

      {tab === 'pesta' ? (
        <div className="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden">
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left border-collapse">
              <thead>
                <tr className="bg-[#0A3678] text-white">
                  <th className="py-2.5 px-3 font-semibold text-center w-10">No</th>
                  <th className="py-2.5 px-3 font-semibold">Nama Pesta</th>
                  <th className="py-2.5 px-3 font-semibold">Kategori</th>
                  <th className="py-2.5 px-3 font-semibold">Tanggal Acara</th>
                  <th className="py-2.5 px-3 font-semibold">Penanggungjawab</th>
                  <th className="py-2.5 px-3 font-semibold">Kecamatan</th>
                  <th className="py-2.5 px-3 font-semibold">Lembang / Kelurahan</th>
                  <th className="py-2.5 px-3 font-semibold">No. Surat Izin</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {pestaList.length === 0 ? (
                  <tr>
                    <td colSpan={8} className="py-10 text-center text-slate-400">
                      {loading ? 'Memuat daftar pesta...' : 'Belum ada data pesta.'}
                    </td>
                  </tr>
                ) : (
                  pestaList.map((p, idx) => (
                    <tr key={p.id} className="hover:bg-blue-50/40">
                      <td className="py-2.5 px-3 text-center text-slate-500 tabular-nums">
                        {idx + 1}
                      </td>
                      <td className="py-2.5 px-3 font-semibold text-slate-800">{p.namaPesta}</td>
                      <td className="py-2.5 px-3 text-slate-700">
                        {p.kategori === 'RAMBU_SOLO'
                          ? "Rambu Solo'"
                          : p.kategori === 'RAMBU_TUKA'
                            ? 'Rambu Tuka'
                            : 'Belum ditentukan'}
                      </td>
                      <td className="py-2.5 px-3 whitespace-nowrap text-slate-600">
                        {formatTanggalId(p.tanggalAcara)}
                      </td>
                      <td className="py-2.5 px-3 text-slate-700">{p.namaPemilik || '-'}</td>
                      <td className="py-2.5 px-3 text-slate-600">{p.kecamatan || '-'}</td>
                      <td className="py-2.5 px-3 text-slate-600">{p.lembang || '-'}</td>
                      <td className="py-2.5 px-3 font-mono text-slate-600">
                        {p.noSuratIzin || '-'}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      ) : (
        <div className="bg-white rounded-2xl border border-slate-200/80 shadow-xs overflow-hidden max-w-2xl">
          <div className="overflow-x-auto">
            <table className="w-full text-xs text-left border-collapse">
              <thead>
                <tr className="bg-[#0A3678] text-white">
                  <th className="py-2.5 px-4 font-semibold text-center w-12">No</th>
                  <th className="py-2.5 px-4 font-semibold">Jenis Tangkean Sura&apos;</th>
                  <th className="py-2.5 px-4 font-semibold text-right">Tarif Pajak (Rp)</th>
                  <th className="py-2.5 px-4 font-semibold">Terakhir Diperbarui</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {tarifList.length === 0 ? (
                  <tr>
                    <td colSpan={4} className="py-8 text-center text-slate-400">
                      {loading ? 'Memuat tarif...' : 'Belum ada data tarif.'}
                    </td>
                  </tr>
                ) : (
                  tarifList.map((t, idx) => (
                    <tr key={t.id} className="hover:bg-blue-50/40">
                      <td className="py-2.5 px-4 text-center text-slate-500 tabular-nums">
                        {idx + 1}
                      </td>
                      <td className="py-2.5 px-4 font-bold text-slate-800">{t.jenisHewan}</td>
                      <td className="py-2.5 px-4 text-right font-extrabold text-[#0A3678] tabular-nums">
                        {formatRupiah(t.nominal)}
                      </td>
                      <td className="py-2.5 px-4 text-slate-500">
                        {formatTanggalId(t.updatedAt)}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}
    </div>
  );
};
