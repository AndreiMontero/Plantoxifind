"use client";

import { useEffect, useState, useMemo } from "react";
import Link from "next/link";
import { Loader2, RefreshCcw } from "lucide-react";
import {
    ResponsiveContainer,
    AreaChart,
    Area,
    BarChart,
    Bar,
    PieChart,
    Pie,
    Cell,
    XAxis,
    YAxis,
    Tooltip,
    CartesianGrid,
    LabelList,
} from "recharts";
import {
    fetchAnalytics,
    fetchUserActivity,
    fetchSubmissions,
    fetchUsers,
    fetchDatasetQualityReport,
    AnalyticsData,
    UserActivity,
} from "@/lib/api";
import { Submission, User } from "@/types/api";
import ProtectedRoute from "@/components/ProtectedRoute";

/* Design tokens for charts */
const FOREST = "#1b4332";
const GREEN = "#2d6a4f";
const SAGE = "#95d5b2";
const SAGE_LIGHT = "#d8f3dc";
const GRID = "#e6ece8";
const TICK = { fontSize: 11, fill: "#8a9a91" };
const TOOLTIP_STYLE = { borderRadius: 12, border: "1px solid #e6ece8", fontSize: 12, boxShadow: "0 8px 24px -12px rgba(27,67,50,0.2)" };

function formatDateLabel(dateStr: string) {
    const d = new Date(dateStr + "T00:00:00");
    return d.toLocaleDateString("en-US", { month: "short", day: "numeric" });
}

function hourLabel(h: number) {
    const suffix = h >= 12 ? "pm" : "am";
    const hr = h % 12 === 0 ? 12 : h % 12;
    return `${hr}${suffix}`;
}

/* Building blocks */

function Kpi({ title, value, note }: { title: string; value: string | number; note?: string }) {
    return (
        <div className="card p-6">
            <p className="eyebrow">{title}</p>
            <p className="mt-3 font-display text-4xl font-semibold tracking-tight text-primary-dark">
                {typeof value === "number" ? value.toLocaleString() : value}
            </p>
            {note && <p className="mt-2 text-xs text-ink-soft">{note}</p>}
        </div>
    );
}

function Panel({ eyebrow, title, subtitle, action, children, className = "" }: {
    eyebrow?: string; title: string; subtitle?: string; action?: React.ReactNode; children: React.ReactNode; className?: string;
}) {
    return (
        <section className={`card p-7 ${className}`}>
            <div className="mb-5 flex items-start justify-between gap-4">
                <div>
                    {eyebrow && <p className="eyebrow">{eyebrow}</p>}
                    <h2 className="mt-1 font-display text-xl font-semibold text-primary-dark">{title}</h2>
                    {subtitle && <p className="mt-1 text-xs text-ink-soft">{subtitle}</p>}
                </div>
                {action}
            </div>
            {children}
        </section>
    );
}

function SectionTitle({ eyebrow, title }: { eyebrow: string; title: string }) {
    return (
        <div className="mb-5 mt-4">
            <p className="eyebrow">{eyebrow}</p>
            <h2 className="mt-1 font-display text-3xl font-semibold tracking-tight text-primary-dark">{title}</h2>
        </div>
    );
}

function Empty({ children }: { children: React.ReactNode }) {
    return <div className="flex h-full min-h-[160px] items-center justify-center rounded-2xl bg-sage-50 text-sm text-ink-soft">{children}</div>;
}

