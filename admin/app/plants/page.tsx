"use client";

import { FormEvent, useEffect, useState, useCallback, useMemo } from "react";
import {
    Search,
    Leaf,
    AlertTriangle,
    ShieldCheck,
    ShieldAlert,
    Loader2,
    RefreshCcw,
    Plus,
    Eye,
    Pencil,
    Trash2,
    X,
} from "lucide-react";
import { createPlant, deletePlant, fetchPlants, PlantInfo, PlantPayload, updatePlant } from "@/lib/api";
import ProtectedRoute from "@/components/ProtectedRoute";
import { toastError, toastSuccess } from "@/components/Toast";

const TOXICITY_COLORS: Record<string, { bg: string; text: string; border: string; label: string }> = {
    safe: { bg: "bg-green-50", text: "text-green-700", border: "border-green-200", label: "Safe" },
    caution: { bg: "bg-orange-50", text: "text-orange-700", border: "border-orange-200", label: "Caution" },
    toxic: { bg: "bg-red-50", text: "text-red-700", border: "border-red-200", label: "Toxic" },
};

const EMPTY_PLANT_FORM: PlantPayload = {
    scientific_name: "",
    common_name: "",
    common_names: [],
    toxic_level: "safe",
    danger_level: "safe",
    is_dangerous: false,
    description: "",
    how_toxic: "",
    toxicity_source: "",
    symptoms: "",
    first_aid: "",
    primary_uses: "",
    edibility_status: "",
    family: "",
    image_references: [],
};

function toPlantPayload(plant?: PlantInfo | null): PlantPayload {
    if (!plant) return { ...EMPTY_PLANT_FORM };
    return {
        scientific_name: plant.scientific_name || "",
        common_name: plant.common_name || "",
        common_names: plant.common_names || [],
        toxic_level: plant.toxic_level || "safe",
        danger_level: plant.danger_level || plant.toxic_level || "safe",
        is_dangerous: Boolean(plant.is_dangerous),
        description: plant.description || "",
        how_toxic: plant.how_toxic || "",
        toxicity_source: plant.toxicity_source || "",
        symptoms: plant.symptoms || "",
        first_aid: plant.first_aid || "",
        primary_uses: plant.primary_uses || "",
        edibility_status: plant.edibility_status || "",
        family: plant.family || "",
        image_references: plant.image_references || [],
    };
}

function normalizePlantPayload(form: PlantPayload): PlantPayload {
    return {
        ...form,
        scientific_name: form.scientific_name.trim(),
        common_name: form.common_name.trim(),
        common_names: (form.common_names || []).map((name) => name.trim()).filter(Boolean),
        toxic_level: form.toxic_level,
        danger_level: form.danger_level || form.toxic_level,
        description: form.description.trim(),
        how_toxic: form.how_toxic.trim(),
        toxicity_source: form.toxicity_source?.trim() || "",
        symptoms: form.symptoms?.trim() || "",
        first_aid: form.first_aid?.trim() || "",
        primary_uses: form.primary_uses.trim(),
        edibility_status: form.edibility_status.trim(),
        family: form.family.trim(),
        image_references: (form.image_references || []).map((url) => url.trim()).filter(Boolean),
    };
}

function ToxicityBadge({ level }: { level: string }) {
    const c = TOXICITY_COLORS[level] || { bg: "bg-gray-50", text: "text-gray-600", border: "border-line", label: level || "Unknown" };
    return (
        <span className={`inline-flex items-center px-2.5 py-0.5 rounded-md text-xs font-semibold ${c.bg} ${c.text} border ${c.border}`}>
            {c.label}
        </span>
    );
}

