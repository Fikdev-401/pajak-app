import React from 'react';
import {
  Home,
  FileBarChart2,
  ReceiptText,
  Database,
  LogOut,
  Eye,
  Menu,
  X,
} from 'lucide-react';
import type { User } from '../types';
import { ROLE_LABELS } from '../constants/wilayah';

export type NavKey = 'beranda' | 'laporan' | 'transaksi' | 'master';

interface LayoutProps {
  user: User;
  activeNav: NavKey;
  onSelectNav: (nav: NavKey) => void;
  onLogout: () => void;
  activePeriodLabel: string;
  children: React.ReactNode;
}

const NAV_ITEMS: { key: NavKey; label: string; icon: React.ComponentType<{ className?: string }> }[] = [
  { key: 'beranda', label: 'Beranda', icon: Home },
  { key: 'laporan', label: 'Laporan', icon: FileBarChart2 },
  { key: 'transaksi', label: 'Transaksi', icon: ReceiptText },
  { key: 'master', label: 'Master Data', icon: Database },
];

export const Layout: React.FC<LayoutProps> = ({
  user,
  activeNav,
  onSelectNav,
  onLogout,
  activePeriodLabel,
  children,
}) => {
  const [mobileOpen, setMobileOpen] = React.useState(false);
  const roleKey = String(user.role || '').toUpperCase();
  const roleLabel = ROLE_LABELS[roleKey] || roleKey;

  return (
    <div className="min-h-screen flex bg-[#F3F6FA] text-slate-800">
      {/* Mobile overlay */}
      {mobileOpen && (
        <div
          className="fixed inset-0 z-30 bg-black/40 lg:hidden no-print"
          onClick={() => setMobileOpen(false)}
        />
      )}

      {/* Sidebar */}
      <aside
        className={`no-print fixed inset-y-0 left-0 z-40 w-64 flex flex-col justify-between bg-gradient-to-b from-[#0A3678] via-[#0B3D89] to-[#0D47A1] text-white shadow-xl transition-transform duration-200 lg:static lg:translate-x-0 ${
          mobileOpen ? 'translate-x-0' : '-translate-x-full'
        }`}
      >
        <div className="relative z-10">
          {/* Brand */}
          <div className="flex items-center gap-3 px-5 pt-6 pb-5 border-b border-white/15">
            <img
              src="/images/pemkab_toraja_emblem.png"
              alt="Lambang Pemkab Tana Toraja"
              className="h-11 w-11 object-contain drop-shadow"
            />
            <div className="min-w-0">
              <div className="text-base font-bold tracking-tight leading-tight text-white">
                Smart Katongkonan
              </div>
              <div className="text-[11px] text-blue-200 font-medium truncate">
                Kabupaten Tana Toraja
              </div>
            </div>
            <button
              type="button"
              onClick={() => setMobileOpen(false)}
              className="ml-auto lg:hidden text-blue-100 hover:text-white"
              aria-label="Tutup Menu"
            >
              <X className="h-5 w-5" />
            </button>
          </div>

          {/* Menu */}
          <nav className="mt-5 px-3 space-y-1.5">
            {NAV_ITEMS.map(({ key, label, icon: Icon }) => {
              const isActive = activeNav === key;
              return (
                <button
                  key={key}
                  type="button"
                  onClick={() => {
                    onSelectNav(key);
                    setMobileOpen(false);
                  }}
                  className={`w-full flex items-center gap-3 px-3.5 py-2.5 rounded-xl text-sm font-medium transition-all ${
                    isActive
                      ? 'bg-white text-[#0A3678] shadow-md font-semibold'
                      : 'text-blue-100 hover:bg-white/10 hover:text-white'
                  }`}
                >
                  <Icon className={`h-4.5 w-4.5 ${isActive ? 'text-[#0A3678]' : 'text-blue-200'}`} />
                  <span>{label}</span>
                </button>
              );
            })}

            <div className="pt-3 mt-3 border-t border-white/15">
              <button
                type="button"
                onClick={onLogout}
                className="w-full flex items-center gap-3 px-3.5 py-2.5 rounded-xl text-sm font-medium text-red-200 hover:bg-red-500/20 hover:text-white transition-all"
              >
                <LogOut className="h-4.5 w-4.5" />
                <span>Keluar</span>
              </button>
            </div>
          </nav>
        </div>

        {/* Bottom Role Badge & Tongkonan Accent */}
        <div className="relative overflow-hidden px-4 pb-5 pt-16">
          <img
            src="/images/tongkonan_hero.png"
            alt=""
            aria-hidden="true"
            className="pointer-events-none select-none absolute -bottom-3 -left-4 w-56 opacity-20 mix-blend-luminosity"
          />
          <div className="relative z-10 rounded-xl bg-white/10 backdrop-blur-sm border border-white/15 p-3">
            <div className="flex items-center gap-1.5 text-[10px] font-semibold uppercase tracking-wider text-amber-300">
              <Eye className="h-3.5 w-3.5" />
              <span>Mode Lihat &amp; Cetak Data</span>
            </div>
            <div className="mt-1.5 text-xs font-bold text-white truncate">
              {user.name || user.email}
            </div>
            <div className="mt-1 inline-flex items-center rounded-md bg-blue-950/60 px-2 py-0.5 text-[10px] font-semibold text-blue-100 border border-white/10">
              {roleKey} • {roleLabel}
            </div>
          </div>
        </div>
      </aside>

      {/* Main Content */}
      <div className="flex-1 flex flex-col min-w-0">
        {/* Top Header */}
        <header className="no-print relative overflow-hidden bg-white border-b border-slate-200 shadow-xs">
          <div className="relative z-10 flex items-center justify-between px-4 sm:px-6 lg:px-8 py-3.5 min-h-[84px]">
            <div className="flex items-center gap-3 min-w-0">
              <button
                type="button"
                onClick={() => setMobileOpen(true)}
                className="lg:hidden p-2 rounded-lg text-slate-600 hover:bg-slate-100"
                aria-label="Buka Menu"
              >
                <Menu className="h-5 w-5" />
              </button>
              <div className="min-w-0">
                <div className="text-xs sm:text-sm font-extrabold tracking-wide text-slate-800 uppercase">
                  PEMERINTAH KABUPATEN TANA TORAJA
                </div>
                <div className="text-xs sm:text-sm font-bold text-[#0A3678] uppercase mt-0.5">
                  DINAS PENDAPATAN DAERAH KABUPATEN TANA TORAJA
                </div>
                <div className="text-xs sm:text-sm italic font-semibold text-amber-700 mt-0.5">
                  Smart Katongkonan
                </div>
              </div>
            </div>

            {/* Right Tongkonan Banner */}
            <div className="hidden md:block absolute right-0 top-0 bottom-0 w-72 lg:w-96 pointer-events-none">
              <img
                src="/images/tongkonan_hero.png"
                alt="Tongkonan Tana Toraja"
                className="h-full w-full object-cover object-center tongkonan-header-mask opacity-90"
              />
            </div>
          </div>
        </header>

        {/* Print-only Header */}
        <div className="print-only mb-4 pb-3 border-b-2 border-[#0A3678]">
          <div className="flex items-center gap-3">
            <img
              src="/images/pemkab_toraja_emblem.png"
              alt="Pemkab Tana Toraja"
              className="h-12 w-12 object-contain"
            />
            <div>
              <div className="text-sm font-bold text-slate-900">
                PEMERINTAH KABUPATEN TANA TORAJA
              </div>
              <div className="text-xs font-bold text-[#0A3678]">
                DINAS PENDAPATAN DAERAH KABUPATEN TANA TORAJA
              </div>
              <div className="text-xs italic text-slate-600">
                Smart Katongkonan — Laporan Pajak Adat • Periode: {activePeriodLabel}
              </div>
            </div>
          </div>
        </div>

        {/* Page Body */}
        <main className="flex-1 p-4 sm:p-6 lg:p-7 print-container">{children}</main>

        {/* Bottom Status Bar */}
        <footer className="no-print bg-white border-t border-slate-200 px-4 sm:px-6 lg:px-8 py-2.5 text-xs text-slate-600 flex flex-wrap items-center justify-between gap-2">
          <div className="flex items-center gap-2 font-medium text-slate-700">
            <span className="inline-block h-2 w-2 rounded-full bg-emerald-500" />
            <span>Kabupaten Tana Toraja, Sulawesi Selatan</span>
          </div>
          <div className="font-semibold text-[#0A3678]">
            Periode Aktif: {activePeriodLabel}
          </div>
          <div className="italic text-slate-500">
            &ldquo;Pajak Daerah, Untuk Pembangunan Tana Toraja&rdquo;
          </div>
        </footer>
      </div>
    </div>
  );
};
