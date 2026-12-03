import { Submission, Comment, Stats, Candidate, VerificationRequest, DatasetPendingItem } from '@/types/api';
import { fetchAuthSession } from 'aws-amplify/auth';

const API_BASE_URL = process.env.NEXT_PUBLIC_API_URL || '';

// --- Auth Helper ---
async function getAuthToken(): Promise<string | null> {
    try {
        const session = await fetchAuthSession();
        return session.tokens?.idToken?.toString() || null;
    } catch {
        return null;
    }
}

async function authHeaders(): Promise<Record<string, string>> {
    const token = await getAuthToken();
    const headers: Record<string, string> = { 'Content-Type': 'application/json' };
    if (token) {
        headers['Authorization'] = token;
    }
    return headers;
}

// System Settings Types
export interface SystemSettings {
    autoHideReportCount: number;
    bannedKeywords: string;
}

// Fetch System Settings
export async function fetchSettings(): Promise<SystemSettings> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/settings`, { headers });
        if (!response.ok) throw new Error('Failed to fetch settings');
        return await response.json();
    } catch (error) {
        console.error('Error fetching settings:', error);
        return {
            autoHideReportCount: 5,
            bannedKeywords: '',
        };
    }
}

// Update System Settings
export async function saveSettings(settings: Partial<SystemSettings>): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/settings`, {
            method: 'PUT',
            headers,
            body: JSON.stringify(settings),
        });
        return response.ok;
    } catch (error) {
        console.error('Error saving settings:', error);
        return false;
    }
}

// Fetch all submissions
export async function fetchSubmissions(): Promise<Submission[]> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/expert/submissions`, { headers });
        if (!response.ok) throw new Error('Failed to fetch submissions');
        const data = await response.json();
        return data.submissions || [];
    } catch (error) {
        console.error('Error fetching submissions:', error);
        return [];
    }
}

// Fetch verification candidates
export async function fetchCandidates(): Promise<Candidate[]> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/expert/verification/candidates`, { headers });
        if (!response.ok) throw new Error('Failed to fetch candidates');
        const data = await response.json();
        return data.candidates || [];
    } catch (error) {
        console.error('Error fetching candidates:', error);
        return [];
    }
}

// Approve a candidate
export async function approveCandidate(submissionId: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/expert/verification/approve`, {
            method: 'POST',
            headers,
            body: JSON.stringify({ submission_id: submissionId }),
        });
        return response.ok;
    } catch (error) {
        console.error('Error approving candidate:', error);
        return false;
    }
}

// Reject a candidate
export async function rejectCandidate(submissionId: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/expert/verification/reject`, {
            method: 'POST',
            headers,
            body: JSON.stringify({ submission_id: submissionId }),
        });
        return response.ok;
    } catch (error) {
        console.error('Error rejecting candidate:', error);
        return false;
    }
}

// Delete a submission (admin only)
export async function deleteSubmission(submissionId: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/submit/${submissionId}`, {
            method: 'DELETE',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error deleting submission:', error);
        return false;
    }
}

// Delete a comment (admin only)
export async function deleteComment(commentId: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/comments/${commentId}`, {
            method: 'DELETE',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error deleting comment:', error);
        return false;
    }
}

// Calculate dashboard statistics
export async function fetchStats(): Promise<Stats> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/stats`, { headers });
        if (!response.ok) throw new Error('Failed to fetch stats');
        return await response.json();
    } catch (error) {
        console.error('Error fetching stats:', error);
        return {
            trainingQueue: 0,
            activeExperts: 0,
            flagged: 0,
            totalIds: 0,
            reported: 0,
            verifiedSubmissions: 0,
            datasetSamples: 0,
            pendingVerifications: 0,
            rejectedSubmissions: 0,
            expertTips: 0,
        };
    }
}

// User Management Functions

// Fetch all users
export async function fetchUsers(): Promise<import('@/types/api').User[]> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/users`, { headers });
        if (!response.ok) throw new Error('Failed to fetch users');
        const data = await response.json();
        return data.users || [];
    } catch (error) {
        console.error('Error fetching users:', error);
        return [];
    }
}

