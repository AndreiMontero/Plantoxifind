"use client";

import { useState, useEffect } from "react";
import { Shield, Users, Lock, Save, AlertTriangle, EyeOff, Loader2, CheckCircle, ThumbsUp, ThumbsDown, Info } from "lucide-react";
import ProtectedRoute from "@/components/ProtectedRoute";
import { fetchSettings, saveSettings } from "@/lib/api";

type Tab = 'moderation' | 'expert' | 'security';

interface Settings {
    autoHideReportCount: number;
    bannedKeywords: string;
    minApprovalsToMerge: number;
    minRejectionsToFlag: number;
}

const DEFAULT_SETTINGS: Settings = {
    autoHideReportCount: 5,
    bannedKeywords: '',
    minApprovalsToMerge: 2,
    minRejectionsToFlag: 2,
};

export default function SettingsPage() {
    const [activeTab, setActiveTab] = useState<Tab>('moderation');
    const [isSaving, setIsSaving] = useState(false);
    const [isLoading, setIsLoading] = useState(true);
    const [saveStatus, setSaveStatus] = useState<'idle' | 'success' | 'error'>('idle');
    const [settings, setSettings] = useState<Settings>(DEFAULT_SETTINGS);

    useEffect(() => { loadSettings(); }, []);

    async function loadSettings() {
        setIsLoading(true);
        try {
            const data = await fetchSettings();
            setSettings({ ...DEFAULT_SETTINGS, ...data });
        } catch {
            setSettings(DEFAULT_SETTINGS);
        } finally {
            setIsLoading(false);
        }
    }

    async function handleSave() {
        if (activeTab === 'security') return;
        setIsSaving(true);
        setSaveStatus('idle');
        const success = await saveSettings(settings);
        setIsSaving(false);
        setSaveStatus(success ? 'success' : 'error');
        setTimeout(() => setSaveStatus('idle'), 3000);
    }

    function update(key: keyof Settings, value: number | string) {
        setSettings(prev => ({ ...prev, [key]: value }));
    }

    const tabs: { id: Tab; label: string; icon: React.ElementType }[] = [
        { id: 'moderation', label: 'Moderation', icon: Shield },
        { id: 'expert', label: 'Expert Review', icon: Users },
        { id: 'security', label: 'Security', icon: Lock },
    ];

    return (
        <ProtectedRoute>
            <div className="p-8 space-y-8 animate-fade-in">
                <div>
                    <h1 className="text-3xl font-display font-bold text-primary uppercase tracking-tight">System Settings</h1>
                    <p className="text-sm text-gray-500 mt-1">Configure global application parameters.</p>
                </div>

                <div className="flex flex-col lg:flex-row gap-8">
                    {/* Sidebar */}
                    <nav className="w-full lg:w-64 flex-shrink-0">
                        <div className="bg-surface-light rounded-2xl p-4 border border-line shadow-sm sticky top-24">
                            <p className="text-xs font-bold text-gray-400 uppercase tracking-widest px-4 mb-4 mt-2">Configuration</p>
                            {tabs.map(({ id, label, icon: Icon }) => (
                                <button
                                    key={id}
                                    onClick={() => setActiveTab(id)}
                                    className={`w-full flex items-center gap-3 px-4 py-3 rounded-xl transition-all duration-200 text-left mb-2 ${
                                        activeTab === id
                                            ? 'bg-primary text-white shadow-lg shadow-primary/20 font-bold'
                                            : 'text-gray-500 hover:bg-white hover:text-gray-900'
                                    }`}
                                >
                                    <Icon className={`w-5 h-5 ${activeTab === id ? 'text-white' : 'text-gray-400'}`} />
                                    <span className="text-sm uppercase tracking-wide">{label}</span>
                                </button>
                            ))}
                        </div>
                    </nav>

                    {/* Content */}
                    <main className="flex-1">
                        <div className="bg-surface-light rounded-2xl p-8 border border-line shadow-sm min-h-[500px]">
                            {isLoading ? (
                                <div className="flex items-center justify-center h-64">
                                    <Loader2 className="w-8 h-8 animate-spin text-gray-300" />
                                </div>
                            ) : (
                                <>
                                    {/* Moderation Tab */}
                                    {activeTab === 'moderation' && (
                                        <div className="space-y-8">
                                            <div className="border-b border-line pb-6">
                                                <h2 className="text-2xl font-bold text-gray-900 mb-1">Content Moderation</h2>
                                                <p className="text-gray-500 text-sm">Automated rules for flagging and hiding user content.</p>
                                            </div>

                                            {/* Auto-hide threshold */}
                                            <div className="bg-gray-50 rounded-xl p-6 border border-line">
                                                <div className="flex items-start gap-4">
                                                    <EyeOff className="w-5 h-5 text-orange-600 mt-1 flex-shrink-0" />
                                                    <div className="flex-1">
                                                        <label className="block text-sm font-bold text-gray-900 mb-1">Auto-Hide Report Threshold</label>
                                                        <p className="text-xs text-gray-500 mb-4">
                                                            Posts that reach this many community reports are automatically hidden from the public feed pending admin review.
                                                        </p>
                                                        <div className="flex items-center gap-4">
                                                            <input
                                                                type="number"
                                                                min={1}
                                                                max={50}
                                                                value={settings.autoHideReportCount}
                                                                onChange={e => update('autoHideReportCount', parseInt(e.target.value) || 1)}
                                                                className="w-24 px-4 py-2 bg-white border border-line rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary text-center font-bold text-lg"
                                                            />
                                                            <span className="text-sm font-medium text-gray-600">reports</span>
                                                        </div>
                                                    </div>
                                                </div>
                                            </div>

                                            {/* Banned keywords */}
                                            <div className="bg-gray-50 rounded-xl p-6 border border-line">
                                                <div className="flex items-start gap-4">
                                                    <AlertTriangle className="w-5 h-5 text-red-600 mt-1 flex-shrink-0" />
                                                    <div className="flex-1">
                                                        <label className="block text-sm font-bold text-gray-900 mb-1">Banned Keywords</label>
                                                        <p className="text-xs text-gray-500 mb-4">
                                                            Comments containing these words are automatically flagged for review. Separate with commas.
                                                        </p>
                                                        <textarea
                                                            value={settings.bannedKeywords}
                                                            onChange={e => update('bannedKeywords', e.target.value)}
                                                            className="w-full px-4 py-3 bg-white border border-line rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary min-h-[120px] text-sm font-medium"
                                                            placeholder="e.g. spam, scam, hate speech..."
                                                        />
                                                    </div>
                                                </div>
                                            </div>
                                        </div>
                                    )}

                                    {/* Expert Review Tab */}
                                    {activeTab === 'expert' && (
                                        <div className="space-y-8">
                                            <div className="border-b border-line pb-6">
                                                <h2 className="text-2xl font-bold text-gray-900 mb-1">Expert Review Thresholds</h2>
                                                <p className="text-gray-500 text-sm">
                                                    Controls how many expert votes are needed before a submission is marked ready to merge or flagged for rejection in the New Dataset queue.
                                                </p>
                                            </div>

                                            <div className="flex items-start gap-3 p-4 bg-blue-50 border border-blue-100 rounded-xl">
                                                <Info className="w-4 h-4 text-blue-500 flex-shrink-0 mt-0.5" />
                                                <p className="text-xs text-blue-700">
                                                    These thresholds affect the <strong>New Dataset</strong> page display only. The final merge or reject decision is always made manually by an admin.
                                                </p>
                                            </div>

                                            {/* Min approvals to merge */}
                                            <div className="bg-gray-50 rounded-xl p-6 border border-line">
                                                <div className="flex items-start gap-4">
                                                    <ThumbsUp className="w-5 h-5 text-green-600 mt-1 flex-shrink-0" />
                                                    <div className="flex-1">
                                                        <label className="block text-sm font-bold text-gray-900 mb-1">Minimum Approvals to Show as Ready</label>
                                                        <p className="text-xs text-gray-500 mb-4">
                                                            A candidate submission needs at least this many expert approval votes before it is highlighted as "ready to merge" in the New Dataset queue.
                                                        </p>
                                                        <div className="flex items-center gap-4">
                                                            <input
                                                                type="number"
                                                                min={1}
                                                                max={20}
                                                                value={settings.minApprovalsToMerge}
                                                                onChange={e => update('minApprovalsToMerge', parseInt(e.target.value) || 1)}
                                                                className="w-24 px-4 py-2 bg-white border border-line rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary text-center font-bold text-lg"
                                                            />
                                                            <span className="text-sm font-medium text-gray-600">approval votes</span>
                                                        </div>
                                                    </div>
                                                </div>
                                            </div>

                                            {/* Min rejections to flag */}
                                            <div className="bg-gray-50 rounded-xl p-6 border border-line">
                                                <div className="flex items-start gap-4">
                                                    <ThumbsDown className="w-5 h-5 text-red-600 mt-1 flex-shrink-0" />
                                                    <div className="flex-1">
                                                        <label className="block text-sm font-bold text-gray-900 mb-1">Minimum Rejections to Flag for Review</label>
                                                        <p className="text-xs text-gray-500 mb-4">
                                                            A candidate submission with at least this many rejection votes is flagged in the New Dataset queue as "needs review" before merging.
                                                        </p>
                                                        <div className="flex items-center gap-4">
                                                            <input
                                                                type="number"
                                                                min={1}
                                                                max={20}
                                                                value={settings.minRejectionsToFlag}
                                                                onChange={e => update('minRejectionsToFlag', parseInt(e.target.value) || 1)}
                                                                className="w-24 px-4 py-2 bg-white border border-line rounded-lg focus:outline-none focus:ring-2 focus:ring-primary/20 focus:border-primary text-center font-bold text-lg"
                                                            />
                                                            <span className="text-sm font-medium text-gray-600">rejection votes</span>
                                                        </div>
                                                    </div>
                                                </div>
                                            </div>
                                        </div>
                                    )}

                                    {/* Security Tab */}
                                    {activeTab === 'security' && (
                                        <div className="space-y-8">
                                            <div className="border-b border-line pb-6">
                                                <h2 className="text-2xl font-bold text-gray-900 mb-1">Admin Security</h2>
                                                <p className="text-gray-500 text-sm">Authentication and access security for the admin console.</p>
                                            </div>

                                            <div className="space-y-4">
                                                <div className="flex items-start gap-4 p-5 bg-blue-50 border border-blue-100 rounded-xl">
                                                    <Lock className="w-5 h-5 text-blue-600 flex-shrink-0 mt-0.5" />
                                                    <div>
                                                        <h4 className="text-sm font-bold text-blue-900 mb-1">Password Management</h4>
                                                        <p className="text-xs text-blue-700 leading-relaxed">
                                                            Admin passwords are managed through <strong>AWS Cognito</strong>. To change your password, use the Forgot Password flow on the login page, or contact your system administrator to reset it via the AWS Cognito console.
                                                        </p>
                                                    </div>
                                                </div>

                                                <div className="flex items-start gap-4 p-5 bg-blue-50 border border-blue-100 rounded-xl">
                                                    <Shield className="w-5 h-5 text-blue-600 flex-shrink-0 mt-0.5" />
                                                    <div>
                                                        <h4 className="text-sm font-bold text-blue-900 mb-1">Two-Factor Authentication (2FA)</h4>
                                                        <p className="text-xs text-blue-700 leading-relaxed">
                                                            2FA for admin accounts is configured through the AWS Cognito User Pool settings. Contact your system administrator to enable MFA for your account.
                                                        </p>
                                                    </div>
                                                </div>

                                                <div className="flex items-start gap-4 p-5 bg-green-50 border border-green-100 rounded-xl">
                                                    <CheckCircle className="w-5 h-5 text-green-600 flex-shrink-0 mt-0.5" />
                                                    <div>
                                                        <h4 className="text-sm font-bold text-green-900 mb-1">Session Security</h4>
                                                        <p className="text-xs text-green-700 leading-relaxed">
                                                            Admin sessions use short-lived JWT tokens issued by AWS Cognito and are automatically refreshed. All API requests require a valid token — unauthenticated requests are rejected at the API Gateway level.
                                                        </p>
                                                    </div>
                                                </div>
                                            </div>
                                        </div>
                                    )}

                                    {/* Save button — hidden on Security tab */}
                                    {activeTab !== 'security' && (
                                        <div className="mt-8 pt-8 border-t border-line flex items-center justify-end gap-4">
                                            {saveStatus === 'success' && (
                                                <span className="flex items-center gap-2 text-sm font-semibold text-green-600">
                                                    <CheckCircle className="w-4 h-4" /> Saved successfully
                                                </span>
                                            )}
                                            {saveStatus === 'error' && (
                                                <span className="flex items-center gap-2 text-sm font-semibold text-red-500">
                                                    <AlertTriangle className="w-4 h-4" /> Failed to save
                                                </span>
                                            )}
                                            <button
                                                onClick={handleSave}
                                                disabled={isSaving}
                                                className="flex items-center gap-2 px-6 py-3 bg-primary text-white rounded-xl hover:bg-primary/90 transition-all shadow-lg shadow-primary/20 font-bold uppercase tracking-wide disabled:opacity-70 text-sm"
                                            >
                                                {isSaving ? <Loader2 className="w-4 h-4 animate-spin" /> : <Save className="w-4 h-4" />}
                                                Save Changes
                                            </button>
                                        </div>
                                    )}
                                </>
                            )}
                        </div>
                    </main>
                </div>
            </div>
        </ProtectedRoute>
    );
}