function PlantImage({
    src,
    alt,
    className = "w-12 h-12",
    iconClassName = "w-5 h-5",
    showMissingLabel = false,
}: {
    src?: string;
    alt: string;
    className?: string;
    iconClassName?: string;
    showMissingLabel?: boolean;
}) {
    const [failed, setFailed] = useState(false);

    if (!src || failed) {
        return (
            <div className={`${className} rounded-lg bg-green-50 border border-green-100 flex flex-col items-center justify-center shrink-0`}>
                <Leaf className={`${iconClassName} text-green-500`} />
                {showMissingLabel && (
                    <span className="mt-0.5 text-[9px] font-semibold uppercase tracking-wide text-green-600">No image</span>
                )}
            </div>
        );
    }

    return (
        <img
            src={src}
            alt={alt}
            className={`${className} rounded-lg object-cover border border-line bg-gray-50 shrink-0`}
            loading="lazy"
            onError={() => setFailed(true)}
        />
    );
}

function ReferenceImageGallery({ plant }: { plant: PlantInfo }) {
    const imageUrls = plant.image_references || [];

    if (imageUrls.length === 0) {
        return null;
    }

    return (
        <div>
            <h3 className="text-xs font-bold text-gray-400 uppercase tracking-widest mb-2">Reference Images</h3>
            <div className="flex gap-3 overflow-x-auto pb-1">
                {imageUrls.map((imageUrl, index) => (
                    <PlantImage
                        key={`${imageUrl}-${index}`}
                        src={imageUrl}
                        alt={`${plant.common_name || plant.scientific_name} reference ${index + 1}`}
                        className="w-32 h-24"
                        iconClassName="w-6 h-6"
                    />
                ))}
            </div>
        </div>
    );
}

function PlantDetailModal({ plant, onClose }: { plant: PlantInfo; onClose: () => void }) {
    const c = TOXICITY_COLORS[plant.toxic_level] || TOXICITY_COLORS.safe;
    const IconComp = plant.toxic_level === "toxic" ? ShieldAlert : plant.toxic_level === "caution" ? AlertTriangle : ShieldCheck;

    return (
        <div className="fixed inset-0 bg-black/40 z-50 flex items-center justify-center p-4" onClick={onClose}>
            <div
                className="bg-white rounded-xl max-w-lg w-full max-h-[85vh] overflow-y-auto shadow-2xl"
                onClick={(e) => e.stopPropagation()}
            >
                {/* Header */}
                <div className="sticky top-0 bg-white border-b border-line px-6 py-4 flex items-center justify-between rounded-t-xl">
                    <div className="flex items-center gap-3">
                        <IconComp className={`w-5 h-5 ${c.text}`} />
                        <div>
                            <h2 className="font-display text-lg font-bold text-gray-900">
                                {plant.common_name || plant.scientific_name}
                            </h2>
                            <p className="text-sm italic text-gray-500">{plant.scientific_name}</p>
                        </div>
                    </div>
                    <button onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors">
                        <X className="w-5 h-5 text-gray-400" />
                    </button>
                </div>

                {/* Content */}
                <div className="px-6 py-5 space-y-5">
                    <ReferenceImageGallery plant={plant} />

                    {/* Toxicity + Family */}
                    <div className="flex items-center gap-3 flex-wrap">
                        <ToxicityBadge level={plant.toxic_level} />
                        {plant.family && (
                            <span className="text-xs text-gray-500 bg-gray-50 px-2.5 py-0.5 rounded-md border border-line">
                                {plant.family}
                            </span>
                        )}
                        {plant.is_dangerous && (
                            <span className="text-xs text-red-600 bg-red-50 px-2.5 py-0.5 rounded-md border border-red-200">
                                Dangerous
                            </span>
                        )}
                    </div>

                    {/* Description */}
                    {plant.description && (
                        <div>
                            <h3 className="text-xs font-bold text-gray-400 uppercase tracking-widest mb-1.5">Description</h3>
                            <p className="text-sm text-gray-700 leading-relaxed">{plant.description}</p>
                        </div>
                    )}

                    {/* How Toxic */}
                    {plant.how_toxic && (
                        <div>
                            <h3 className="text-xs font-bold text-gray-400 uppercase tracking-widest mb-1.5">Toxicity Source</h3>
                            <p className="text-sm text-gray-700">{plant.how_toxic}</p>
                        </div>
                    )}

                    {/* Edibility */}
                    {plant.edibility_status && (
                        <div>
                            <h3 className="text-xs font-bold text-gray-400 uppercase tracking-widest mb-1.5">Edibility</h3>
                            <p className="text-sm text-gray-700">{plant.edibility_status}</p>
                        </div>
                    )}

                    {/* Primary Uses */}
                    {plant.primary_uses && (
                        <div>
                            <h3 className="text-xs font-bold text-gray-400 uppercase tracking-widest mb-1.5">Primary Uses</h3>
                            <p className="text-sm text-gray-700">{plant.primary_uses}</p>
                        </div>
                    )}
                </div>
            </div>
        </div>
    );
}