// Update user role
export async function updateUserRole(username: string, role: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/users/role`, {
            method: 'PUT',
            headers,
            body: JSON.stringify({ username, role }),
        });
        return response.ok;
    } catch (error) {
        console.error('Error updating user role:', error);
        return false;
    }
}

// Disable user
export async function disableUser(username: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/users/${username}/disable`, {
            method: 'POST',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error disabling user:', error);
        return false;
    }
}

// Enable user
export async function enableUser(username: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/users/${username}/enable`, {
            method: 'POST',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error enabling user:', error);
        return false;
    }
}

export async function banUser(username: string, days: number, reason: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/users/${username}/ban`, {
            method: 'POST',
            headers,
            body: JSON.stringify({ days, reason }),
        });
        return response.ok;
    } catch (error) {
        console.error('Error banning user:', error);
        return false;
    }
}

export async function unbanUser(username: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/users/${username}/unban`, {
            method: 'POST',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error unbanning user:', error);
        return false;
    }
}

// Delete user
export async function deleteUser(username: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/users/${username}`, {
            method: 'DELETE',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error deleting user:', error);
        return false;
    }
}

// Verification Management Functions

// Fetch pending verification requests
export async function fetchPendingVerifications(): Promise<VerificationRequest[]> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/verifications/pending`, { headers });
        if (!response.ok) throw new Error('Failed to fetch verifications');
        const data = await response.json();
        return data.verifications || [];
    } catch (error) {
        console.error('Error fetching verifications:', error);
        return [];
    }
}

// Approve verification request
export async function approveVerification(verificationId: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/verifications/${verificationId}/approve`, {
            method: 'PUT',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error approving verification:', error);
        return false;
    }
}

// Reject verification request
export async function rejectVerification(verificationId: string, reason: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/verifications/${verificationId}/reject`, {
            method: 'PUT',
            headers,
            body: JSON.stringify({ reason }),
        });
        return response.ok;
    } catch (error) {
        console.error('Error rejecting verification:', error);
        return false;
    }
}

// Analytics Types & Functions
export interface AnalyticsOverview {
    total_users: number;
    total_posts: number;
    total_comments: number;
    posts_today: number;
    posts_this_week: number;
    posts_this_month: number;
    signups_over_time: Array<{ date: string; count: number }>;
    time_spikes?: Array<{ hour: string; label: string; count: number }>;
    user_demographics?: {
        role_distribution: Array<{ role: string; count: number }>;
        activity_tiers: Array<{ tier: string; count: number }>;
    };
}

export interface AnalyticsModeration {
    reported_pending: number;
    flagged_awaiting_edit: number;
    reports_over_time: Array<{ date: string; count: number }>;
    top_reported_users: Array<{ user_id: string; username: string | null; email: string | null; photo_url: string | null; cognito_username: string | null; report_count: number; posts_removed: number }>;
}

export interface AiAccuracyMetrics {
    overall_accuracy: number;
    total_validations: number;
    high_confidence_accuracy: number;
    mismatches_reported: number;
    calibration_brackets: Array<{
        bracket: string;
        sample_count: number;
        accuracy_rate: number;
    }>;
    species_performance: Array<{
        species: string;
        common_name?: string;
        total_scans: number;
        correct_count: number;
        accuracy_rate: number;
    }>;
    recent_feedback: Array<{
        id: string;
        timestamp: string;
        species: string;
        confidence: number;
        is_correct: boolean;
    }>;
}

export interface AnalyticsData {
    overview: AnalyticsOverview;
    moderation: AnalyticsModeration;
    dataset?: import('@/types/api').DatasetStats;
    ai_accuracy?: AiAccuracyMetrics | null;
}

export async function fetchAnalytics(): Promise<AnalyticsData> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/analytics`, { headers });
        if (!response.ok) throw new Error('Failed to fetch analytics');
        return await response.json();
    } catch (error) {
        console.error('Error fetching analytics:', error);
        return {
            overview: {
                total_users: 0,
                total_posts: 0,
                total_comments: 0,
                posts_today: 0,
                posts_this_week: 0,
                posts_this_month: 0,
                signups_over_time: [],
            },
            moderation: {
                reported_pending: 0,
                flagged_awaiting_edit: 0,
                reports_over_time: [],
                top_reported_users: [],
            },
            ai_accuracy: null,
        };
    }
}

