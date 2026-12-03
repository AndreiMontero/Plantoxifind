"use client";

import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { Amplify } from 'aws-amplify';
import { signIn, signOut, getCurrentUser, fetchUserAttributes } from 'aws-amplify/auth';
import { usePathname, useRouter } from 'next/navigation';

interface User {
    username: string;
    email: string;
    role: string;
}

interface AuthContextType {
    user: User | null;
    loading: boolean;
    isAdmin: boolean;
    login: (email: string, password: string) => Promise<void>;
    logout: () => Promise<void>;
    refreshAuth: (options?: { silent?: boolean }) => Promise<User | null>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);
const SIGNED_OUT_MARKER_KEY = 'planttoxifind_admin_signed_out_at';

function hasSignedOutMarker() {
    return typeof window !== 'undefined' && Boolean(window.localStorage.getItem(SIGNED_OUT_MARKER_KEY));
}

export function AuthProvider({ children }: { children: React.ReactNode }) {
    const [user, setUser] = useState<User | null>(null);
    const [loading, setLoading] = useState(true);
    const [configured, setConfigured] = useState(false);
    const router = useRouter();
    const pathname = usePathname();

    // Configure Amplify on client-side only when Cognito env vars are present
    useEffect(() => {
        if (typeof window !== 'undefined' && !configured) {
            const userPoolId = process.env.NEXT_PUBLIC_USER_POOL_ID || '';
            const userPoolClientId = process.env.NEXT_PUBLIC_USER_POOL_CLIENT_ID || '';
            if (userPoolId && userPoolClientId) {
                Amplify.configure({
                    Auth: {
                        Cognito: {
                            userPoolId,
                            userPoolClientId,
                        }
                    }
                });
            }
            setConfigured(true);
        }
    }, [configured]);

    const checkAuth = useCallback(async (options?: { silent?: boolean }) => {
        const silent = options?.silent ?? false;
        if (!silent) {
            setLoading(true);
        }

        if (hasSignedOutMarker()) {
            setUser(null);
            if (!silent) {
                setLoading(false);
            }
            return null;
        }

        try {
            const currentUser = await getCurrentUser();
            const attributes = await fetchUserAttributes();

            const authenticatedUser = {
                username: currentUser.username,
                email: attributes.email || '',
                role: attributes['custom:role'] || 'User',
            };

            setUser(authenticatedUser);
            return authenticatedUser;
        } catch (error) {
            setUser(null);
            return null;
        } finally {
            if (!silent) {
                setLoading(false);
            }
        }
    }, []);

    // Check authentication status on mount and when app routes change.
    useEffect(() => {
        if (configured) {
            checkAuth();
        }
    }, [configured, pathname, checkAuth]);

    // Browser history can restore an old admin screen from the back-forward cache.
    // Re-check Cognito whenever the page is restored or focused.
    useEffect(() => {
        if (!configured || typeof window === 'undefined') return;

        const revalidate = () => {
            if (hasSignedOutMarker()) {
                setUser(null);
                setLoading(false);
                router.replace('/login');
                return;
            }

            void checkAuth({ silent: true });
        };

        const handlePageShow = (event: PageTransitionEvent) => {
            if (event.persisted) {
                revalidate();
            }
        };

        const handleVisibilityChange = () => {
            if (document.visibilityState === 'visible') {
                revalidate();
            }
        };

        window.addEventListener('pageshow', handlePageShow);
        window.addEventListener('focus', revalidate);
        document.addEventListener('visibilitychange', handleVisibilityChange);

        return () => {
            window.removeEventListener('pageshow', handlePageShow);
            window.removeEventListener('focus', revalidate);
            document.removeEventListener('visibilitychange', handleVisibilityChange);
        };
    }, [configured, checkAuth, router]);

    async function login(email: string, password: string) {
        try {
            window.localStorage.removeItem(SIGNED_OUT_MARKER_KEY);
            await signOut().catch(() => undefined);
            await signIn({ username: email, password });
            await checkAuth();
            router.replace('/');
        } catch (error: any) {
            throw new Error(error.message || 'Failed to sign in');
        }
    }

    async function logout() {
        setLoading(true);
        setUser(null);
        window.localStorage.setItem(SIGNED_OUT_MARKER_KEY, Date.now().toString());
        try {
            await signOut();
        } catch (error) {
            console.error('Logout error:', error);
        } finally {
            setLoading(false);
            router.replace('/login');
        }
    }

    const isAdmin = user?.role === 'Admin';

    return (
        <AuthContext.Provider value={{ user, loading, isAdmin, login, logout, refreshAuth: checkAuth }}>
            {children}
        </AuthContext.Provider>
    );
}

export function useAuth() {
    const context = useContext(AuthContext);
    if (context === undefined) {
        throw new Error('useAuth must be used within an AuthProvider');
    }
    return context;
}
