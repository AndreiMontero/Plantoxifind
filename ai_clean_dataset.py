"""
PlanToxiFind - Botanical Embedding Outlier Filter
=================================================
Uses EfficientNet-B0 feature embeddings and cosine similarity to identify and
quarantine images that diverge from the typical morphology of each plant class.
"""

import os
import shutil
import numpy as np
import tensorflow as tf
from tensorflow.keras.applications.efficientnet import EfficientNetB0, preprocess_input
from tensorflow.keras.preprocessing import image
from collections import defaultdict

# =====================================================================
# CONFIGURATION
# =====================================================================
DATASET_DIR = "dataset"               # Path to dataset (e.g. "D:/dataset copy")
QUARANTINE_DIR = "_quarantine_ai_outliers"
OUTLIER_PERCENTILE = 7.0              # Bottom 7% most non-representative images per class
MIN_SIMILARITY_THRESHOLD = 0.42       # Absolute cosine similarity cutoff
BATCH_SIZE = 32
# =====================================================================

def load_and_preprocess_image(img_path):
    try:
        img = image.load_img(img_path, target_size=(224, 224))
        x = image.img_to_array(img)
        x = preprocess_input(x)
        return x
    except Exception:
        return None

def run_ai_cleaner(dataset_dir=DATASET_DIR):
    if not os.path.exists(dataset_dir):
        print(f"Error: Dataset path '{dataset_dir}' not found!")
        return

    print("=================================================================")
    print("PlanToxiFind - Botanical Embedding Outlier Filter")
    print(f"Scanning Dataset: {os.path.abspath(dataset_dir)}")
    print("=================================================================")
    print("Loading pre-trained Botanical Feature Extractor (EfficientNet)...")
    
    # Load lightweight feature extractor (runs on CPU/GPU)
    base_model = EfficientNetB0(weights='imagenet', include_top=False, pooling='avg')

    # Find class folders
    subdirs = [
        os.path.join(dataset_dir, d) for d in os.listdir(dataset_dir)
        if os.path.isdir(os.path.join(dataset_dir, d)) and not d.startswith('_')
    ]

    # Check if there is an outer wrapper folder
    if len(subdirs) == 1 and len(os.listdir(subdirs[0])) > 10:
        dataset_dir = subdirs[0]
        subdirs = [
            os.path.join(dataset_dir, d) for d in os.listdir(dataset_dir)
            if os.path.isdir(os.path.join(dataset_dir, d)) and not d.startswith('_')
        ]

    print(f"Found {len(subdirs)} Species Folders to Analyze.\n")

    total_scanned = 0
    total_quarantined = 0
    valid_exts = ('.png', '.jpg', '.jpeg', '.webp', '.bmp')

    for i, class_path in enumerate(subdirs):
        class_name = os.path.basename(class_path)
        img_files = [
            os.path.join(class_path, f) for f in os.listdir(class_path)
            if f.lower().endswith(valid_exts)
        ]

        if len(img_files) < 8:
            continue

        total_scanned += len(img_files)

        # 1. Load images in batch
        valid_paths = []
        img_tensors = []
        for fpath in img_files:
            tensor = load_and_preprocess_image(fpath)
            if tensor is not None:
                valid_paths.append(fpath)
                img_tensors.append(tensor)

        if not img_tensors:
            continue

        # 2. Extract feature embeddings
        img_tensors = np.array(img_tensors)
        embeddings = base_model.predict(img_tensors, batch_size=BATCH_SIZE, verbose=0)

        # Normalize embeddings to unit vectors
        norms = np.linalg.norm(embeddings, axis=1, keepdims=True)
        norms[norms == 0] = 1.0
        norm_embeddings = embeddings / norms

        # 3. Calculate Class Centroid (Average botanical profile)
        centroid = np.mean(norm_embeddings, axis=0, keepdims=True)
        centroid_norm = centroid / (np.linalg.norm(centroid) + 1e-7)

        # 4. Calculate Cosine Similarities
        similarities = np.dot(norm_embeddings, centroid_norm.T).flatten()

        # 5. Identify Outliers
        cutoff = np.percentile(similarities, OUTLIER_PERCENTILE)
        cutoff = min(cutoff, MIN_SIMILARITY_THRESHOLD)

        outlier_indices = np.where(similarities < cutoff)[0]

        # Quarantine outliers
        for idx in outlier_indices:
            src = valid_paths[idx]
            rel_path = os.path.relpath(src, dataset_dir)
            dest = os.path.join(QUARANTINE_DIR, rel_path)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            try:
                shutil.move(src, dest)
                total_quarantined += 1
            except Exception as move_err:
                print(f"   [WARN] Failed to quarantine {src}: {move_err}")

        if (i + 1) % 25 == 0 or (i + 1) == len(subdirs):
            print(f"   [{i + 1}/{len(subdirs)}] Processed {class_name} — {len(outlier_indices)} outliers isolated.")

    print("\n=================================================================")
    print("AI FILTERING COMPLETE:")
    print(f"   * Total Images Evaluated:    {total_scanned:,}")
    print(f"   * Clean Images Retained:     {total_scanned - total_quarantined:,}")
    print(f"   * Non-representative Moved:  {total_quarantined:,}")
    print("=================================================================")
    print(f"Outliers safely moved to: {os.path.abspath(QUARANTINE_DIR)}")
    print("You can delete the quarantine folder once satisfied.")

if __name__ == "__main__":
    import sys
    target = sys.argv[1] if len(sys.argv) > 1 else DATASET_DIR
    run_ai_cleaner(target)