// User Activity
export interface UserActivity {
    profile: {
        user_id: string;
        name: string;
        username: string;
        bio: string;
        profile_picture_url: string | null;
        is_expert: boolean;
    };
    posts: Array<{
        submission_id: string;
        notes: string;
        image_url: string;
        status: string;
        timestamp: string;
        post_type: string;
    }>;
}

export async function fetchUserActivity(userId: string): Promise<UserActivity | null> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/api/users/${userId}`, { headers });
        if (!response.ok) throw new Error('Failed to fetch user activity');
        return await response.json();
    } catch (error) {
        console.error('Error fetching user activity:', error);
        return null;
    }
}

// Plant Database Types & Functions
export interface PlantInfo {
    scientific_name: string;
    common_name: string;
    common_names?: string[];
    toxic_level: string;
    danger_level: string;
    is_dangerous: boolean;
    description: string;
    how_toxic: string;
    toxicity_source?: string;
    symptoms?: string;
    first_aid?: string;
    primary_uses: string;
    edibility_status: string;
    family: string;
    image_references: string[];
}

export type PlantPayload = Omit<PlantInfo, 'common_names'> & {
    common_names?: string[];
};

export interface PlantListResponse {
    plants: PlantInfo[];
    total: number;
    page: number;
    limit: number;
    total_pages: number;
}

export async function fetchPlants(
    query?: string,
    toxicity?: string,
    page: number = 1,
    limit: number = 50
): Promise<PlantListResponse> {
    try {
        const headers = await authHeaders();
        const params = new URLSearchParams({ page: String(page), limit: String(limit) });
        if (query) params.set('q', query);
        if (toxicity) params.set('toxicity', toxicity);
        const response = await fetch(`${API_BASE_URL}/admin/plants?${params}`, { headers });
        if (!response.ok) throw new Error('Failed to fetch plants');
        return await response.json();
    } catch (error) {
        console.error('Error fetching plants:', error);
        return { plants: [], total: 0, page: 1, limit: 50, total_pages: 0 };
    }
}

export async function createPlant(payload: PlantPayload): Promise<PlantInfo | null> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/plants`, {
            method: 'POST',
            headers: { ...headers, 'Content-Type': 'application/json' },
            body: JSON.stringify(payload),
        });
        if (!response.ok) throw new Error('Failed to create plant');
        const data = await response.json();
        return data.plant ?? null;
    } catch (error) {
        console.error('Error creating plant:', error);
        return null;
    }
}

export async function updatePlant(originalScientificName: string, payload: PlantPayload): Promise<PlantInfo | null> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/plants/${encodeURIComponent(originalScientificName)}`, {
            method: 'PUT',
            headers: { ...headers, 'Content-Type': 'application/json' },
            body: JSON.stringify(payload),
        });
        if (!response.ok) throw new Error('Failed to update plant');
        const data = await response.json();
        return data.plant ?? null;
    } catch (error) {
        console.error('Error updating plant:', error);
        return null;
    }
}

export async function deletePlant(scientificName: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const response = await fetch(`${API_BASE_URL}/admin/plants/${encodeURIComponent(scientificName)}`, {
            method: 'DELETE',
            headers,
        });
        return response.ok;
    } catch (error) {
        console.error('Error deleting plant:', error);
        return false;
    }
}

// Dataset Merge Functions

// Fetch expert-approved items pending admin merge
export async function fetchPendingDataset(): Promise<DatasetPendingItem[]> {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/dataset/pending`, { headers });
        const data = await res.json();
        return data.items || [];
    } catch (error) {
        console.error('Error fetching pending dataset items:', error);
        return [];
    }
}

