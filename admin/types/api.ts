// API Types
export interface Submission {
    submission_id: string;
    user_id: string;
    image_url: string;
    notes: string;
    location: string;
    timestamp: string;
    status: 'PENDING' | 'CANDIDATE' | 'VERIFIED' | 'REJECTED' | 'FLAGGED' | 'EXPERT_APPROVED' | 'MERGED_TO_DATASET' | 'DATASET_REJECTED';
    final_label?: string;
    is_in_training_batch?: boolean;
}

export interface Comment {
    comment_id: string;
    submission_id: string;
    expert_name: string;
    comment_text: string;
    proposed_label?: string;
    endorsements: number;
    timestamp: string;
}

export interface User {
    username: string;
    email: string;
    email_verified: boolean;
    role: 'User' | 'Expert' | 'Admin';
    status: string;
    enabled: boolean;
    created_date: string;
    modified_date: string;
    ban_expires?: string;
    ban_reason?: string;
    ban_days?: number;
}

export interface VerificationRequest {
    verification_id: string;
    user_id: string;
    email: string;
    full_name: string;
    prc_id_number: string;
    prc_id_image_url: string;
    selfie_image_url?: string;
    profession: string;
    status: 'PENDING' | 'APPROVED' | 'REJECTED';
    submitted_at: string;
    reviewed_at?: string;
    reviewed_by?: string;
    rejection_reason?: string;
}

export interface Stats {
    trainingQueue: number;
    activeExperts: number;
    flagged: number;
    totalIds: number;
    reported: number;
    verifiedSubmissions: number;
    datasetSamples: number;
    pendingVerifications: number;
    rejectedSubmissions: number;
    expertTips: number;
}

export interface AdminLog {
    log_id: string;
    admin_id: string;
    admin_email: string;
    action: string;
    target_type: string;
    target_id: string;
    details: Record<string, unknown>;
    timestamp: string;
}

export interface DatasetComposition {
    species: string;
    count: number;
}

export interface DatasetStats {
    total_samples: number;
    species_count: number;
    composition: DatasetComposition[];
    verified_submissions: number;
    candidate_submissions: number;
    pending_submissions: number;
    avg_review_hours: number;
    consensus_rate: number;
    pending_verifications: number;
}

export interface Candidate extends Submission {
    consensusScore?: number;
    votes?: number;
}

export interface DatasetPendingItem extends Submission {
    dataset_folder?: string;
    dataset_key?: string;
    verification_approvals?: number;
    verification_rejections?: number;
    verification_voters?: string[];
    is_existing_class?: boolean;
    candidate_type?: 'AUGMENTATION' | 'EXPANSION';
    canonical_scientific_name?: string;
    target_dataset_folder?: string;
    is_catalog_verified?: boolean;
    catalog_reference_name?: string;
    // Taxonomy verification (optional; reported by the backend when available)
    gbif_verified?: boolean;
    common_names?: string[];
    expert_review?: {
        expert_id: string;
        verdict: string;
        scientific_name: string;
        common_name: string;
        notes: string;
    };
}