function PlantFormModal({
    mode,
    plant,
    saving,
    onClose,
    onSave,
}: {
    mode: "create" | "edit";
    plant: PlantInfo | null;
    saving: boolean;
    onClose: () => void;
    onSave: (payload: PlantPayload) => Promise<void>;
}) {
    const [form, setForm] = useState<PlantPayload>(() => toPlantPayload(plant));
    const [commonNamesText, setCommonNamesText] = useState((plant?.common_names || []).join(", "));
    const [imageUrls, setImageUrls] = useState<string[]>(
        plant?.image_references?.length ? plant.image_references : [""]
    );

    function setField<K extends keyof PlantPayload>(field: K, value: PlantPayload[K]) {
        setForm((prev) => ({ ...prev, [field]: value }));
    }

    async function handleSubmit(e: FormEvent) {
        e.preventDefault();
        const payload = normalizePlantPayload({
            ...form,
            common_names: commonNamesText.split(","),
            image_references: imageUrls,
        });

        if (!payload.scientific_name || !payload.common_name || !payload.toxic_level) {
            toastError("Scientific name, common name, and toxicity level are required.");
            return;
        }

        await onSave(payload);
    }

    return (
        <div className="fixed inset-0 bg-black/40 z-50 flex items-center justify-center p-4" onClick={onClose}>
            <form
                className="bg-white rounded-xl max-w-3xl w-full max-h-[90vh] overflow-y-auto shadow-2xl"
                onClick={(e) => e.stopPropagation()}
                onSubmit={handleSubmit}
            >
                <div className="sticky top-0 bg-white border-b border-line px-6 py-4 flex items-center justify-between rounded-t-xl">
                    <div>
                        <h2 className="font-display text-lg font-bold text-gray-900">
                            {mode === "create" ? "Add Plant" : "Edit Plant"}
                        </h2>
                        <p className="text-xs text-gray-500">Update the plant information shown in the database and mobile lookup.</p>
                    </div>
                    <button type="button" onClick={onClose} className="p-1.5 hover:bg-gray-100 rounded-lg transition-colors">
                        <X className="w-5 h-5 text-gray-400" />
                    </button>
                </div>

                <div className="px-6 py-5 space-y-5">
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                        <label className="space-y-1.5">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Scientific Name</span>
                            <input
                                value={form.scientific_name}
                                onChange={(e) => setField("scientific_name", e.target.value)}
                                className="w-full px-3 py-2 border border-line rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                                placeholder="Catharanthus roseus"
                            />
                        </label>
                        <label className="space-y-1.5">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Common Name</span>
                            <input
                                value={form.common_name}
                                onChange={(e) => setField("common_name", e.target.value)}
                                className="w-full px-3 py-2 border border-line rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                                placeholder="Madagascar periwinkle"
                            />
                        </label>
                        <label className="space-y-1.5 md:col-span-2">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Other Common Names</span>
                            <input
                                value={commonNamesText}
                                onChange={(e) => setCommonNamesText(e.target.value)}
                                className="w-full px-3 py-2 border border-line rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                                placeholder="Comma-separated names"
                            />
                        </label>
                        <label className="space-y-1.5">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Toxicity Level</span>
                            <select
                                value={form.toxic_level}
                                onChange={(e) => {
                                    const level = e.target.value;
                                    setForm((prev) => ({
                                        ...prev,
                                        toxic_level: level,
                                        danger_level: prev.danger_level || level,
                                        is_dangerous: level !== "safe",
                                    }));
                                }}
                                className="w-full px-3 py-2 border border-line rounded-lg text-sm bg-white focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                            >
                                <option value="safe">Safe</option>
                                <option value="caution">Caution</option>
                                <option value="toxic">Toxic</option>
                            </select>
                        </label>
                        <label className="space-y-1.5">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Danger Level</span>
                            <select
                                value={form.danger_level}
                                onChange={(e) => setField("danger_level", e.target.value)}
                                className="w-full px-3 py-2 border border-line rounded-lg text-sm bg-white focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                            >
                                <option value="safe">Safe</option>
                                <option value="caution">Caution</option>
                                <option value="toxic">Toxic</option>
                                <option value="unknown">Unknown</option>
                            </select>
                        </label>
                        <label className="space-y-1.5">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Family</span>
                            <input
                                value={form.family}
                                onChange={(e) => setField("family", e.target.value)}
                                className="w-full px-3 py-2 border border-line rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                            />
                        </label>
                        <label className="space-y-1.5">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Edibility</span>
                            <input
                                value={form.edibility_status}
                                onChange={(e) => setField("edibility_status", e.target.value)}
                                className="w-full px-3 py-2 border border-line rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                            />
                        </label>
                    </div>

                    <label className="flex items-center gap-2 text-sm text-gray-700">
                        <input
                            type="checkbox"
                            checked={form.is_dangerous}
                            onChange={(e) => setField("is_dangerous", e.target.checked)}
                            className="rounded border-gray-300 text-green-600 focus:ring-green-500"
                        />
                        Mark as dangerous
                    </label>

                    <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
                        {[
                            ["description", "Description"],
                            ["how_toxic", "Toxicity Notes"],
                            ["toxicity_source", "Toxicity Source"],
                            ["symptoms", "Symptoms"],
                            ["first_aid", "First Aid"],
                            ["primary_uses", "Primary Uses"],
                        ].map(([field, label]) => (
                            <label key={field} className="space-y-1.5">
                                <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">{label}</span>
                                <textarea
                                    value={String(form[field as keyof PlantPayload] || "")}
                                    onChange={(e) => setField(field as keyof PlantPayload, e.target.value as never)}
                                    className="w-full px-3 py-2 border border-line rounded-lg text-sm min-h-[84px] resize-y focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                                />
                            </label>
                        ))}
                    </div>

                    <div>
                        <div className="flex items-center justify-between mb-2">
                            <span className="text-xs font-bold text-gray-500 uppercase tracking-wider">Reference Image URLs</span>
                            <button
                                type="button"
                                onClick={() => setImageUrls((prev) => [...prev, ""])}
                                className="text-xs font-bold text-green-700 hover:text-green-800"
                            >
                                Add image URL
                            </button>
                        </div>
                        <div className="space-y-2">
                            {imageUrls.map((url, index) => (
                                <div key={index} className="flex gap-2">
                                    <input
                                        value={url}
                                        onChange={(e) => setImageUrls((prev) => prev.map((item, i) => i === index ? e.target.value : item))}
                                        className="flex-1 px-3 py-2 border border-line rounded-lg text-sm focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400"
                                        placeholder="https://..."
                                    />
                                    <button
                                        type="button"
                                        onClick={() => setImageUrls((prev) => prev.filter((_, i) => i !== index))}
                                        className="px-3 py-2 border border-line rounded-lg text-gray-500 hover:text-red-600 hover:border-red-200"
                                        title="Remove image URL"
                                    >
                                        <X className="w-4 h-4" />
                                    </button>
                                </div>
                            ))}
                        </div>
                    </div>
                </div>

                <div className="sticky bottom-0 bg-white border-t border-line px-6 py-4 flex justify-end gap-3 rounded-b-xl">
                    <button
                        type="button"
                        onClick={onClose}
                        className="px-4 py-2 text-sm font-bold text-gray-600 border border-line rounded-lg hover:bg-gray-50"
                    >
                        Cancel
                    </button>
                    <button
                        type="submit"
                        disabled={saving}
                        className="px-4 py-2 text-sm font-bold text-white bg-green-700 rounded-lg hover:bg-green-800 disabled:opacity-50 flex items-center gap-2"
                    >
                        {saving && <Loader2 className="w-4 h-4 animate-spin" />}
                        {mode === "create" ? "Add Plant" : "Save Changes"}
                    </button>
                </div>
            </form>
        </div>
    );
}