export default function AnalyticsPage() {
    const [data, setData] = useState<AnalyticsData | null>(null);
    const [loading, setLoading] = useState(true);
    const [submissions, setSubmissions] = useState<Submission[]>([]);
    const [users, setUsers] = useState<User[]>([]);
    const [growth, setGrowth] = useState<Array<{ date: string; merged: number; rejected: number }>>([]);
    const [selectedUser, setSelectedUser] = useState<{ id: string; name: string | null } | null>(null);
    const [userActivity, setUserActivity] = useState<UserActivity | null>(null);
    const [activityLoading, setActivityLoading] = useState(false);

    const loadData = async () => {
        setLoading(true);
        try {
            const [result, subs, userList, quality] = await Promise.all([
                fetchAnalytics(),
                fetchSubmissions(),
                fetchUsers(),
                fetchDatasetQualityReport(),
            ]);
            setData(result);
            setSubmissions(subs);
            setUsers(userList);
            setGrowth(quality?.growth_timeline ?? []);
        } catch (error) {
            console.error("Error loading analytics data:", error);
        } finally {
            setLoading(false);
        }
    };

    const openUserPanel = async (userId: string, name: string | null) => {
        setSelectedUser({ id: userId, name });
        setActivityLoading(true);
        setUserActivity(null);
        setUserActivity(await fetchUserActivity(userId));
        setActivityLoading(false);
    };

    useEffect(() => {
        loadData();
    }, []);

    // Hourly traffic: submissions bucketed by hour of day (Philippine time).
    const hourly = useMemo(() => {
        const buckets = Array.from({ length: 24 }, (_, h) => ({ hour: h, label: hourLabel(h), count: 0 }));
        for (const s of submissions) {
            const t = new Date(s.timestamp);
            if (isNaN(t.getTime())) continue;
            const h = Number(new Intl.DateTimeFormat("en-US", { hour: "numeric", hour12: false, timeZone: "Asia/Manila" }).format(t)) % 24;
            buckets[h].count += 1;
        }
        return buckets;
    }, [submissions]);
    const peak = useMemo(() => hourly.reduce((a, b) => (b.count > a.count ? b : a), hourly[0]), [hourly]);
    const hasHourly = hourly.some(h => h.count > 0);

    // Demographics: account roles.
    const roles = useMemo(() => {
        const counts: Record<string, number> = { User: 0, Expert: 0, Admin: 0 };
        users.forEach(u => { counts[u.role] = (counts[u.role] ?? 0) + 1; });
        return Object.entries(counts).map(([name, value]) => ({ name, value })).filter(r => r.value > 0);
    }, [users]);
    const roleColors: Record<string, string> = { User: SAGE, Expert: GREEN, Admin: FOREST };

    // Engagement tiers: contributors grouped by number of submissions.
    const tiers = useMemo(() => {
        const perUser = new Map<string, number>();
        submissions.forEach(s => perUser.set(s.user_id, (perUser.get(s.user_id) ?? 0) + 1));
        const t: Record<string, number> = {
            "5+ Posts": 0,
            "2–4 Posts": 0,
            "1 Post": 0,
        };
        perUser.forEach(n => {
            if (n >= 5) t["5+ Posts"]++;
            else if (n >= 2) t["2–4 Posts"]++;
            else t["1 Post"]++;
        });
        return Object.entries(t).map(([tier, contributors]) => ({ tier, contributors }));
    }, [submissions]);
    const hasTiers = tiers.some(t => t.contributors > 0);

    // Dataset growth: cumulative merged images.
    const cumulativeGrowth = useMemo(() => {
        let total = 0;
        return growth.slice(-30).map(d => {
            total += Number(d.merged ?? 0);
            return { date: d.date, merged: Number(d.merged ?? 0), total };
        });
    }, [growth]);
    const hasGrowth = cumulativeGrowth.some(d => d.merged > 0);

    const consolidatedSpecies = useMemo(() => {
        if (!data?.ai_accuracy?.species_performance) return [];
        const map = new Map<string, { total_scans: number; correct_count: number }>();
        for (const item of data.ai_accuracy.species_performance) {
            const parts = item.species.replace(/_/g, " ").trim().split(/\s+/).filter(Boolean);
            const canonical = parts.length >= 2
                ? `${parts[0].charAt(0).toUpperCase() + parts[0].slice(1).toLowerCase()} ${parts.slice(1).map(p => p.toLowerCase()).join(" ")}`
                : (parts[0] ? parts[0].charAt(0).toUpperCase() + parts[0].slice(1).toLowerCase() : "Unknown");
            const existing = map.get(canonical) || { total_scans: 0, correct_count: 0 };
            existing.total_scans += item.total_scans;
            existing.correct_count += item.correct_count;
            map.set(canonical, existing);
        }
        return Array.from(map.entries())
            .map(([species, st]) => ({
                species,
                total_scans: st.total_scans,
                correct_count: st.correct_count,
                accuracy_rate: st.total_scans > 0 ? Math.round((st.correct_count / st.total_scans) * 1000) / 10 : 0,
            }))
            .sort((a, b) => b.total_scans - a.total_scans || b.accuracy_rate - a.accuracy_rate);
    }, [data?.ai_accuracy?.species_performance]);

    return (
        <ProtectedRoute>
            <div className="mx-auto max-w-[1400px] px-10 py-10 space-y-8 animate-fade-in">
                {/* Header */}
                <div className="flex flex-col md:flex-row md:items-end justify-between gap-4">
                    <div>
                        <p className="eyebrow">Insights</p>
                        <h1 className="mt-2 font-display text-4xl font-semibold tracking-tight text-primary-dark">Analytics Dashboard</h1>
                        <p className="mt-2 max-w-xl text-sm text-ink-soft">Community traffic, audience makeup, scanner accuracy and the growth of the training dataset.</p>
                    </div>
                    <button onClick={loadData} className="btn-ghost border border-line bg-white">
                        <RefreshCcw className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`} />
                        Refresh
                    </button>
                </div>

                {loading || !data ? (
                    <div className="flex min-h-[400px] items-center justify-center">
                        <Loader2 className="h-7 w-7 animate-spin text-primary/50" />
                    </div>
                ) : (
                    <>
                        {/* KPIs */}
                        <div className="grid grid-cols-2 gap-5 lg:grid-cols-3 xl:grid-cols-6">
                            <Kpi title="Total users" value={data.overview.total_users} />
                            <Kpi title="Total posts" value={data.overview.total_posts} />
                            <Kpi title="Comments" value={data.overview.total_comments} />
                            <Kpi title="Posts today" value={data.overview.posts_today} />
                            <Kpi title="This week" value={data.overview.posts_this_week} />
                            <Kpi title="This month" value={data.overview.posts_this_month} />
                        </div>

                        {/* Traffic */}
                        <SectionTitle eyebrow="Audience" title="Traffic & demographics" />
                        <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">
                            <Panel
                                className="xl:col-span-2"
                                eyebrow="Time spikes"
                                title="Hourly traffic"
                                subtitle="Posts by hour of day, Philippine Standard Time."
                                action={hasHourly && <span className="pill bg-sage-100 text-primary-dark">Peak {peak.label} · {peak.count}</span>}
                            >
                                <div className="h-72">
                                    {hasHourly ? (
                                        <ResponsiveContainer width="100%" height="100%">
                                            <AreaChart data={hourly}>
                                                <defs>
                                                    <linearGradient id="hourFill" x1="0" y1="0" x2="0" y2="1">
                                                        <stop offset="0%" stopColor={GREEN} stopOpacity={0.35} />
                                                        <stop offset="100%" stopColor={GREEN} stopOpacity={0} />
                                                    </linearGradient>
                                                </defs>
                                                <CartesianGrid vertical={false} stroke={GRID} />
                                                <XAxis dataKey="label" tick={TICK} tickLine={false} axisLine={false} interval={2} />
                                                <YAxis allowDecimals={false} tick={TICK} tickLine={false} axisLine={false} width={28} />
                                                <Tooltip contentStyle={TOOLTIP_STYLE} />
                                                <Area type="monotone" dataKey="count" name="Posts" stroke={GREEN} strokeWidth={2.5} fill="url(#hourFill)" />
                                            </AreaChart>
                                        </ResponsiveContainer>
                                    ) : <Empty>No activity recorded yet.</Empty>}
                                </div>
                            </Panel>

                            <Panel eyebrow="User demographics" title="Account roles" subtitle="Stakeholder breakdown (citizens, accredited botanists, admins).">
                                <div className="h-72">
                                    {roles.length > 0 ? (
                                        <div className="flex h-full flex-col">
                                            <div className="relative flex-1">
                                                <ResponsiveContainer width="100%" height="100%">
                                                    <PieChart>
                                                        <Pie data={roles} dataKey="value" nameKey="name" innerRadius="62%" outerRadius="88%" paddingAngle={3} stroke="none">
                                                            {roles.map(r => <Cell key={r.name} fill={roleColors[r.name] ?? SAGE_LIGHT} />)}
                                                        </Pie>
                                                        <Tooltip
                                                            contentStyle={TOOLTIP_STYLE}
                                                            formatter={(v: any, n: any) => [
                                                                `${v} accounts (${Math.round((Number(v) / (users.length || 1)) * 100)}%)`,
                                                                n === 'User' ? 'Citizens / Public' : n === 'Expert' ? 'PRC Botanists' : 'System Admins'
                                                            ]}
                                                        />
                                                    </PieChart>
                                                </ResponsiveContainer>
                                                <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center">
                                                    <span className="font-display text-3xl font-semibold text-primary-dark">{users.length}</span>
                                                    <span className="eyebrow !text-[10px]">Total Accounts</span>
                                                </div>
                                            </div>
                                            <div className="mt-3 flex flex-wrap justify-center gap-2">
                                                {roles.map(r => (
                                                    <span key={r.name} className="pill bg-sage-50 text-ink-soft">
                                                        <span className="h-2 w-2 rounded-full" style={{ background: roleColors[r.name] }} />
                                                        {r.name === 'User' ? 'Citizens' : r.name === 'Expert' ? 'PRC Experts' : 'Admins'} · {r.value}
                                                    </span>
                                                ))}
                                            </div>
                                        </div>
                                    ) : <Empty>No user data.</Empty>}
                                </div>
                            </Panel>

                            <Panel eyebrow="Community activity" title="Submission frequency" subtitle="Registered users by plant photos submitted.">
                                <div className="h-64">
                                    {hasTiers ? (
                                        <ResponsiveContainer width="100%" height="100%">
                                            <BarChart data={tiers} layout="vertical" margin={{ left: 10, right: 48, top: 8, bottom: 8 }}>
                                                <CartesianGrid horizontal={false} stroke={GRID} />
                                                <XAxis type="number" allowDecimals={false} tick={TICK} tickLine={false} axisLine={false} />
                                                <YAxis type="category" dataKey="tier" tick={{ ...TICK, fill: "#2d6a4f", fontWeight: 600, fontSize: 11 }} tickLine={false} axisLine={false} width={75} />
                                                <Tooltip
                                                    cursor={{ fill: "#f1faf3" }}
                                                    contentStyle={TOOLTIP_STYLE}
                                                    formatter={(val: any) => [`${val} user${val !== 1 ? 's' : ''}`, 'Contributors']}
                                                />
                                                <Bar dataKey="contributors" name="Contributors" fill={GREEN} radius={[0, 8, 8, 0]} barSize={20}>
                                                    <LabelList
                                                        dataKey="contributors"
                                                        position="right"
                                                        formatter={(val: any) => val > 0 ? `${val} user${val !== 1 ? 's' : ''}` : ''}
                                                        style={{ fontSize: 11, fill: "#1b4332", fontWeight: 600 }}
                                                    />
                                                </Bar>
                                            </BarChart>
                                        </ResponsiveContainer>
                                    ) : <Empty>No submissions yet.</Empty>}
                                </div>
                            </Panel>

                            <Panel className="xl:col-span-2" eyebrow="Acquisition" title="New signups" subtitle="Daily registrations over the last 30 days.">
                                <div className="h-64">
                                    <ResponsiveContainer width="100%" height="100%">
                                        <AreaChart data={data.overview.signups_over_time}>
                                            <defs>
                                                <linearGradient id="signFill" x1="0" y1="0" x2="0" y2="1">
                                                    <stop offset="0%" stopColor={SAGE} stopOpacity={0.6} />
                                                    <stop offset="100%" stopColor={SAGE} stopOpacity={0} />
                                                </linearGradient>
                                            </defs>
                                            <CartesianGrid vertical={false} stroke={GRID} />
                                            <XAxis dataKey="date" tickFormatter={formatDateLabel} tick={TICK} tickLine={false} axisLine={false} interval={4} />
                                            <YAxis allowDecimals={false} tick={TICK} tickLine={false} axisLine={false} width={28} />
                                            <Tooltip labelFormatter={(l) => formatDateLabel(l as string)} contentStyle={TOOLTIP_STYLE} />
                                            <Area type="monotone" dataKey="count" name="Signups" stroke={GREEN} strokeWidth={2} fill="url(#signFill)" />
                                        </AreaChart>
                                    </ResponsiveContainer>
                                </div>
                            </Panel>
                        </div>

                        {/* Dataset growth */}
                        <SectionTitle eyebrow="Training data" title="Dataset growth" />
                        <div className="grid grid-cols-1 gap-6 xl:grid-cols-3">
                            <div className="grid grid-cols-1 gap-5 xl:col-span-1">
                                <Kpi title="Merged images" value={data.dataset?.total_samples ?? 0} note="Curated and stored for retraining" />
                                <Kpi title="Verified candidates" value={data.dataset?.candidate_submissions ?? 0} note="Awaiting admin merge" />
                                <Link href="/training" className="btn-ghost justify-start border border-line bg-white !py-3">Open data queue →</Link>
                            </div>
                            <Panel className="xl:col-span-2" eyebrow="Cumulative" title="Merged images over time" subtitle="Last 30 days of merges into the dataset.">
                                <div className="h-72">
                                    {hasGrowth ? (
                                        <ResponsiveContainer width="100%" height="100%">
                                            <AreaChart data={cumulativeGrowth}>
                                                <defs>
                                                    <linearGradient id="growFill" x1="0" y1="0" x2="0" y2="1">
                                                        <stop offset="0%" stopColor={FOREST} stopOpacity={0.3} />
                                                        <stop offset="100%" stopColor={FOREST} stopOpacity={0} />
                                                    </linearGradient>
                                                </defs>
                                                <CartesianGrid vertical={false} stroke={GRID} />
                                                <XAxis dataKey="date" tickFormatter={formatDateLabel} tick={TICK} tickLine={false} axisLine={false} interval={4} />
                                                <YAxis allowDecimals={false} tick={TICK} tickLine={false} axisLine={false} width={28} />
                                                <Tooltip labelFormatter={(l) => formatDateLabel(l as string)} contentStyle={TOOLTIP_STYLE} />
                                                <Area type="stepAfter" dataKey="total" name="Cumulative merged" stroke={FOREST} strokeWidth={2.5} fill="url(#growFill)" />
                                            </AreaChart>
                                        </ResponsiveContainer>
                                    ) : <Empty>No merges in the last 30 days.</Empty>}
                                </div>
                            </Panel>
                        </div>

                        {/* Scanner accuracy */}
                        <SectionTitle eyebrow="Model" title="Plant scanner accuracy" />
                        {data.ai_accuracy && data.ai_accuracy.total_validations > 0 ? (
                            <>
                                <div className="grid grid-cols-2 gap-5 xl:grid-cols-4">
                                    <Kpi title="Overall accuracy" value={`${data.ai_accuracy.overall_accuracy}%`} note="Correct scans" />
                                    <Kpi title="Scans reviewed" value={data.ai_accuracy.total_validations} note="User feedback" />
                                    <Kpi title="High-confidence" value={`${data.ai_accuracy.high_confidence_accuracy}%`} note="When 70% or higher" />
                                    <Kpi title="Incorrect reported" value={data.ai_accuracy.mismatches_reported} note="Wrong results" />
                                </div>
                                <div className="grid grid-cols-1 gap-6 lg:grid-cols-2">
                                    <Panel title="Accuracy by confidence" subtitle="Higher confidence should mean more accurate identifications.">
                                        <div className="h-64">
                                            <ResponsiveContainer width="100%" height="100%">
                                                <BarChart data={data.ai_accuracy.calibration_brackets}>
                                                    <CartesianGrid vertical={false} stroke={GRID} />
                                                    <XAxis dataKey="bracket" tick={TICK} tickLine={false} axisLine={false} />
                                                    <YAxis domain={[0, 100]} tickFormatter={(v) => `${v}%`} tick={TICK} tickLine={false} axisLine={false} width={36} />
                                                    <Tooltip cursor={{ fill: "#f1faf3" }} formatter={(v: any) => [`${v}%`, "Accuracy"]} contentStyle={TOOLTIP_STYLE} />
                                                    <Bar dataKey="accuracy_rate" fill={GREEN} radius={[8, 8, 0, 0]} barSize={36} />
                                                </BarChart>
                                            </ResponsiveContainer>
                                        </div>
                                    </Panel>

                                    <Panel title="Most identified species" subtitle="Total scans and accuracy per species.">
                                        <div className="max-h-64 overflow-y-auto">
                                            <table className="w-full text-left text-xs">
                                                <thead>
                                                    <tr className="text-ink-faint">
                                                        <th className="pb-3 font-medium">Species</th>
                                                        <th className="pb-3 text-center font-medium">Scans</th>
                                                        <th className="pb-3 text-center font-medium">Correct</th>
                                                        <th className="pb-3 text-right font-medium">Accuracy</th>
                                                    </tr>
                                                </thead>
                                                <tbody className="divide-y divide-line">
                                                    {consolidatedSpecies.map((item) => (
                                                        <tr key={item.species}>
                                                            <td className="py-3 font-display text-sm italic text-primary-dark">{item.species}</td>
                                                            <td className="py-3 text-center text-ink-soft">{item.total_scans}</td>
                                                            <td className="py-3 text-center text-ink-soft">{item.correct_count}</td>
                                                            <td className="py-3 text-right">
                                                                <span className={`pill ${item.accuracy_rate >= 85 ? "bg-sage-100 text-primary-dark" : item.accuracy_rate >= 70 ? "bg-amber-50 text-amber-800" : "bg-red-50 text-red-700"}`}>
                                                                    {item.accuracy_rate}%
                                                                </span>
                                                            </td>
                                                        </tr>
                                                    ))}
                                                </tbody>
                                            </table>
                                        </div>
                                    </Panel>
                                </div>
                            </>
                        ) : (
                            <Panel title="Scanner accuracy telemetry" subtitle="Accuracy breakdown appears after users submit scan feedback.">
                                <div className="h-44">
                                    <Empty>No scanner validation telemetry recorded yet.</Empty>
                                </div>
                            </Panel>
                        )}

                        {/* Moderation */}
                        <SectionTitle eyebrow="Community" title="Moderation" />
                        <div className="grid grid-cols-1 gap-5 sm:grid-cols-2">
                            <Kpi title="Reported posts pending" value={data.moderation.reported_pending} />
                            <Kpi title="Flagged awaiting edit" value={data.moderation.flagged_awaiting_edit} />
                        </div>
                        <div className="grid grid-cols-1 gap-6 xl:grid-cols-2">
                            <Panel title="Reports over time" subtitle="Last 30 days.">
                                <div className="h-64">
                                    <ResponsiveContainer width="100%" height="100%">
                                        <BarChart data={data.moderation.reports_over_time}>
                                            <CartesianGrid vertical={false} stroke={GRID} />
                                            <XAxis dataKey="date" tickFormatter={formatDateLabel} tick={TICK} tickLine={false} axisLine={false} interval={4} />
                                            <YAxis allowDecimals={false} tick={TICK} tickLine={false} axisLine={false} width={28} />
                                            <Tooltip cursor={{ fill: "#f1faf3" }} labelFormatter={(l) => formatDateLabel(l as string)} contentStyle={TOOLTIP_STYLE} />
                                            <Bar dataKey="count" name="Reports" fill="#c98b5b" radius={[6, 6, 0, 0]} minPointSize={4} barSize={12} />
                                        </BarChart>
                                    </ResponsiveContainer>
                                </div>
                            </Panel>

                            <Panel title="Top reported users">
                                {data.moderation.top_reported_users.length === 0 ? (
                                    <Empty>No reported users found.</Empty>
                                ) : (
                                    <div className="divide-y divide-line">
                                        {data.moderation.top_reported_users.map((user, i) => (
                                            <div key={user.user_id} className="flex items-center justify-between gap-3 py-3.5">
                                                <div className="flex min-w-0 items-center gap-3">
                                                    <span className="w-5 font-display text-sm text-ink-faint">{i + 1}</span>
                                                    {user.photo_url ? (
                                                        <img src={user.photo_url} alt={user.username ?? "User"} className="h-9 w-9 shrink-0 rounded-full object-cover" />
                                                    ) : (
                                                        <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full bg-sage-100 text-sm font-medium text-primary-dark">
                                                            {(user.username ?? "U")[0].toUpperCase()}
                                                        </div>
                                                    )}
                                                    <div className="min-w-0">
                                                        <p className="truncate text-sm font-medium text-ink">{user.username ?? "Unknown user"}</p>
                                                        <p className="truncate text-[11px] text-ink-faint">{user.email ?? user.user_id.substring(0, 16) + "…"}</p>
                                                    </div>
                                                </div>
                                                <div className="flex shrink-0 items-center gap-2">
                                                    <span className="pill bg-red-50 text-red-700">{user.report_count} reports</span>
                                                    <span className="pill bg-gray-100 text-ink-soft">{user.posts_removed} removed</span>
                                                    <button onClick={() => openUserPanel(user.user_id, user.username)} className="btn-ghost !px-3 !py-1.5">View</button>
                                                </div>
                                            </div>
                                        ))}
                                    </div>
                                )}
                            </Panel>
                        </div>
                    </>
                )}
            </div>

            {/* User activity panel */}
            {selectedUser && (
                <div className="fixed inset-0 z-50 flex justify-end">
                    <div className="absolute inset-0 bg-primary-dark/30 backdrop-blur-[2px]" onClick={() => setSelectedUser(null)} />
                    <div className="relative flex h-full w-full max-w-md flex-col overflow-hidden bg-white shadow-2xl">
                        <div className="flex shrink-0 items-center justify-between border-b border-line px-6 py-5">
                            <div className="flex items-center gap-3">
                                {userActivity?.profile.profile_picture_url ? (
                                    <img src={userActivity.profile.profile_picture_url} alt={userActivity.profile.name} className="h-10 w-10 rounded-full object-cover" />
                                ) : (
                                    <div className="flex h-10 w-10 items-center justify-center rounded-full bg-sage-100 text-sm font-medium text-primary-dark">
                                        {(selectedUser.name ?? "U")[0].toUpperCase()}
                                    </div>
                                )}
                                <div>
                                    <p className="font-display text-base font-semibold text-primary-dark">{userActivity?.profile.name ?? selectedUser.name ?? "User"}</p>
                                    {userActivity?.profile.is_expert && <span className="pill mt-1 bg-sage-100 text-primary-dark">Expert</span>}
                                </div>
                            </div>
                            <button onClick={() => setSelectedUser(null)} className="btn-ghost !px-3">Close</button>
                        </div>

                        <div className="flex-1 overflow-y-auto px-6 py-5">
                            {activityLoading ? (
                                <div className="flex h-48 items-center justify-center"><Loader2 className="h-6 w-6 animate-spin text-primary/50" /></div>
                            ) : !userActivity ? (
                                <p className="mt-12 text-center text-sm text-ink-faint">Failed to load activity.</p>
                            ) : (
                                <>
                                    {userActivity.profile.bio && <p className="mb-6 font-display text-sm italic text-ink-soft">&ldquo;{userActivity.profile.bio}&rdquo;</p>}
                                    <p className="eyebrow mb-3">Posts · {userActivity.posts.length}</p>
                                    {userActivity.posts.length === 0 ? (
                                        <p className="text-sm text-ink-faint">No posts yet.</p>
                                    ) : (
                                        <div className="space-y-3">
                                            {userActivity.posts.map((post) => (
                                                <div key={post.submission_id} className="flex gap-3 rounded-2xl border border-line p-3">
                                                    {post.image_url && <img src={post.image_url} alt="post" className="h-14 w-14 shrink-0 rounded-xl object-cover" />}
                                                    <div className="min-w-0">
                                                        <p className="truncate text-sm font-medium text-ink">{post.notes || "No description"}</p>
                                                        <p className="mt-0.5 text-[11px] text-ink-faint">{new Date(post.timestamp).toLocaleDateString()}</p>
                                                        <span className={`pill mt-1.5 ${post.status === "VERIFIED" ? "bg-sage-100 text-primary-dark" : post.status === "REJECTED" ? "bg-red-50 text-red-700" : "bg-amber-50 text-amber-800"}`}>
                                                            {post.status}
                                                        </span>
                                                    </div>
                                                </div>
                                            ))}
                                        </div>
                                    )}
                                </>
                            )}
                        </div>
                    </div>
                </div>
            )}
        </ProtectedRoute>
    );
}
