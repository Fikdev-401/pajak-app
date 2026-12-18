import React, { useState } from 'react';
import { Lock, Mail, AlertCircle, ShieldCheck } from 'lucide-react';
import { loginApi } from '../services/api';
import type { User } from '../types';

interface LoginPageProps {
  onLoginSuccess: (user: User) => void;
}

export const LoginPage: React.FC<LoginPageProps> = ({ onLoginSuccess }) => {
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setLoading(true);
    try {
      const { user } = await loginApi(email.trim(), password);
      onLoginSuccess(user);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal masuk. Periksa kembali kredensial Anda.');
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen flex flex-col justify-center items-center bg-gradient-to-br from-[#072759] via-[#0A3678] to-[#0D47A1] p-4 relative overflow-hidden">
      {/* Subtle Tongkonan background */}
      <img
        src="/images/tongkonan_hero.png"
        alt=""
        aria-hidden="true"
        className="pointer-events-none select-none absolute bottom-0 right-0 w-[480px] max-w-full opacity-15 mix-blend-luminosity"
      />

      <div className="relative z-10 w-full max-w-md bg-white rounded-2xl shadow-2xl border border-slate-100 overflow-hidden">
        {/* Top Official Banner */}
        <div className="bg-gradient-to-r from-[#0A3678] to-[#0D47A1] px-6 py-6 text-center text-white">
          <img
            src="/images/pemkab_toraja_emblem.png"
            alt="Lambang Pemerintah Kabupaten Tana Toraja"
            className="mx-auto h-16 w-16 object-contain drop-shadow-md"
          />
          <h1 className="mt-3 text-lg font-extrabold tracking-wide uppercase">
            PEMERINTAH KABUPATEN TANA TORAJA
          </h1>
          <p className="text-xs font-semibold text-blue-100 mt-0.5 uppercase">
            Dinas Pendapatan Daerah Kabupaten Tana Toraja
          </p>
          <div className="mt-2 inline-flex items-center gap-1.5 rounded-full bg-white/15 px-3 py-1 text-xs font-medium italic text-amber-200">
            <span>Smart Katongkonan — Web Report</span>
          </div>
        </div>

        {/* Form */}
        <form onSubmit={handleSubmit} className="p-6 sm:p-7 space-y-5">
          <div className="text-center">
            <h2 className="text-base font-bold text-slate-800">Masuk ke Portal Laporan</h2>
            <p className="text-xs text-slate-500 mt-1">
              Gunakan akun resmi pejabat / admin BAPENDA yang terdaftar
            </p>
          </div>

          {error && (
            <div className="flex items-start gap-2.5 rounded-xl bg-red-50 border border-red-200 p-3 text-xs text-red-700">
              <AlertCircle className="h-4 w-4 shrink-0 mt-0.5 text-red-600" />
              <span>{error}</span>
            </div>
          )}

          <div className="space-y-4">
            <div>
              <label htmlFor="email" className="block text-xs font-semibold text-slate-700 mb-1.5">
                Email Resmi
              </label>
              <div className="relative">
                <Mail className="h-4 w-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
                <input
                  id="email"
                  type="email"
                  required
                  autoComplete="email"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  placeholder="nama@tanatorajakab.go.id"
                  className="w-full rounded-xl border border-slate-300 bg-slate-50 pl-10 pr-3.5 py-2.5 text-sm text-slate-800 focus:bg-white focus:border-[#0D47A1] focus:outline-none focus:ring-2 focus:ring-[#0D47A1]/20"
                />
              </div>
            </div>

            <div>
              <label htmlFor="password" className="block text-xs font-semibold text-slate-700 mb-1.5">
                Kata Sandi
              </label>
              <div className="relative">
                <Lock className="h-4 w-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
                <input
                  id="password"
                  type="password"
                  required
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder="Masukkan kata sandi"
                  className="w-full rounded-xl border border-slate-300 bg-slate-50 pl-10 pr-3.5 py-2.5 text-sm text-slate-800 focus:bg-white focus:border-[#0D47A1] focus:outline-none focus:ring-2 focus:ring-[#0D47A1]/20"
                />
              </div>
            </div>
          </div>

          <button
            type="submit"
            disabled={loading}
            className="w-full rounded-xl bg-[#0A3678] hover:bg-[#0D47A1] disabled:opacity-60 text-white font-semibold py-2.5 text-sm shadow-md transition-colors cursor-pointer"
          >
            {loading ? 'Memverifikasi...' : 'Masuk'}
          </button>

          <div className="flex items-center justify-center gap-1.5 text-[11px] text-slate-400 pt-1">
            <ShieldCheck className="h-3.5 w-3.5 text-emerald-600" />
            <span>Akses khusus Pimpinan Daerah, BKAD, Sekda &amp; Admin BAPENDA</span>
          </div>
        </form>
      </div>

      <p className="relative z-10 mt-5 text-xs text-blue-200/80 text-center">
        &ldquo;Pajak Daerah, Untuk Pembangunan Tana Toraja&rdquo;
      </p>
    </div>
  );
};