function PlantsPageContent() {
    const [allPlants, setAllPlants] = useState<PlantInfo[]>([]);
    const [query, setQuery] = useState("");
    const [toxicityFilter, setToxicityFilter] = useState<string>("");
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState<string | null>(null);
    const [selectedPlant, setSelectedPlant] = useState<PlantInfo | null>(null);
    const [formMode, setFormMode] = useState<"create" | "edit" | null>(null);
    const [editingPlant, setEditingPlant] = useState<PlantInfo | null>(null);
    const [savingPlant, setSavingPlant] = useState(false);
    const [deletingPlant, setDeletingPlant] = useState<string | null>(null);

    const load = useCallback(async () => {
        setLoading(true);
        setError(null);
        try {
            const data = await fetchPlants(undefined, undefined, 1, 1000);
            setAllPlants(data.plants);
        } catch {
            setError('Failed to load plant database. Please refresh.');
        } finally {
            setLoading(false);
        }
    }, []);

    useEffect(() => {
        load();
    }, [load]);

    const handleSearch = (value: string) => setQuery(value);
    const handleFilter = (value: string) => setToxicityFilter(value === toxicityFilter ? "" : value);

    function openCreateForm() {
        setEditingPlant(null);
        setFormMode("create");
    }

    function openEditForm(plant: PlantInfo) {
        setSelectedPlant(null);
        setEditingPlant(plant);
        setFormMode("edit");
    }

    function closeForm() {
        if (savingPlant) return;
        setFormMode(null);
        setEditingPlant(null);
    }

    async function handleSavePlant(payload: PlantPayload) {
        setSavingPlant(true);
        try {
            const savedPlant = formMode === "edit" && editingPlant
                ? await updatePlant(editingPlant.scientific_name, payload)
                : await createPlant(payload);

            if (!savedPlant) {
                toastError(`Failed to ${formMode === "edit" ? "update" : "add"} plant.`);
                return;
            }

            setAllPlants((prev) => {
                const withoutOriginal = formMode === "edit" && editingPlant
                    ? prev.filter((plant) => plant.scientific_name !== editingPlant.scientific_name)
                    : prev;
                return [...withoutOriginal, savedPlant].sort((a, b) =>
                    a.scientific_name.localeCompare(b.scientific_name)
                );
            });
            setSelectedPlant((prev) =>
                prev?.scientific_name === editingPlant?.scientific_name ? savedPlant : prev
            );
            toastSuccess(formMode === "edit" ? "Plant updated." : "Plant added.");
            setFormMode(null);
            setEditingPlant(null);
        } finally {
            setSavingPlant(false);
        }
    }

    async function handleDeletePlant(plant: PlantInfo) {
        const name = plant.common_name || plant.scientific_name;
        if (!confirm(`Remove ${name} from the plant database?\n\nThis permanently deletes the plant record.`)) {
            return;
        }

        setDeletingPlant(plant.scientific_name);
        const success = await deletePlant(plant.scientific_name);
        if (success) {
            setAllPlants((prev) => prev.filter((item) => item.scientific_name !== plant.scientific_name));
            if (selectedPlant?.scientific_name === plant.scientific_name) {
                setSelectedPlant(null);
            }
            toastSuccess("Plant removed.");
        } else {
            toastError("Failed to remove plant.");
        }
        setDeletingPlant(null);
    }

    const plants = useMemo(() => {
        const normalizedQuery = query.trim().toLowerCase();

        return allPlants.filter((plant) => {
            if (toxicityFilter && plant.toxic_level !== toxicityFilter) {
                return false;
            }

            if (!normalizedQuery) {
                return true;
            }

            return (
                (plant.scientific_name || "").toLowerCase().includes(normalizedQuery) ||
                (plant.common_name || "").toLowerCase().includes(normalizedQuery) ||
                (plant.common_names || []).some((name) => name.toLowerCase().includes(normalizedQuery))
            );
        });
    }, [allPlants, query, toxicityFilter]);

    // Always count from unfiltered list so summary cards are always accurate
    const safePlants = allPlants.filter((p) => p.toxic_level === "safe").length;
    const cautionPlants = allPlants.filter((p) => p.toxic_level === "caution").length;
    const toxicPlants = allPlants.filter((p) => p.toxic_level === "toxic").length;

    return (
        <div className="p-6 max-w-7xl mx-auto">
            {/* Header */}
            <div className="flex items-center justify-between mb-6">
                <div>
                    <h1 className="font-display text-2xl font-bold text-gray-900 flex items-center gap-2">
                        <Leaf className="w-6 h-6 text-green-600" />
                        Plant Database
                    </h1>
                    <p className="text-sm text-gray-500 mt-1">{allPlants.length} plants in database</p>
                </div>
                <div className="flex items-center gap-2">
                    <button
                        onClick={load}
                        className="flex items-center gap-2 px-4 py-2 text-sm font-medium text-gray-600 bg-white border border-line rounded-lg hover:bg-gray-50 transition-colors"
                    >
                        <RefreshCcw className="w-4 h-4" />
                        Refresh
                    </button>
                    <button
                        onClick={openCreateForm}
                        className="flex items-center gap-2 px-4 py-2 text-sm font-bold text-white bg-green-700 rounded-lg hover:bg-green-800 transition-colors"
                    >
                        <Plus className="w-4 h-4" />
                        Add Plant
                    </button>
                </div>
            </div>

            {/* Summary cards */}
            <div className="grid grid-cols-3 gap-4 mb-6">
                <button
                    onClick={() => handleFilter("safe")}
                    className={`bg-surface-light rounded-lg border p-4 text-left transition-colors ${toxicityFilter === "safe" ? "border-green-400 ring-1 ring-green-200" : "border-line hover:border-gray-300"
                        }`}
                >
                    <div className="flex items-center justify-between">
                        <span className="text-xs font-bold text-gray-400 uppercase tracking-widest">Safe</span>
                        <ShieldCheck className="w-4 h-4 text-green-500" />
                    </div>
                    <p className="text-2xl font-bold text-green-700 mt-1 font-display">{safePlants}</p>
                </button>
                <button
                    onClick={() => handleFilter("caution")}
                    className={`bg-surface-light rounded-lg border p-4 text-left transition-colors ${toxicityFilter === "caution" ? "border-orange-400 ring-1 ring-orange-200" : "border-line hover:border-gray-300"
                        }`}
                >
                    <div className="flex items-center justify-between">
                        <span className="text-xs font-bold text-gray-400 uppercase tracking-widest">Caution</span>
                        <AlertTriangle className="w-4 h-4 text-orange-500" />
                    </div>
                    <p className="text-2xl font-bold text-orange-700 mt-1 font-display">{cautionPlants}</p>
                </button>
                <button
                    onClick={() => handleFilter("toxic")}
                    className={`bg-surface-light rounded-lg border p-4 text-left transition-colors ${toxicityFilter === "toxic" ? "border-red-400 ring-1 ring-red-200" : "border-line hover:border-gray-300"
                        }`}
                >
                    <div className="flex items-center justify-between">
                        <span className="text-xs font-bold text-gray-400 uppercase tracking-widest">Toxic</span>
                        <ShieldAlert className="w-4 h-4 text-red-500" />
                    </div>
                    <p className="text-2xl font-bold text-red-700 mt-1 font-display">{toxicPlants}</p>
                </button>
            </div>

            {/* Search + Filter */}
            <div className="flex items-center gap-3 mb-4">
                <div className="relative flex-1">
                    <Search className="absolute left-3 top-1/2 -translate-y-1/2 w-4 h-4 text-gray-400" />
                    <input
                        type="text"
                        placeholder="Search by plant name..."
                        value={query}
                        onChange={(e) => handleSearch(e.target.value)}
                        className="w-full pl-10 pr-4 py-2.5 text-sm border border-line rounded-lg bg-white focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400 transition-colors"
                    />
                    {query && (
                        <button
                            onClick={() => handleSearch("")}
                            className="absolute right-3 top-1/2 -translate-y-1/2"
                        >
                            <X className="w-4 h-4 text-gray-400 hover:text-gray-600" />
                        </button>
                    )}
                </div>
                <select
                    value={toxicityFilter}
                    onChange={(e) => setToxicityFilter(e.target.value)}
                    className="px-4 py-2.5 text-sm border border-line rounded-lg bg-white focus:outline-none focus:ring-2 focus:ring-green-200 focus:border-green-400 transition-colors font-medium text-gray-700 min-w-[140px]"
                >
                    <option value="">All Levels</option>
                    <option value="safe"> Safe</option>
                    <option value="caution"> Caution</option>
                    <option value="toxic"> Toxic</option>
                </select>
            </div>

            {/* Table */}
            <div className="bg-surface-light rounded-lg border border-line overflow-hidden">
                {loading ? (
                    <div className="flex items-center justify-center py-20">
                        <Loader2 className="w-6 h-6 text-green-600 animate-spin" />
                    </div>
                ) : error ? (
                    <div className="flex flex-col items-center justify-center py-20 text-center gap-3">
                        <AlertTriangle className="w-8 h-8 text-red-400" />
                        <p className="text-sm text-red-600 font-medium">{error}</p>
                        <button onClick={load} className="text-xs text-gray-500 underline hover:text-gray-700">Try again</button>
                    </div>
                ) : plants.length === 0 ? (
                    <div className="text-center py-20 text-gray-400">
                        <Leaf className="w-10 h-10 mx-auto mb-3 opacity-40" />
                        <p className="text-sm">No plants found</p>
                    </div>
                ) : (
                    <table className="w-full text-sm">
                        <thead>
                            <tr className="border-b border-line bg-gray-50/50">
                                <th className="text-left px-4 py-3 text-xs font-bold text-gray-400 uppercase tracking-widest">Plant</th>
                                <th className="text-left px-4 py-3 text-xs font-bold text-gray-400 uppercase tracking-widest">Toxicity</th>
                                <th className="text-left px-4 py-3 text-xs font-bold text-gray-400 uppercase tracking-widest hidden md:table-cell">Edibility</th>
                                <th className="text-left px-4 py-3 text-xs font-bold text-gray-400 uppercase tracking-widest hidden lg:table-cell">Uses</th>
                                <th className="text-right px-4 py-3 text-xs font-bold text-gray-400 uppercase tracking-widest">Actions</th>
                            </tr>
                        </thead>
                        <tbody>
                            {plants.map((plant) => (
                                <tr
                                    key={plant.scientific_name}
                                    onClick={() => setSelectedPlant(plant)}
                                    className="border-b border-gray-50 hover:bg-green-50/30 cursor-pointer transition-colors"
                                >
                                    <td className="px-4 py-3">
                                        <div className="flex items-center gap-3 min-w-0">
                                            <PlantImage
                                                src={plant.image_references?.[0]}
                                                alt={plant.common_name || plant.scientific_name}
                                                showMissingLabel
                                            />
                                            <div className="min-w-0">
                                                <div className="font-semibold text-gray-900">
                                                    {plant.common_name || plant.scientific_name}
                                                </div>
                                                <div className="text-xs italic text-gray-400 mt-0.5">
                                                    {plant.scientific_name}
                                                </div>
                                                {plant.description && (
                                                    <div className="text-xs text-gray-500 mt-1 line-clamp-2">
                                                        {plant.description}
                                                    </div>
                                                )}
                                            </div>
                                        </div>
                                    </td>
                                    <td className="px-4 py-3">
                                        <ToxicityBadge level={plant.toxic_level} />
                                        <div className="text-xs text-gray-400 mt-1 line-clamp-2">
                                            {plant.how_toxic || plant.description || "No toxicity notes yet"}
                                        </div>
                                    </td>
                                    <td className="px-4 py-3 text-gray-600 hidden md:table-cell">
                                        <span className="line-clamp-2 text-xs">{plant.edibility_status || "—"}</span>
                                    </td>
                                    <td className="px-4 py-3 text-gray-600 hidden lg:table-cell">
                                        <span className="line-clamp-2 text-xs">{plant.primary_uses || "—"}</span>
                                    </td>
                                    <td className="px-4 py-3">
                                        <div className="flex items-center justify-end gap-1">
                                            <button
                                                onClick={(e) => {
                                                    e.stopPropagation();
                                                    setSelectedPlant(plant);
                                                }}
                                                className="p-2 text-gray-500 hover:text-green-700 hover:bg-green-50 rounded-lg transition-colors"
                                                title="View plant"
                                            >
                                                <Eye className="w-4 h-4" />
                                            </button>
                                            <button
                                                onClick={(e) => {
                                                    e.stopPropagation();
                                                    openEditForm(plant);
                                                }}
                                                className="p-2 text-gray-500 hover:text-blue-700 hover:bg-blue-50 rounded-lg transition-colors"
                                                title="Edit plant"
                                            >
                                                <Pencil className="w-4 h-4" />
                                            </button>
                                            <button
                                                onClick={(e) => {
                                                    e.stopPropagation();
                                                    handleDeletePlant(plant);
                                                }}
                                                disabled={deletingPlant === plant.scientific_name}
                                                className="p-2 text-gray-500 hover:text-red-700 hover:bg-red-50 rounded-lg transition-colors disabled:opacity-50"
                                                title="Delete plant"
                                            >
                                                {deletingPlant === plant.scientific_name ? (
                                                    <Loader2 className="w-4 h-4 animate-spin" />
                                                ) : (
                                                    <Trash2 className="w-4 h-4" />
                                                )}
                                            </button>
                                        </div>
                                    </td>
                                </tr>
                            ))}
                        </tbody>
                    </table>
                )}

                {plants.length > 0 && (
                    <div className="px-4 py-3 border-t border-line bg-gray-50/50">
                        <p className="text-xs text-gray-400">Showing {plants.length} of {allPlants.length} plants</p>
                    </div>
                )}
            </div>

            {/* Detail modal */}
            {selectedPlant && (
                <PlantDetailModal plant={selectedPlant} onClose={() => setSelectedPlant(null)} />
            )}

            {formMode && (
                <PlantFormModal
                    mode={formMode}
                    plant={editingPlant}
                    saving={savingPlant}
                    onClose={closeForm}
                    onSave={handleSavePlant}
                />
            )}
        </div>
    );
}

export default function PlantsPage() {
    return (
        <ProtectedRoute>
            <PlantsPageContent />
        </ProtectedRoute>
    );
}
