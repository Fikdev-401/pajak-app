import React from 'react';
import { formatRupiah } from '../constants/wilayah';

interface DonutChartProps {
  rambuTukaNominal: number;
  rambuSoloNominal: number;
}

export const DonutChart: React.FC<DonutChartProps> = ({
  rambuTukaNominal,
  rambuSoloNominal,
}) => {
  const total = rambuTukaNominal + rambuSoloNominal;
  const pctTuka = total > 0 ? (rambuTukaNominal / total) * 100 : 50;
  const pctSolo = total > 0 ? (rambuSoloNominal / total) * 100 : 50;

  const radius = 52;
  const circumference = 2 * Math.PI * radius;
  const tukaDash = (pctTuka / 100) * circumference;
  const soloDash = (pctSolo / 100) * circumference;

  return (
    <div className="flex flex-col items-center">
      <div className="relative h-40 w-40">
        <svg viewBox="0 0 140 140" className="h-full w-full -rotate-90">
          <circle
            cx="70"
            cy="70"
            r={radius}
            fill="transparent"
            stroke="#E2E8F0"
            strokeWidth="20"
          />
          {total > 0 ? (
            <>
              <circle
                cx="70"
                cy="70"
                r={radius}
                fill="transparent"
                stroke="#0D47A1"
                strokeWidth="20"
                strokeDasharray={`${tukaDash} ${circumference}`}
                strokeDashoffset="0"
              />
              <circle
                cx="70"
                cy="70"
                r={radius}
                fill="transparent"
                stroke="#D97706"
                strokeWidth="20"
                strokeDasharray={`${soloDash} ${circumference}`}
                strokeDashoffset={-tukaDash}
              />
            </>
          ) : null}
        </svg>
        <div className="absolute inset-0 flex flex-col items-center justify-center text-center">
          <span className="text-[11px] font-medium text-slate-400">Komposisi</span>
          <span className="text-sm font-bold text-slate-800">
            {total > 0 ? '100%' : '0%'}
          </span>
        </div>
      </div>

      <div className="mt-4 w-full space-y-2.5 text-xs">
        <div className="flex items-center justify-between rounded-lg bg-slate-50 px-3 py-2">
          <div className="flex items-center gap-2">
            <span className="h-3 w-3 rounded-sm bg-[#0D47A1]" />
            <span className="font-semibold text-slate-700">Rambu Tuka</span>
          </div>
          <div className="text-right">
            <div className="font-bold text-slate-800 tabular-nums">
              {pctTuka.toFixed(1)}%
            </div>
            <div className="text-[11px] text-slate-500 tabular-nums">
              {formatRupiah(rambuTukaNominal)}
            </div>
          </div>
        </div>

        <div className="flex items-center justify-between rounded-lg bg-slate-50 px-3 py-2">
          <div className="flex items-center gap-2">
            <span className="h-3 w-3 rounded-sm bg-[#D97706]" />
            <span className="font-semibold text-slate-700">Rambu Solo&apos;</span>
          </div>
          <div className="text-right">
            <div className="font-bold text-slate-800 tabular-nums">
              {pctSolo.toFixed(1)}%
            </div>
            <div className="text-[11px] text-slate-500 tabular-nums">
              {formatRupiah(rambuSoloNominal)}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};