// Merge an expert-approved submission to the dataset folder
export async function mergeToDataset(submissionId: string, scientificName: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/dataset/merge`, {
            method: 'POST',
            headers: { ...headers, 'Content-Type': 'application/json' },
            body: JSON.stringify({ submission_id: submissionId, scientific_name: scientificName }),
        });
        return res.ok;
    } catch (error) {
        console.error('Error merging to dataset:', error);
        return false;
    }
}

// Reject an expert-approved submission from dataset
export async function rejectFromDataset(submissionId: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/dataset/reject`, {
            method: 'POST',
            headers: { ...headers, 'Content-Type': 'application/json' },
            body: JSON.stringify({ submission_id: submissionId }),
        });
        return res.ok;
    } catch (error) {
        console.error('Error rejecting from dataset:', error);
        return false;
    }
}

// Fetch merged dataset items
export async function fetchMergedDataset(): Promise<{ items: DatasetPendingItem[], folders: Record<string, DatasetPendingItem[]>, total_images: number, total_folders: number }> {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/dataset/merged`, { headers });
        const data = await res.json();
        return {
            items: data.items || [],
            folders: data.folders || {},
            total_images: data.total_images || 0,
            total_folders: data.total_folders || 0,
        };
    } catch (error) {
        console.error('Error fetching merged dataset:', error);
        return { items: [], folders: {}, total_images: 0, total_folders: 0 };
    }
}

// Fetch admin audit logs
export async function fetchAdminLogs(limit = 50, cursor?: string): Promise<{ logs: import('@/types/api').AdminLog[]; next_cursor: string | null }> {
    try {
        const headers = await authHeaders();
        const params = new URLSearchParams({ limit: String(limit) });
        if (cursor) params.set('cursor', cursor);
        const res = await fetch(`${API_BASE_URL}/admin/logs?${params}`, { headers });
        if (!res.ok) throw new Error('Failed to fetch logs');
        return await res.json();
    } catch (error) {
        console.error('Error fetching admin logs:', error);
        return { logs: [], next_cursor: null };
    }
}

// Delete an image from the dataset
export async function deleteFromDataset(submissionId: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/dataset/delete`, {
            method: 'POST',
            headers: { ...headers, 'Content-Type': 'application/json' },
            body: JSON.stringify({ submission_id: submissionId }),
        });
        return res.ok;
    } catch (error) {
        console.error('Error deleting from dataset:', error);
        return false;
    }
}

// Delete an entire folder from the dataset
export async function deleteFolderFromDataset(folderName: string): Promise<boolean> {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/dataset/delete`, {
            method: 'POST',
            headers: { ...headers, 'Content-Type': 'application/json' },
            body: JSON.stringify({ folder_name: folderName }),
        });
        return res.ok;
    } catch (error) {
        console.error('Error deleting folder from dataset:', error);
        return false;
    }
}

// Report Fetchers

export async function fetchExpertActivityReport() {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/reports/expert-activity`, { headers });
        if (!res.ok) throw new Error('Failed to fetch expert activity report');
        return await res.json();
    } catch (error) {
        console.error('Error fetching expert activity report:', error);
        return { expert_activity: [], total_reviewers: 0, total_reviews: 0 };
    }
}

