"use client";

import { usePathname } from 'next/navigation';
import { Sidebar } from '../components/sidebar';
import { useAuth } from '@/contexts/AuthContext';

export default function AuthLayoutWrapper({ children }: { children: React.ReactNode }) {
    const pathname = usePathname();
    const { user, loading, isAdmin } = useAuth();
    const isLoginPage = pathname === '/login';

    if (isLoginPage) {
        return <>{children}</>;
    }

    if (loading || !user || !isAdmin) {
        return <>{children}</>;
    }

    return (
        <div className="flex min-h-screen bg-background-light">
            <Sidebar />
            <main className="flex-1 ml-72 overflow-y-auto h-screen">
                {children}
            </main>
        </div>
    );
}
