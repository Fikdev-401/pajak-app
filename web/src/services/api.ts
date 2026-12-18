import { ALLOWED_WEB_ROLES } from '../constants/wilayah';
import type {
  PestaItem,
  RekapKecamatanResponse,
  RekapPenyetorResponse,
  TarifPajak,
  TransaksiItem,
  User,
} from '../types';

const TOKEN_KEY = 'smart_katongkonan_token';
const USER_KEY = 'smart_katongkonan_user';

const API_BASE = (import.meta.env.VITE_API_BASE_URL || '').replace(/\/+$/, '');

function buildUrl(path: string): string {
  const normalized = path.startsWith('/') ? path : `/${path}`;
  return `${API_BASE}${normalized}`;
}

export function getStoredToken(): string | null {
  return localStorage.getItem(TOKEN_KEY);
}

export function setStoredAuth(token: string, user: User): void {
  localStorage.setItem(TOKEN_KEY, token);
  localStorage.setItem(USER_KEY, JSON.stringify(user));
}

export function getStoredUser(): User | null {
  try {
    const raw = localStorage.getItem(USER_KEY);
    return raw ? (JSON.parse(raw) as User) : null;
  } catch {
    return null;
  }
}

export function clearStoredAuth(): void {
  localStorage.removeItem(TOKEN_KEY);
  localStorage.removeItem(USER_KEY);
}

async function apiFetch<T>(path: string, init: RequestInit = {}): Promise<T> {
  const token = getStoredToken();
  const headers = new Headers(init.headers || {});
  if (!headers.has('Content-Type') && init.body) {
    headers.set('Content-Type', 'application/json');
  }
  if (token) {
    headers.set('Authorization', `Bearer ${token}`);
  }

  const res = await fetch(buildUrl(path), { ...init, headers });
  const json = await res.json().catch(() => ({}));

  if (!res.ok) {
    const msg = json?.message || `Permintaan gagal (${res.status})`;
    const err = new Error(msg) as Error & { status?: number };
    err.status = res.status;
    throw err;
  }

  return json as T;
}

export async function loginApi(email: string, password: string): Promise<{ token: string; user: User }> {
  const res = await apiFetch<{
    status: boolean;
    message?: string;
    token?: string;
    data?: User & { token?: string; user?: User };
  }>('/api/auth/login', {
    method: 'POST',
    body: JSON.stringify({ email, password }),
  });

  const token = res.token || res.data?.token;
  const user: User | undefined = res.data?.user || (res.data as User | undefined);

  if (!token || !user) {
    throw new Error('Respons login tidak valid dari server.');
  }

  const role = String(user.role || '').toUpperCase();
  if (!ALLOWED_WEB_ROLES.has(role)) {
    throw new Error(
      `Akses ditolak. Akun dengan role "${role || 'USER'}" tidak memiliki izin akses Web Report.`,
    );
  }

  setStoredAuth(token, user);
  return { token, user };
}

export async function verifySessionApi(): Promise<User> {
  try {
    const res = await apiFetch<{ status: boolean; data: User }>('/api/auth/me');
    if (res?.data) {
      const role = String(res.data.role || '').toUpperCase();
      if (!ALLOWED_WEB_ROLES.has(role)) {
        throw new Error('Role tidak diizinkan.');
      }
      return res.data;
    }
  } catch (err) {
    const status = (err as { status?: number })?.status;
    if (status && status !== 404) throw err;
  }

  const profileRes = await apiFetch<{ status: boolean; data: User }>('/api/users/profile');
  if (!profileRes?.data) {
    throw new Error('Sesi pengguna tidak valid.');
  }
  const role = String(profileRes.data.role || '').toUpperCase();
  if (!ALLOWED_WEB_ROLES.has(role)) {
    throw new Error('Role tidak diizinkan.');
  }
  return profileRes.data;
}

export async function fetchRekapKecamatan(params: {
  dari: string;
  sampai: string;
  kecamatan?: string;
}): Promise<RekapKecamatanResponse> {
  const qs = new URLSearchParams({
    dari: params.dari,
    sampai: params.sampai,
    tz: '480',
  });
  if (params.kecamatan) qs.set('kecamatan', params.kecamatan);
  const res = await apiFetch<{ status: boolean; data: RekapKecamatanResponse }>(
    `/api/laporan/rekap/kecamatan?${qs.toString()}`,
  );
  return res.data;
}

export async function fetchRekapPenyetor(params: {
  dari: string;
  sampai: string;
  kecamatan?: string;
}): Promise<RekapPenyetorResponse> {
  const qs = new URLSearchParams({
    dari: params.dari,
    sampai: params.sampai,
    tz: '480',
  });
  if (params.kecamatan) qs.set('kecamatan', params.kecamatan);
  const res = await apiFetch<{ status: boolean; data: RekapPenyetorResponse }>(
    `/api/laporan/rekap/penyetor?${qs.toString()}`,
  );
  return res.data;
}

export async function fetchTransaksiList(params?: {
  status?: string;
  search?: string;
}): Promise<TransaksiItem[]> {
  const qs = new URLSearchParams();
  if (params?.status) qs.set('status', params.status);
  if (params?.search) qs.set('search', params.search);
  const suffix = qs.toString() ? `?${qs.toString()}` : '';
  const res = await apiFetch<{ status: boolean; data: TransaksiItem[] }>(`/api/transaksi${suffix}`);
  return Array.isArray(res.data) ? res.data : [];
}

export async function fetchPestaList(): Promise<PestaItem[]> {
  const res = await apiFetch<{ status: boolean; data: PestaItem[] }>('/api/pesta');
  return Array.isArray(res.data) ? res.data : [];
}

export async function fetchTarifList(): Promise<TarifPajak[]> {
  const res = await apiFetch<{ status: boolean; data: TarifPajak[] }>('/api/tarif');
  return Array.isArray(res.data) ? res.data : [];
}
