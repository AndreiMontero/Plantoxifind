"use client";

import { useEffect, useState } from "react";
import { CheckCircle, AlertTriangle, X, Info } from "lucide-react";

export type ToastType = "success" | "error" | "info";

export interface ToastMessage {
    id: number;
    type: ToastType;
    message: string;
}

let _addToast: ((type: ToastType, message: string) => void) | null = null;

export function toast(type: ToastType, message: string) {
    _addToast?.(type, message);
}
export const toastSuccess = (msg: string) => toast("success", msg);
export const toastError = (msg: string) => toast("error", msg);
export const toastInfo = (msg: string) => toast("info", msg);

export default function ToastContainer() {
    const [toasts, setToasts] = useState<ToastMessage[]>([]);

    useEffect(() => {
        _addToast = (type, message) => {
            const id = Date.now();
            setToasts(prev => [...prev, { id, type, message }]);
            setTimeout(() => setToasts(prev => prev.filter(t => t.id !== id)), 4000);
        };
        return () => { _addToast = null; };
    }, []);

    if (!toasts.length) return null;

    return (
        <div className="fixed bottom-6 right-6 z-[100] flex flex-col gap-2 pointer-events-none">
            {toasts.map(t => (
                <div
                    key={t.id}
                    className={`flex items-center gap-3 px-4 py-3 rounded-xl shadow-lg border text-sm font-semibold pointer-events-auto max-w-sm animate-slide-up ${
                        t.type === "success" ? "bg-white border-green-200 text-green-700" :
                        t.type === "error"   ? "bg-white border-red-200 text-red-600" :
                                               "bg-white border-blue-200 text-blue-700"
                    }`}
                >
                    {t.type === "success" && <CheckCircle className="w-4 h-4 flex-shrink-0 text-green-500" />}
                    {t.type === "error"   && <AlertTriangle className="w-4 h-4 flex-shrink-0 text-red-500" />}
                    {t.type === "info"    && <Info className="w-4 h-4 flex-shrink-0 text-blue-500" />}
                    <span>{t.message}</span>
                    <button
                        onClick={() => setToasts(prev => prev.filter(x => x.id !== t.id))}
                        className="ml-auto text-gray-400 hover:text-gray-600"
                    >
                        <X className="w-3.5 h-3.5" />
                    </button>
                </div>
            ))}
        </div>
    );
}
