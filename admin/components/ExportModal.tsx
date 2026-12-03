"use client";

import { useState } from "react";
import { Download, FileText, FileSpreadsheet, X, Loader2, AlertTriangle } from "lucide-react";
import {
    fetchSubmissionsExportData,
    fetchAuditLogsExportData,
    downloadCSV,
    exportToPDF,
} from "@/lib/api";

type DataSource = "submissions" | "audit-logs";
type ExportFormat = "csv" | "pdf";

interface ExportModalProps {
    onClose: () => void;
}

const DATA_SOURCES: { value: DataSource; label: string; description: string }[] = [
    { value: "submissions", label: "Submissions / Posts", description: "All plant submission records with status, type, and review info" },
    { value: "audit-logs", label: "Audit Logs", description: "All admin actions with actor, target, and timestamp" },
];

export default function ExportModal({ onClose }: ExportModalProps) {
    const [source, setSource] = useState<DataSource>("submissions");
    const [format, setFormat] = useState<ExportFormat>("csv");
    const [startDate, setStartDate] = useState("");
    const [endDate, setEndDate] = useState("");
    const [loading, setLoading] = useState(false);
    const [error, setError] = useState("");
    const [previewRows, setPreviewRows] = useState<Record<string, unknown>[] | null>(null);

    async function handleExport() {
        setError("");
        setLoading(true);
        try {
            if (format === "pdf") {
                const filename = `planttoxifind-report-${new Date().toISOString().slice(0, 10)}.pdf`;
                await exportToPDF(filename);
                setLoading(false);
                return;
            }

            // CSV export
            let data: Record<string, unknown>[] = [];
            let filename = "";

            if (source === "submissions") {
                const result = await fetchSubmissionsExportData(startDate || undefined, endDate || undefined);
                data = result.submissions ?? [];
                filename = `planttoxifind-submissions-${new Date().toISOString().slice(0, 10)}.csv`;
            } else {
                const result = await fetchAuditLogsExportData(startDate || undefined, endDate || undefined);
                data = result.logs ?? [];
                filename = `planttoxifind-audit-logs-${new Date().toISOString().slice(0, 10)}.csv`;
            }

            if (!data.length) {
                setError("No data found for the selected filters.");
                setLoading(false);
                return;
            }

            downloadCSV(data, filename);
        } catch {
            setError("Export failed. Please try again.");
        } finally {
            setLoading(false);
        }
    }

    async function handlePreview() {
        setError("");
        setLoading(true);
        try {
            let data: Record<string, unknown>[] = [];
            if (source === "submissions") {
                const result = await fetchSubmissionsExportData(startDate || undefined, endDate || undefined);
                data = result.submissions ?? [];
            } else {
                const result = await fetchAuditLogsExportData(startDate || undefined, endDate || undefined);
                data = result.logs ?? [];
            }
            setPreviewRows(data.slice(0, 5));
        } catch {
            setError("Preview failed.");
        } finally {
            setLoading(false);
        }
    }

    const previewHeaders = previewRows?.length ? Object.keys(previewRows[0]) : [];

    return (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 backdrop-blur-sm p-4">
            <div className="bg-white rounded-2xl shadow-2xl w-full max-w-2xl max-h-[90vh] overflow-y-auto">
                {/* Header */}
                <div className="flex items-center justify-between px-6 py-4 border-b border-line">
                    <div className="flex items-center gap-3">
                        <Download className="w-4 h-4 text-primary" />
                        <div>
                            <h2 className="font-display font-bold text-gray-800 text-lg">Export Data</h2>
                            <p className="text-xs text-gray-400">Download records for reporting and analysis</p>
                        </div>
                    </div>
                    <button onClick={onClose} className="text-gray-400 hover:text-gray-600 transition-colors">
                        <X className="w-5 h-5" />
                    </button>
                </div>

                <div className="p-6 space-y-6">
                    {/* Format selector */}
                    <div>
                        <p className="text-xs font-bold text-gray-500 uppercase tracking-widest mb-3">Export Format</p>
                        <div className="grid grid-cols-2 gap-3">
                            {[
                                { value: "csv" as ExportFormat, icon: FileSpreadsheet, label: "CSV", desc: "Spreadsheet (Excel, Sheets)" },
                                { value: "pdf" as ExportFormat, icon: FileText, label: "PDF", desc: "Formatted report document" },
                            ].map(({ value, icon: Icon, label, desc }) => (
                                <button
                                    key={value}
                                    onClick={() => setFormat(value)}
                                    className={`flex items-center gap-3 p-4 rounded-xl border-2 text-left transition-all ${
                                        format === value
                                            ? "border-primary bg-primary/5"
                                            : "border-line hover:border-gray-300"
                                    }`}
                                >
                                    <Icon className={`w-5 h-5 ${format === value ? "text-primary" : "text-gray-400"}`} />
                                    <div>
                                        <p className={`font-bold text-sm ${format === value ? "text-primary" : "text-gray-700"}`}>{label}</p>
                                        <p className="text-xs text-gray-400">{desc}</p>
                                    </div>
                                </button>
                            ))}
                        </div>
                    </div>

                    {/* Data source — only for CSV */}
                    {format === "csv" && (
                        <div>
                            <p className="text-xs font-bold text-gray-500 uppercase tracking-widest mb-3">Data Source</p>
                            <div className="space-y-2">
                                {DATA_SOURCES.map(({ value, label, description }) => (
                                    <button
                                        key={value}
                                        onClick={() => { setSource(value); setPreviewRows(null); }}
                                        className={`w-full flex items-start gap-3 p-4 rounded-xl border-2 text-left transition-all ${
                                            source === value
                                                ? "border-primary bg-primary/5"
                                                : "border-line hover:border-gray-300"
                                        }`}
                                    >
                                        <div className={`w-4 h-4 mt-0.5 rounded-full border-2 flex-shrink-0 ${
                                            source === value ? "border-primary bg-primary" : "border-gray-300"
                                        }`} />
                                        <div>
                                            <p className={`font-semibold text-sm ${source === value ? "text-primary" : "text-gray-700"}`}>{label}</p>
                                            <p className="text-xs text-gray-400 mt-0.5">{description}</p>
                                        </div>
                                    </button>
                                ))}
                            </div>
                        </div>
                    )}

                    {/* Date range — only for CSV */}
                    {format === "csv" && (
                        <div>
                            <p className="text-xs font-bold text-gray-500 uppercase tracking-widest mb-3">Date Range <span className="font-normal normal-case text-gray-400">(optional — leave blank for all)</span></p>
                            <div className="grid grid-cols-2 gap-3">
                                <div>
                                    <label className="text-xs text-gray-500 mb-1 block">From</label>
                                    <input
                                        type="date"
                                        value={startDate}
                                        onChange={e => setStartDate(e.target.value)}
                                        className="w-full border border-line rounded-lg px-3 py-2 text-sm focus:outline-none focus:border-primary"
                                    />
                                </div>
                                <div>
                                    <label className="text-xs text-gray-500 mb-1 block">To</label>
                                    <input
                                        type="date"
                                        value={endDate}
                                        onChange={e => setEndDate(e.target.value)}
                                        className="w-full border border-line rounded-lg px-3 py-2 text-sm focus:outline-none focus:border-primary"
                                    />
                                </div>
                            </div>
                        </div>
                    )}

                    {/* PDF note */}
                    {format === "pdf" && (
                        <div className="flex items-start gap-3 p-4 bg-blue-50 border border-blue-200 rounded-xl">
                            <AlertTriangle className="w-4 h-4 text-blue-600 flex-shrink-0 mt-0.5" />
                            <p className="text-sm text-blue-700">
                                The PDF will capture the current dashboard view as a formatted report. Make sure the dashboard is fully loaded before exporting.
                            </p>
                        </div>
                    )}

                    {/* Error */}
                    {error && (
                        <div className="flex items-center gap-2 p-3 bg-red-50 border border-red-200 rounded-lg">
                            <AlertTriangle className="w-4 h-4 text-red-500 flex-shrink-0" />
                            <p className="text-sm text-red-600">{error}</p>
                        </div>
                    )}

                    {/* Preview table */}
                    {previewRows && previewRows.length > 0 && (
                        <div>
                            <p className="text-xs font-bold text-gray-500 uppercase tracking-widest mb-2">Preview (first 5 rows)</p>
                            <div className="overflow-x-auto rounded-lg border border-line">
                                <table className="text-xs w-full">
                                    <thead className="bg-gray-50">
                                        <tr>
                                            {previewHeaders.map(h => (
                                                <th key={h} className="px-3 py-2 text-left font-semibold text-gray-500 whitespace-nowrap">{h}</th>
                                            ))}
                                        </tr>
                                    </thead>
                                    <tbody>
                                        {previewRows.map((row, i) => (
                                            <tr key={i} className="border-t border-line">
                                                {previewHeaders.map(h => (
                                                    <td key={h} className="px-3 py-2 text-gray-600 max-w-[120px] truncate">{String(row[h] ?? "—")}</td>
                                                ))}
                                            </tr>
                                        ))}
                                    </tbody>
                                </table>
                            </div>
                        </div>
                    )}

                    {/* Actions */}
                    <div className="flex gap-3 pt-2">
                        {format === "csv" && (
                            <button
                                onClick={handlePreview}
                                disabled={loading}
                                className="px-4 py-2.5 text-sm font-semibold text-gray-600 bg-gray-100 rounded-xl hover:bg-gray-200 transition-colors disabled:opacity-50"
                            >
                                Preview
                            </button>
                        )}
                        <button
                            onClick={handleExport}
                            disabled={loading}
                            className="flex-1 flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-bold text-white bg-primary rounded-xl hover:bg-primary/90 transition-colors disabled:opacity-50"
                        >
                            {loading ? (
                                <><Loader2 className="w-4 h-4 animate-spin" /> Exporting...</>
                            ) : (
                                <><Download className="w-4 h-4" /> Export {format.toUpperCase()}</>
                            )}
                        </button>
                    </div>
                </div>
            </div>
        </div>
    );
}
