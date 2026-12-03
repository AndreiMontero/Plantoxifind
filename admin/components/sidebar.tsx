"use client";

import Image from "next/image";
import Link from "next/link";
import { usePathname } from "next/navigation";
import {
    LayoutDashboard,
    Users,
    ShieldCheck,
    Gavel,
    Database,
    Settings,
    LogOut,
    Flower,
    BarChart3,
    ShieldAlert,
} from "lucide-react";
import { useAuth } from "@/contexts/AuthContext";

const navigation = [
    { name: "Dashboard", href: "/", icon: LayoutDashboard },
    { name: "Analytics", href: "/analytics", icon: BarChart3 },
    { name: "User Management", href: "/users", icon: Users },
    { name: "Expert Verification", href: "/verifications", icon: ShieldCheck },
    { name: "Reports", href: "/reports", icon: Gavel },
    { name: "Plant Database", href: "/plants", icon: Flower },
    { name: "New Dataset", href: "/training", icon: Database },
    { name: "Audit Logs", href: "/logs", icon: ShieldAlert },
    { name: "Settings", href: "/settings", icon: Settings },
];

export function Sidebar() {
    const pathname = usePathname();
    const { user, logout } = useAuth();

    return (
        <aside className="w-72 flex-shrink-0 bg-sidebar-light flex flex-col justify-between z-20 text-sage-100/70 h-screen fixed left-0 top-0">
            <div>
                {/* Brand */}
                <div className="px-8 pt-9 pb-7">
                    <div className="flex items-center gap-3">
                        <Image src="/logo.png" alt="PlanToxiFind" width={34} height={34} className="object-contain" />
                        <div>
                            <h1 className="font-display text-xl font-semibold leading-none text-white">PlanToxiFind</h1>
                            <p className="mt-1.5 text-[10px] uppercase tracking-[0.2em] text-sage-300/80">Botanical Admin</p>
                        </div>
                    </div>
                </div>

                {/* Navigation */}
                <nav className="px-4 space-y-0.5">
                    {navigation.map((item) => {
                        const isActive = pathname === item.href;
                        return (
                            <Link
                                key={item.name}
                                href={item.href}
                                className={`group flex items-center gap-3 px-4 py-2.5 text-[13px] rounded-full transition-colors duration-200 ${isActive
                                    ? "bg-sage-100 text-primary-dark font-medium"
                                    : "text-sage-100/70 hover:bg-white/5 hover:text-white"
                                    }`}
                            >
                                <item.icon className={`w-[18px] h-[18px] stroke-[1.6] ${isActive ? "text-primary" : "text-sage-300/70 group-hover:text-white"}`} />
                                <span>{item.name}</span>
                            </Link>
                        );
                    })}
                </nav>
            </div>

            {/* User & Logout */}
            <div className="px-6 py-6 border-t border-white/10">
                {user && (
                    <div className="mb-4">
                        <p className="text-xs text-white truncate" title={user.email}>{user.email}</p>
                        <span className="pill mt-2 bg-white/10 text-sage-200">Administrator</span>
                    </div>
                )}
                <button
                    onClick={logout}
                    className="flex items-center gap-2 text-xs text-sage-100/60 hover:text-white transition-colors"
                >
                    <LogOut className="w-4 h-4 stroke-[1.6]" />
                    Log out
                </button>
            </div>
        </aside>
    );
}
