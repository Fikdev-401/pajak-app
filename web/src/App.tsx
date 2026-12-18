import React, { useEffect, useState } from 'react';
import { Layout, type NavKey } from './components/Layout';
import { getMonthRange } from './constants/wilayah';
import { BerandaPage } from './pages/BerandaPage';
import { LaporanPage } from './pages/LaporanPage';
import { LoginPage } from './pages/LoginPage';
import { MasterDataPage } from './pages/MasterDataPage';
import { TransaksiPage } from './pages/TransaksiPage';
import {
  clearStoredAuth,
  getStoredToken,
  getStoredUser,
  setStoredAuth,
  verifySessionApi,
} from './services/api';
import type { User } from './types';

export function App() {
  const now = new Date();
  const [user, setUser] = useState<User | null>(() => getStoredUser());
  const [checkingAuth, setCheckingAuth] = useState<boolean>(() => Boolean(getStoredToken()));
  const [activeNav, setActiveNav] = useState<NavKey>('laporan');
  const [bulan, setBulan] = useState<number>(now.getMonth() + 1);
  const [tahun, setTahun] = useState<number>(now.getFullYear());

  useEffect(() => {
    const token = getStoredToken();
    if (!token) {
      setCheckingAuth(false);
      return;
    }

    verifySessionApi()
      .then((verifiedUser) => {
        setUser(verifiedUser);
        setStoredAuth(token, verifiedUser);
      })
      .catch(() => {
        clearStoredAuth();
        setUser(null);
      })
      .finally(() => {
        setCheckingAuth(false);
      });
  }, []);

  const handleLogout = () => {
    clearStoredAuth();
    setUser(null);
    setActiveNav('laporan');
  };

  if (checkingAuth) {
    return (
      <div className="min-h-screen flex flex-col items-center justify-center bg-[#0A3678] text-white gap-3">
        <img
          src="/images/pemkab_toraja_emblem.png"
          alt="Pemkab Tana Toraja"
          className="h-14 w-14 object-contain animate-pulse"
        />
        <div className="text-sm font-semibold tracking-wide">
          Memverifikasi sesi Smart Katongkonan...
        </div>
      </div>
    );
  }

  if (!user) {
    return (
      <LoginPage
        onLoginSuccess={(loggedInUser) => {
          setUser(loggedInUser);
          setActiveNav('laporan');
        }}
      />
    );
  }

  const periodeLabel = getMonthRange(bulan, tahun).label;

  return (
    <Layout
      user={user}
      activeNav={activeNav}
      onSelectNav={setActiveNav}
      onLogout={handleLogout}
      activePeriodLabel={periodeLabel}
    >
      {activeNav === 'beranda' && (
        <BerandaPage
          user={user}
          bulan={bulan}
          tahun={tahun}
          onNavigate={setActiveNav}
        />
      )}
      {activeNav === 'laporan' && (
        <LaporanPage
          bulan={bulan}
          tahun={tahun}
          onChangePeriode={(b, t) => {
            setBulan(b);
            setTahun(t);
          }}
        />
      )}
      {activeNav === 'transaksi' && <TransaksiPage />}
      {activeNav === 'master' && <MasterDataPage />}
    </Layout>
  );
}

export default App;
