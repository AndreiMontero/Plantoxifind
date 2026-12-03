"use client";

import { useAuth } from '@/contexts/AuthContext';
import { useRouter } from 'next/navigation';
import { useEffect } from 'react';
import { Loader2, ShieldAlert } from 'lucide-react';

export default function ProtectedRoute({ children }: { children: React.ReactNode }) {
    const { user, loading, isAdmin, refreshAuth } = useAuth();
    const router = useRouter();

    useEffect(() => {
        if (!loading && !user) {
            router.replace('/login');
        }
    }, [user, loading, router]);

    useEffect(() => {
        const handlePageShow = async (event: PageTransitionEvent) => {
            if (!event.persisted) return;

            const authenticatedUser = await refreshAuth();
            if (!authenticatedUser || authenticatedUser.role !== 'Admin') {
                router.replace('/login');
            }
        };

        window.addEventListener('pageshow', handlePageShow);
        return () => window.removeEventListener('pageshow', handlePageShow);
    }, [refreshAuth, router]);

    // Show loading state
    if (loading) {
        return (
            <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-green-50 to-blue-50">
                <div className="text-center">
                    <Loader2 className="w-12 h-12 animate-spin text-green-600 mx-auto mb-4" />
                    <p className="text-gray-600 font-medium">Loading...</p>
                </div>
            </div>
        );
    }

    // Show access denied for non-admin users
    if (user && !isAdmin) {
        return (
            <div className="min-h-screen flex items-center justify-center bg-gradient-to-br from-red-50 to-orange-50 p-4">
                <div className="max-w-md w-full bg-white rounded-3xl shadow-2xl p-8 text-center">
                    <div className="w-20 h-20 bg-red-100 rounded-full flex items-center justify-center mx-auto mb-6">
                        <ShieldAlert className="w-10 h-10 text-red-600" />
                    </div>
                    <h1 className="text-2xl font-bold text-gray-900 mb-3">Access Denied</h1>
                    <p className="text-gray-600 mb-6">
                        You don't have permission to access the admin dashboard.
                        Only users with Admin role can access this area.
                    </p>
                    <p className="text-sm text-gray-500 mb-6">
                        Current role: <span className="font-semibold text-gray-700">{user.role}</span>
                    </p>
                    <button
                        onClick={() => router.replace('/login')}
                        className="px-6 py-3 bg-gray-800 text-white rounded-xl hover:bg-gray-900 font-medium transition-colors"
                    >
                        Back to Login
                    </button>
                </div>
            </div>
        );
    }

    // Render protected content for admin users
    if (user && isAdmin) {
        return <>{children}</>;
    }

    // Default: don't render anything (will redirect)
    return null;
}