export async function fetchDatasetQualityReport() {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/reports/dataset-quality`, { headers });
        if (!res.ok) throw new Error('Failed to fetch dataset quality report');
        return await res.json();
    } catch (error) {
        console.error('Error fetching dataset quality report:', error);
        return { growth_timeline: [], total_merged: 0, total_rejected: 0, merge_rate: 0, class_distribution: [], imbalance_warning: false, species_count: 0 };
    }
}

export async function fetchModerationEfficiencyReport() {
    try {
        const headers = await authHeaders();
        const res = await fetch(`${API_BASE_URL}/admin/reports/moderation-efficiency`, { headers });
        if (!res.ok) throw new Error('Failed to fetch moderation efficiency report');
        return await res.json();
    } catch (error) {
        console.error('Error fetching moderation efficiency report:', error);
        return {
            total_reported: 0,
            avg_resolution_hours: null,
            median_resolution_hours: null,
            outcomes: { dismissed: 0, flagged_for_edit: 0, permanently_deleted: 0, pending: 0 },
            appeal_outcomes: {
                resolved_verified: 0,
                resolved_deleted: 0,
                resolved_flagged_for_edit: 0,
                still_active: 0,
            },
            resolve_rate: 0,
        };
    }
}

export async function fetchSubmissionsExportData(startDate?: string, endDate?: string) {
    try {
        const headers = await authHeaders();
        const params = new URLSearchParams();
        if (startDate) params.set('start_date', startDate);
        if (endDate) params.set('end_date', endDate);
        const url = `${API_BASE_URL}/admin/reports/export/submissions${params.toString() ? '?' + params.toString() : ''}`;
        const res = await fetch(url, { headers });
        if (!res.ok) throw new Error('Failed to fetch submissions export');
        return await res.json();
    } catch (error) {
        console.error('Error fetching submissions export:', error);
        return { submissions: [], total_count: 0 };
    }
}

export async function fetchAuditLogsExportData(startDate?: string, endDate?: string, adminId?: string) {
    try {
        const headers = await authHeaders();
        const params = new URLSearchParams();
        if (startDate) params.set('start_date', startDate);
        if (endDate) params.set('end_date', endDate);
        if (adminId) params.set('admin_id', adminId);
        const url = `${API_BASE_URL}/admin/reports/export/audit-logs${params.toString() ? '?' + params.toString() : ''}`;
        const res = await fetch(url, { headers });
        if (!res.ok) throw new Error('Failed to fetch audit logs export');
        return await res.json();
    } catch (error) {
        console.error('Error fetching audit logs export:', error);
        return { logs: [], total_count: 0 };
    }
}

// Export Helpers

export function downloadCSV(data: Record<string, unknown>[], filename: string): void {
    if (!data.length) return;
    const headers = Object.keys(data[0]);
    const escape = (v: unknown) => {
        const s = v == null ? '' : String(v).replace(/"/g, '""');
        return s.includes(',') || s.includes('\n') || s.includes('"') ? `"${s}"` : s;
    };
    const rows = [
        headers.join(','),
        ...data.map(row => headers.map(h => escape(row[h])).join(',')),
    ];
    const blob = new Blob([rows.join('\n')], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    URL.revokeObjectURL(url);
}

export async function exportToPDF(filename: string): Promise<void> {
    const { default: jsPDF } = await import('jspdf');

    const [stats, analytics, expertActivity, datasetQuality, modEfficiency] = await Promise.all([
        fetchStats(),
        fetchAnalytics(),
        fetchExpertActivityReport(),
        fetchDatasetQualityReport(),
        fetchModerationEfficiencyReport(),
    ]);

    const pdf = new jsPDF({ orientation: 'portrait', unit: 'mm', format: 'a4' });
    const W = pdf.internal.pageSize.getWidth();   // 210mm
    const H = pdf.internal.pageSize.getHeight();  // 297mm
    const MARGIN = 18;
    const COL = W - MARGIN * 2;
    const PRIMARY = [45, 106, 79] as [number, number, number];   // #2D6A4F
    const DARK    = [30, 41, 59] as [number, number, number];    // slate-800
    const MUTED   = [100, 116, 139] as [number, number, number]; // slate-500
    const LIGHT   = [248, 250, 252] as [number, number, number]; // slate-50
    const now = new Date();
    const dateStr = now.toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric' });

    let y = 0;

    function newPage() {
        pdf.addPage();
        y = MARGIN;
        // Footer on each page
        pdf.setFontSize(8);
        pdf.setTextColor(...MUTED);
        pdf.text('PlanToxiFind Admin Report — Confidential', MARGIN, H - 8);
        pdf.text(`Generated ${dateStr}`, W - MARGIN, H - 8, { align: 'right' });
    }

    function checkPageBreak(needed = 20) {
        if (y + needed > H - 20) newPage();
    }

    function sectionTitle(title: string) {
        checkPageBreak(18);
        y += 6;
        pdf.setFillColor(...PRIMARY);
        pdf.rect(MARGIN, y, COL, 8, 'F');
        pdf.setFontSize(10);
        pdf.setTextColor(255, 255, 255);
        pdf.setFont('helvetica', 'bold');
        pdf.text(title.toUpperCase(), MARGIN + 4, y + 5.5);
        y += 12;
        pdf.setFont('helvetica', 'normal');
    }

    function statRow(label: string, value: string, highlight = false) {
        checkPageBreak(9);
        if (highlight) {
            pdf.setFillColor(...LIGHT);
            pdf.rect(MARGIN, y - 1, COL, 8, 'F');
        }
        pdf.setFontSize(9);
        pdf.setTextColor(...MUTED);
        pdf.setFont('helvetica', 'normal');
        pdf.text(label, MARGIN + 2, y + 4);
        pdf.setTextColor(...DARK);
        pdf.setFont('helvetica', 'bold');
        pdf.text(value, W - MARGIN - 2, y + 4, { align: 'right' });
        pdf.setDrawColor(220, 220, 220);
        pdf.line(MARGIN, y + 7, W - MARGIN, y + 7);
        y += 8;
        pdf.setFont('helvetica', 'normal');
    }

    function tableHeader(cols: { label: string; width: number }[]) {
        pdf.setFillColor(...PRIMARY);
        pdf.rect(MARGIN, y, COL, 7, 'F');
        pdf.setFontSize(8);
        pdf.setTextColor(255, 255, 255);
        pdf.setFont('helvetica', 'bold');
        let x = MARGIN + 2;
        for (const col of cols) {
            pdf.text(col.label, x, y + 4.5);
            x += col.width;
        }
        y += 7;
        pdf.setFont('helvetica', 'normal');
    }

    function tableRow(cols: { value: string; width: number }[], rowIndex: number) {
        checkPageBreak(7);
        if (rowIndex % 2 === 0) {
            pdf.setFillColor(...LIGHT);
            pdf.rect(MARGIN, y, COL, 6, 'F');
        }
        pdf.setFontSize(8);
        pdf.setTextColor(...DARK);
        let x = MARGIN + 2;
        for (const col of cols) {
            const text = String(col.value ?? '—').substring(0, 35);
            pdf.text(text, x, y + 4);
            x += col.width;
        }
        y += 6;
    }

    // COVER PAGE
    pdf.setFillColor(...PRIMARY);
    pdf.rect(0, 0, W, 60, 'F');

    pdf.setFontSize(26);
    pdf.setTextColor(255, 255, 255);
    pdf.setFont('helvetica', 'bold');
    pdf.text('PlanToxiFind', MARGIN, 28);
    pdf.setFontSize(13);
    pdf.setFont('helvetica', 'normal');
    pdf.text('Admin System Report', MARGIN, 38);

    pdf.setFontSize(9);
    pdf.setTextColor(200, 230, 215);
    pdf.text(`Generated on ${dateStr}`, MARGIN, 50);
    pdf.text('Confidential — For Internal Use Only', MARGIN, 56);

    y = 74;
    pdf.setFontSize(10);
    pdf.setTextColor(...MUTED);
    pdf.setFont('helvetica', 'normal');
    pdf.text('This report contains system statistics, expert activity, dataset quality metrics,', MARGIN, y);
    y += 6;
    pdf.text('and moderation efficiency data for PlanToxiFind.', MARGIN, y);

    // Footer on cover
    pdf.setFontSize(8);
    pdf.setTextColor(...MUTED);
    pdf.text('PlanToxiFind Admin Report — Confidential', MARGIN, H - 8);
    pdf.text(`Generated ${dateStr}`, W - MARGIN, H - 8, { align: 'right' });

    // PAGE 2: SYSTEM OVERVIEW
    newPage();
    sectionTitle('System Overview');

    statRow('Total Posts', String(stats.totalIds), true);
    statRow('Expert-Verified Posts', String(stats.verifiedSubmissions));
    statRow('Active Posts (Pending Review)', String(stats.flagged), true);
    statRow('Expert Tips (Educational)', String(stats.expertTips ?? 0));
    statRow('Dataset Candidates', String(stats.trainingQueue), true);
    statRow('Merged to Dataset', String(stats.datasetSamples));
    statRow('Active Experts', String(stats.activeExperts), true);
    statRow('Expert Applications Pending', String(stats.pendingVerifications));
    statRow('Reported Posts', String(stats.reported), true);
    statRow('Rejected Submissions', String(stats.rejectedSubmissions ?? 0));

    y += 6;
    sectionTitle('Submission Pipeline');
    const totalReviewed = (stats.verifiedSubmissions ?? 0) + (stats.rejectedSubmissions ?? 0);
    const approvalRate = totalReviewed > 0 ? Math.round(stats.verifiedSubmissions / totalReviewed * 100) : 0;
    const rejectionRate = totalReviewed > 0 ? Math.round((stats.rejectedSubmissions ?? 0) / totalReviewed * 100) : 0;
    statRow('Approval Rate', `${approvalRate}%`, true);
    statRow('Rejection Rate', `${rejectionRate}%`);
    statRow('Avg Review Time', analytics?.dataset?.avg_review_hours != null ? `${analytics.dataset.avg_review_hours} hrs` : '—', true);
    statRow('Expert Consensus Rate', analytics?.dataset?.consensus_rate != null ? `${analytics.dataset.consensus_rate}%` : '—');

    // PAGE 3: EXPERT ACTIVITY
    newPage();
    sectionTitle('Expert Activity');

    pdf.setFontSize(9);
    pdf.setTextColor(...MUTED);
    pdf.text(`Total Reviewers: ${expertActivity?.total_reviewers ?? 0}   Total Reviews: ${expertActivity?.total_reviews ?? 0}`, MARGIN, y);
    y += 8;

    const expertCols = [
        { label: 'Expert ID', width: 60 },
        { label: 'Reviews', width: 24 },
        { label: 'Avg Time (hrs)', width: 32 },
        { label: 'Last Active', width: 38 },
        { label: 'Verified', width: 20 },
        { label: 'Rejected', width: 20 },
    ];
    tableHeader(expertCols);

    const experts = expertActivity?.expert_activity ?? [];
    experts.forEach((e: any, i: number) => {
        tableRow([
            { value: e.expert_id, width: 60 },
            { value: String(e.review_count), width: 24 },
            { value: e.avg_review_hours != null ? String(e.avg_review_hours) : '—', width: 32 },
            { value: e.last_review_date ? new Date(e.last_review_date).toLocaleDateString() : '—', width: 38 },
            { value: String(e.status_counts?.VERIFIED ?? 0), width: 20 },
            { value: String(e.status_counts?.REJECTED ?? 0), width: 20 },
        ], i);
    });

    if (!experts.length) {
        pdf.setFontSize(9);
        pdf.setTextColor(...MUTED);
        pdf.text('No expert review data available.', MARGIN + 2, y + 4);
        y += 8;
    }

    // PAGE 4: DATASET QUALITY
    newPage();
    sectionTitle('Dataset Quality');

    statRow('Total Merged', String(datasetQuality?.total_merged ?? 0), true);
    statRow('Total Rejected', String(datasetQuality?.total_rejected ?? 0));
    statRow('Merge Rate', `${datasetQuality?.merge_rate ?? 0}%`, true);
    statRow('Species Count', String(datasetQuality?.species_count ?? 0));
    if (datasetQuality?.imbalance_warning) {
        y += 4;
        pdf.setFillColor(254, 243, 199);
        pdf.rect(MARGIN, y, COL, 8, 'F');
        pdf.setFontSize(8);
        pdf.setTextColor(146, 64, 14);
        pdf.text('Warning: Class imbalance detected — top species has 3x more samples than the least represented.', MARGIN + 3, y + 5);
        y += 12;
    }

    y += 4;
    sectionTitle('Species Distribution (Top 10)');

    const distCols = [
        { label: 'Species', width: 100 },
        { label: 'Samples', width: 30 },
        { label: 'Share (%)', width: 30 },
    ];
    tableHeader(distCols);

    const dist = (datasetQuality?.class_distribution ?? []).slice(0, 10);
    dist.forEach((cls: any, i: number) => {
        tableRow([
            { value: cls.species?.replace(/_/g, ' ') ?? '—', width: 100 },
            { value: String(cls.count), width: 30 },
            { value: `${cls.percentage}%`, width: 30 },
        ], i);
    });

    // PAGE 5: MODERATION EFFICIENCY
    newPage();
    sectionTitle('Moderation Efficiency');

    statRow('Total Reported Posts', String(modEfficiency?.total_reported ?? 0), true);
    statRow('Average Resolution Time', modEfficiency?.avg_resolution_hours != null ? `${modEfficiency.avg_resolution_hours} hrs` : '—');
    statRow('Median Resolution Time', modEfficiency?.median_resolution_hours != null ? `${modEfficiency.median_resolution_hours} hrs` : '—', true);
    statRow('Overall Resolve Rate', `${modEfficiency?.resolve_rate ?? 0}%`);

    y += 6;
    sectionTitle('Appeal Outcomes');

    const outcomes = modEfficiency?.appeal_outcomes ?? {};
    statRow('Cleared', String(outcomes.resolved_verified ?? 0), true);
    statRow('Flagged for Edit', String(outcomes.resolved_flagged_for_edit ?? 0));
    statRow('Removed', String(outcomes.resolved_deleted ?? 0), true);
    statRow('Pending', String(outcomes.still_active ?? 0));

    // PAGE 6: USER ACTIVITY SUMMARY
    newPage();
    sectionTitle('User Activity Summary (Last 30 Days)');

    statRow('Total Users', String(analytics?.overview?.total_users ?? 0), true);
    statRow('Total Posts', String(analytics?.overview?.total_posts ?? 0));
    statRow('Total Comments', String(analytics?.overview?.total_comments ?? 0), true);
    statRow('Posts Today', String(analytics?.overview?.posts_today ?? 0));
    statRow('Posts This Week', String(analytics?.overview?.posts_this_week ?? 0), true);
    statRow('Posts This Month', String(analytics?.overview?.posts_this_month ?? 0));

    y += 6;
    sectionTitle('Top Reported Users');
    const topUsers = analytics?.moderation?.top_reported_users ?? [];
    if (topUsers.length) {
        const userCols = [
            { label: 'Email', width: 80 },
            { label: 'Reports', width: 30 },
            { label: 'Posts Removed', width: 40 },
        ];
        tableHeader(userCols);
        topUsers.forEach((u: any, i: number) => {
            tableRow([
                { value: u.email ?? u.user_id, width: 80 },
                { value: String(u.report_count ?? 0), width: 30 },
                { value: String(u.posts_removed ?? 0), width: 40 },
            ], i);
        });
    } else {
        pdf.setFontSize(9);
        pdf.setTextColor(...MUTED);
        pdf.text('No reported users.', MARGIN + 2, y + 4);
    }

    pdf.save(filename);
}
