"use client";

import { useEffect, useState } from "react";
import { Trash2, Crown, BadgeCheck, User, Loader2, Search, UserMinus, Ban, ShieldOff, X, AlertTriangle } from "lucide-react";
import ProtectedRoute from "@/components/ProtectedRoute";
import { fetchUsers, updateUserRole, banUser, unbanUser, deleteUser } from "@/lib/api";
import { User as UserType } from "@/types/api";

export default function UsersPage() {
    const [users, setUsers] = useState<UserType[]>([]);
    const [loading, setLoading] = useState(true);
    const [searchTerm, setSearchTerm] = useState("");
    const [roleFilter, setRoleFilter] = useState<string>("");

    // Ban modal state
    const [banTarget, setBanTarget] = useState<UserType | null>(null);
    const [banDays, setBanDays] = useState(7);
    const [banReason, setBanReason] = useState("");
    const [banLoading, setBanLoading] = useState(false);

    useEffect(() => { loadUsers(); }, []);

    async function loadUsers() {
        setLoading(true);
        const data = await fetchUsers();
        setUsers(data);
        setLoading(false);
    }

    async function handleBanSubmit() {
        if (!banTarget) return;
        setBanLoading(true);
        const success = await banUser(banTarget.username, banDays, banReason || 'Violation of community guidelines');
        if (success) {
            await loadUsers();
            setBanTarget(null);
            setBanDays(7);
            setBanReason("");
        }
        setBanLoading(false);
    }

    async function handleUnban(user: UserType) {
        if (!confirm(`Remove ban from ${user.username}?`)) return;
        const success = await unbanUser(user.username);
        if (success) await loadUsers();
    }

    async function handleDowngradeToUser(user: UserType) {
        if (!confirm(`Remove Expert role from ${user.username}? They will become a regular user.`)) return;
        const success = await updateUserRole(user.username, 'User');
        if (success) await loadUsers();
    }

    async function handleDeleteUser(username: string) {
        if (!confirm(`Permanently delete ${username}? This cannot be undone.`)) return;
        const success = await deleteUser(username);
        if (success) setUsers(users.filter(u => u.username !== username));
    }

    function getRoleColor(role: string) {
        switch (role) {
            case 'Admin': return 'bg-accent-purple/10 text-accent-purple border-accent-purple/20';
            case 'Expert': return 'bg-accent-blue/10 text-accent-blue border-accent-blue/20';
            default: return 'bg-gray-100/50 text-gray-500 border-line/50';
        }
    }

    function getBanStatus(user: UserType) {
        if (!user.ban_expires) return null;
        const expires = new Date(user.ban_expires);
        const now = new Date();
        const daysLeft = Math.ceil((expires.getTime() - now.getTime()) / (1000 * 60 * 60 * 24));
        if (daysLeft <= 0) return { expired: true, daysLeft: 0, expires };
        return { expired: false, daysLeft, expires };
    }

    const adminCount = users.filter(u => u.role === 'Admin').length;
    const expertCount = users.filter(u => u.role === 'Expert').length;
    const userCount = users.filter(u => !u.role || u.role === 'User').length;

    const filteredUsers = users.filter(user => {
        const matchesSearch = user.username.toLowerCase().includes(searchTerm.toLowerCase()) ||
            user.email.toLowerCase().includes(searchTerm.toLowerCase());
        const matchesRole = !roleFilter || (roleFilter === 'User' ? (!user.role || user.role === 'User') : user.role === roleFilter);
        return matchesSearch && matchesRole;
    });

    return (
        <ProtectedRoute>
            <div className="p-8 space-y-8 animate-fade-in">
                {/* Header */}
                <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
                    <div>
                        <h1 className="text-3xl font-display font-bold uppercase tracking-tight text-primary">User Management</h1>
                        <p className="text-sm text-gray-500 mt-1">Manage user roles, bans, and access permissions.</p>
                    </div>
                    <div className="flex items-center gap-3">
                        <div className="relative">
                            <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
                            <input
                                type="text"
                                placeholder="Search users..."
                                value={searchTerm}
                                onChange={(e) => setSearchTerm(e.target.value)}
                                className="pl-9 pr-4 py-2 bg-white border border-line rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary transition-all w-64"
                            />
                        </div>
                    </div>
                </div>

                {/* Role Filter Cards */}
                <div className="grid grid-cols-4 gap-4 mb-6">
                    <button
                        onClick={() => setRoleFilter(roleFilter === '' ? '' : '')}
                        className={`bg-surface-light rounded-lg border p-4 text-left transition-colors ${
                            roleFilter === '' ? 'border-primary ring-1 ring-primary/20' : 'border-line hover:border-gray-300'
                        }`}
                    >
                        <div className="flex items-center justify-between">
                            <span className="text-xs font-bold text-gray-400 uppercase tracking-widest">All</span>
                            <User className="w-4 h-4 text-gray-400" />
                        </div>
                        <p className="text-2xl font-bold text-gray-700 mt-1 font-display">{users.length}</p>
                    </button>
                    <button
                        onClick={() => setRoleFilter(roleFilter === 'Admin' ? '' : 'Admin')}
                        className={`bg-surface-light rounded-lg border p-4 text-left transition-colors ${
                            roleFilter === 'Admin' ? 'border-purple-400 ring-1 ring-purple-200' : 'border-line hover:border-gray-300'
                        }`}
                    >
                        <div className="flex items-center justify-between">
                            <span className="text-xs font-bold text-gray-400 uppercase tracking-widest">Admin</span>
                            <Crown className="w-4 h-4 text-purple-500" />
                        </div>
                        <p className="text-2xl font-bold text-purple-700 mt-1 font-display">{adminCount}</p>
                    </button>
                    <button
                        onClick={() => setRoleFilter(roleFilter === 'Expert' ? '' : 'Expert')}
                        className={`bg-surface-light rounded-lg border p-4 text-left transition-colors ${
                            roleFilter === 'Expert' ? 'border-blue-400 ring-1 ring-blue-200' : 'border-line hover:border-gray-300'
                        }`}
                    >
                        <div className="flex items-center justify-between">
                            <span className="text-xs font-bold text-gray-400 uppercase tracking-widest">Expert</span>
                            <BadgeCheck className="w-4 h-4 text-blue-500" />
                        </div>
                        <p className="text-2xl font-bold text-blue-700 mt-1 font-display">{expertCount}</p>
                    </button>
                    <button
                        onClick={() => setRoleFilter(roleFilter === 'User' ? '' : 'User')}
                        className={`bg-surface-light rounded-lg border p-4 text-left transition-colors ${
                            roleFilter === 'User' ? 'border-green-400 ring-1 ring-green-200' : 'border-line hover:border-gray-300'
                        }`}
                    >
                        <div className="flex items-center justify-between">
                            <span className="text-xs font-bold text-gray-400 uppercase tracking-widest">User</span>
                            <User className="w-4 h-4 text-green-500" />
                        </div>
                        <p className="text-2xl font-bold text-green-700 mt-1 font-display">{userCount}</p>
                    </button>
                </div>

                {loading ? (
                    <div className="flex items-center justify-center py-20">
                        <Loader2 className="w-8 h-8 animate-spin text-gray-400" />
                    </div>
                ) : users.length === 0 ? (
                    <div className="bg-surface-light rounded-lg p-16 border border-line text-center">
                        <p className="text-gray-500">No users found</p>
                    </div>
                ) : (
                    <div className="bg-surface-light border border-line rounded-lg overflow-hidden shadow-sm">
                        <div className="overflow-x-auto">
                            <table className="w-full text-left">
                                <thead className="bg-gray-50/50 border-b border-line">
                                    <tr>
                                        <th className="px-6 py-4 text-[10px] font-bold text-gray-400 uppercase tracking-widest">User Profile</th>
                                        <th className="px-6 py-4 text-[10px] font-bold text-gray-400 uppercase tracking-widest">Role</th>
                                        <th className="px-6 py-4 text-[10px] font-bold text-gray-400 uppercase tracking-widest">Status</th>
                                        <th className="px-6 py-4 text-[10px] font-bold text-gray-400 uppercase tracking-widest text-right">Actions</th>
                                    </tr>
                                </thead>
                                <tbody className="divide-y divide-gray-50">
                                    {filteredUsers.map((user) => {
                                        const banStatus = getBanStatus(user);
                                        const isBanned = !user.enabled && !!user.ban_expires;
                                        const isUnconfirmed = user.status === 'UNCONFIRMED' || !user.email_verified;
                                        return (
                                            <tr key={user.username} className="hover:bg-gray-50/50 transition-colors group">
                                                <td className="px-6 py-4">
                                                    <div className="flex items-center gap-4">
                                                        <div className="w-10 h-10 rounded bg-primary/5 border border-primary/10 flex items-center justify-center text-primary font-display font-bold text-lg shadow-sm">
                                                            {user.email[0].toUpperCase()}
                                                        </div>
                                                        <div>
                                                            <div className="font-bold text-gray-800 text-sm">{user.username}</div>
                                                            <div className="text-xs text-gray-400">{user.email}</div>
                                                        </div>
                                                    </div>
                                                </td>
                                                <td className="px-6 py-4">
                                                    <span className={`inline-flex items-center gap-1.5 px-2.5 py-1 rounded text-[10px] font-bold border uppercase tracking-wide ${getRoleColor(user.role)}`}>
                                                        {user.role === 'Admin' && <Crown className="w-3 h-3" />}
                                                        {user.role === 'Expert' && <BadgeCheck className="w-3 h-3" />}
                                                        {user.role === 'User' && <User className="w-3 h-3" />}
                                                        {user.role}
                                                    </span>
                                                </td>
                                                <td className="px-6 py-4">
                                                    {isBanned && banStatus ? (
                                                        <div>
                                                            <div className="flex items-center gap-1.5">
                                                                <Ban className="w-3.5 h-3.5 text-red-500" />
                                                                <span className="text-xs font-bold text-red-600">
                                                                    Banned{banStatus.expired ? ' (expired)' : ` · ${banStatus.daysLeft}d left`}
                                                                </span>
                                                            </div>
                                                            {user.ban_reason && (
                                                                <p className="text-[10px] text-gray-400 mt-0.5 max-w-[160px] truncate">{user.ban_reason}</p>
                                                            )}
                                                        </div>
                                                    ) : isUnconfirmed ? (
                                                        <div>
                                                            <div className="flex items-center gap-1.5">
                                                                <AlertTriangle className="w-3.5 h-3.5 text-amber-500" />
                                                                <span className="text-xs font-bold text-amber-600">
                                                                    Unverified email
                                                                </span>
                                                            </div>
                                                            <p className="text-[10px] text-gray-400 mt-0.5">
                                                                Can be deleted to allow signup again
                                                            </p>
                                                        </div>
                                                    ) : (
                                                        <div className="flex items-center gap-2">
                                                            <div className={`w-1.5 h-1.5 rounded-full ${user.enabled ? 'bg-moss' : 'bg-red-400'}`} />
                                                            <span className={`text-xs font-medium ${user.enabled ? 'text-gray-600' : 'text-gray-400'}`}>
                                                                {user.enabled ? 'Active' : 'Disabled'}
                                                            </span>
                                                        </div>
                                                    )}
                                                </td>
                                                <td className="px-6 py-4">
                                                    <div className="flex items-center justify-end gap-2 opacity-0 group-hover:opacity-100 transition-opacity">
                                                        {user.role === 'Expert' && (
                                                            <button
                                                                onClick={() => handleDowngradeToUser(user)}
                                                                className="flex items-center gap-1.5 px-2.5 py-1.5 text-[10px] font-bold text-orange-600 bg-orange-50 border border-orange-200 rounded-lg hover:bg-orange-100 transition-all uppercase tracking-wide"
                                                                title="Remove Expert role"
                                                            >
                                                                <UserMinus className="w-3.5 h-3.5" />
                                                                Downgrade
                                                            </button>
                                                        )}
                                                        {isBanned ? (
                                                            <button
                                                                onClick={() => handleUnban(user)}
                                                                className="flex items-center gap-1.5 px-2.5 py-1.5 text-[10px] font-bold text-green-600 bg-green-50 border border-green-200 rounded-lg hover:bg-green-100 transition-all uppercase tracking-wide"
                                                                title="Remove ban"
                                                            >
                                                                <ShieldOff className="w-3.5 h-3.5" />
                                                                Unban
                                                            </button>
                                                        ) : (
                                                            <button
                                                                onClick={() => { setBanTarget(user); setBanDays(7); setBanReason(""); }}
                                                                className="flex items-center gap-1.5 px-2.5 py-1.5 text-[10px] font-bold text-red-600 bg-red-50 border border-red-200 rounded-lg hover:bg-red-100 transition-all uppercase tracking-wide"
                                                                title="Ban user"
                                                            >
                                                                <Ban className="w-3.5 h-3.5" />
                                                                Ban
                                                            </button>
                                                        )}
                                                        <button
                                                            onClick={() => handleDeleteUser(user.username)}
                                                            className="p-1.5 hover:bg-white hover:shadow-sm rounded border border-transparent hover:border-line text-gray-400 hover:text-red-600 transition-all"
                                                            title="Delete user permanently"
                                                        >
                                                            <Trash2 className="w-4 h-4" />
                                                        </button>
                                                    </div>
                                                </td>
                                            </tr>
                                        );
                                    })}
                                </tbody>
                            </table>
                        </div>
                    </div>
                )}
            </div>

            {/* Ban Modal */}
            {banTarget && (
                <div className="fixed inset-0 bg-black/50 backdrop-blur-sm flex items-center justify-center z-50 p-4">
                    <div className="bg-white rounded-2xl shadow-2xl w-full max-w-md">
                        {/* Header */}
                        <div className="flex items-center justify-between px-6 py-4 bg-red-50 border-b border-red-100 rounded-t-2xl">
                            <div className="flex items-center gap-3">
                                <div className="w-10 h-10 rounded-full bg-red-100 flex items-center justify-center">
                                    <Ban className="w-5 h-5 text-red-600" />
                                </div>
                                <div>
                                    <h3 className="font-bold text-gray-900">Ban User</h3>
                                    <p className="text-xs text-gray-500">{banTarget.username} · {banTarget.email}</p>
                                </div>
                            </div>
                            <button onClick={() => setBanTarget(null)} className="p-2 rounded-lg hover:bg-red-100 transition-colors">
                                <X className="w-4 h-4 text-gray-400" />
                            </button>
                        </div>

                        <div className="p-6 space-y-5">
                            {/* Duration */}
                            <div>
                                <label className="text-xs font-bold text-gray-700 uppercase tracking-widest mb-3 block">Ban Duration</label>
                                <div className="grid grid-cols-4 gap-2 mb-3">
                                    {[1, 3, 7, 14, 30, 60, 90, 365].map(d => (
                                        <button
                                            key={d}
                                            onClick={() => setBanDays(d)}
                                            className={`py-2 text-xs font-bold rounded-lg border transition-all ${banDays === d ? 'bg-red-500 text-white border-red-600' : 'bg-gray-50 text-gray-600 border-line hover:border-red-300'}`}
                                        >
                                            {d === 365 ? '1 year' : `${d}d`}
                                        </button>
                                    ))}
                                </div>
                                <div className="flex items-center gap-3">
                                    <input
                                        type="number"
                                        min={1}
                                        max={3650}
                                        value={banDays}
                                        onChange={e => setBanDays(Math.max(1, Math.min(3650, Number(e.target.value))))}
                                        className="w-24 px-3 py-2 border border-line rounded-lg text-sm text-center focus:outline-none focus:border-red-400"
                                    />
                                    <span className="text-sm text-gray-500">days — expires <strong>{new Date(Date.now() + banDays * 86400000).toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' })}</strong></span>
                                </div>
                            </div>

                            {/* Reason */}
                            <div>
                                <label className="text-xs font-bold text-gray-700 uppercase tracking-widest mb-2 block">Reason <span className="font-normal normal-case text-gray-400">(optional)</span></label>
                                <textarea
                                    rows={3}
                                    value={banReason}
                                    onChange={e => setBanReason(e.target.value)}
                                    placeholder="Violation of community guidelines..."
                                    className="w-full px-3 py-2 border border-line rounded-lg text-sm focus:outline-none focus:border-red-400 resize-none"
                                />
                            </div>

                            {/* Warning */}
                            <div className="flex items-start gap-2 p-3 bg-red-50 border border-red-100 rounded-lg">
                                <AlertTriangle className="w-4 h-4 text-red-500 flex-shrink-0 mt-0.5" />
                                <p className="text-xs text-red-600">The user will be immediately blocked from logging in for <strong>{banDays} day{banDays !== 1 ? 's' : ''}</strong>.</p>
                            </div>
                        </div>

                        {/* Footer */}
                        <div className="px-6 py-4 bg-gray-50 border-t border-line rounded-b-2xl flex items-center justify-end gap-3">
                            <button onClick={() => setBanTarget(null)} className="px-4 py-2 text-sm font-medium text-gray-600 bg-white border border-line rounded-lg hover:bg-gray-50 transition-colors">
                                Cancel
                            </button>
                            <button
                                onClick={handleBanSubmit}
                                disabled={banLoading}
                                className="flex items-center gap-2 px-5 py-2 text-sm font-bold text-white bg-red-500 rounded-lg hover:bg-red-600 transition-colors disabled:opacity-50"
                            >
                                {banLoading ? <Loader2 className="w-4 h-4 animate-spin" /> : <Ban className="w-4 h-4" />}
                                Ban for {banDays} day{banDays !== 1 ? 's' : ''}
                            </button>
                        </div>
                    </div>
                </div>
            )}
        </ProtectedRoute>
    );
}
