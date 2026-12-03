"""
PlantToxiFind - Automated Dataset Quality Filter & Cleaner
===========================================================
Automatically scans all 380+ plant folders and removes:
1. Corrupted or unreadable image files
2. Ultra low-resolution thumbnails (< 100x100 px)
3. Blank / Solid white/black/gray images
4. Extreme blurry / unrecognizable images (Laplacian variance check)
5. Exact and perceptual duplicate images

Bad images are moved safely to a '_quarantine_trash/' folder (not permanently deleted).
"""

import os
import shutil
import hashlib
from PIL import Image, ImageStat
from concurrent.futures import ThreadPoolExecutor
from collections import defaultdict

# =====================================================================
# CONFIGURATION
# =====================================================================
DATASET_DIR = "dataset"            # Path to your dataset folder (e.g. "dataset" or "D:/dataset copy")
QUARANTINE_DIR = "_quarantine_trash" # Where bad images are moved for safe review
MIN_WIDTH = 100                    # Minimum width in pixels
MIN_HEIGHT = 100                   # Minimum height in pixels
MIN_FILE_SIZE_BYTES = 4096         # Minimum file size (4 KB)
MIN_COLOR_STDDEV = 8.0             # Minimum color variance (detects solid blank images)
CHECK_BLUR = True                  # Check for extreme blur
BLUR_THRESHOLD = 35.0              # Lower = more blurry (Laplacian variance)
# =====================================================================

def calculate_dhash(image, hash_size=8):
    """Calculates difference hash to find duplicate/near-duplicate images."""
    resized = image.convert('L').resize((hash_size + 1, hash_size), Image.Resampling.BILINEAR)
    pixels = list(resized.getdata())
    difference = []
    for row in range(hash_size):
        for col in range(hash_size):
            pixel_left = pixels[row * (hash_size + 1) + col]
            pixel_right = pixels[row * (hash_size + 1) + col + 1]
            difference.append(pixel_left > pixel_right)
    return "".join(['1' if v else '0' for v in difference])

def estimate_blur(image):
    """Estimates image sharpness using standard deviation of edges."""
    try:
        import numpy as np
        # Convert to grayscale numpy array
        gray = np.array(image.convert('L'), dtype=np.float32)
        # Approximate Laplacian kernel using simple discrete differences
        laplacian = (
            np.abs(gray[:-2, 1:-1] + gray[2:, 1:-1] + gray[1:-1, :-2] + gray[1:-1, 2:] - 4 * gray[1:-1, 1:-1])
        )
        return float(np.var(laplacian))
    except Exception:
        return 100.0 # If numpy is missing, pass the check

def evaluate_image(file_path):
    """Evaluates a single image file for quality issues."""
    rel_path = file_path
    
    # 1. File Size Check
    try:
        size = os.path.getsize(file_path)
        if size < MIN_FILE_SIZE_BYTES:
            return file_path, "too_small_bytes", None
    except Exception:
        return file_path, "unreadable_file", None

    # 2. Corrupt / Open Check
    try:
        with Image.open(file_path) as img:
            img.verify()
    except Exception:
        return file_path, "corrupted", None

    # Re-open for content inspection (verify() closes the file)
    try:
        with Image.open(file_path) as img:
            img = img.convert('RGB')
            w, h = img.size

            # 3. Dimension Check (Filter out icons/thumbnails)
            if w < MIN_WIDTH or h < MIN_HEIGHT:
                return file_path, "too_small_dimensions", None

            # 4. Blank / Solid Color Check
            stat = ImageStat.Stat(img)
            avg_stddev = sum(stat.stddev) / 3.0
            if avg_stddev < MIN_COLOR_STDDEV:
                return file_path, "blank_solid_color", None

            # 5. Blur Check
            if CHECK_BLUR:
                sharpness = estimate_blur(img)
                if sharpness < BLUR_THRESHOLD:
                    return file_path, "extreme_blur", None

            # 6. Compute Hash for Duplicate Check
            dhash = calculate_dhash(img)
            return file_path, "ok", dhash

    except Exception:
        return file_path, "corrupted", None

def clean_dataset(dataset_dir=DATASET_DIR):
    if not os.path.exists(dataset_dir):
        print(f"Error: Dataset directory '{dataset_dir}' not found!")
        print("Please check the path and try again.")
        return

    print("=================================================================")
    print("PlantToxiFind - Automated Dataset Quality Filter")
    print(f"Scanning Directory: {os.path.abspath(dataset_dir)}")
    print("=================================================================")

    # Find all image files
    all_files = []
    valid_exts = ('.png', '.jpg', '.jpeg', '.webp', '.bmp')
    for root, _, files in os.walk(dataset_dir):
        if QUARANTINE_DIR in root:
            continue
        for f in files:
            if f.lower().endswith(valid_exts):
                all_files.append(os.path.join(root, f))

    print(f"Total Image Files Found: {len(all_files):,}")
    print("Running parallel multi-threaded quality evaluation...\n")

    # Evaluate images in parallel
    results = []
    with ThreadPoolExecutor(max_workers=8) as executor:
        results = list(executor.map(evaluate_image, all_files))

    # Process results and check duplicates per class folder
    reasons_count = defaultdict(int)
    seen_hashes = {}
    quarantine_actions = []

    for file_path, status, dhash in results:
        if status != "ok":
            reasons_count[status] += 1
            quarantine_actions.append((file_path, status))
        else:
            # Duplicate check within the same folder / global
            class_folder = os.path.dirname(file_path)
            hash_key = f"{class_folder}_{dhash}"
            if hash_key in seen_hashes:
                reasons_count["duplicate_image"] += 1
                quarantine_actions.append((file_path, "duplicate_image"))
            else:
                seen_hashes[hash_key] = file_path

    # Move bad files to Quarantine
    if quarantine_actions:
        print(f"Moving {len(quarantine_actions):,} low-quality / bad images to '{QUARANTINE_DIR}'...")
        for src_path, reason in quarantine_actions:
            rel_path = os.path.relpath(src_path, dataset_dir)
            dest_path = os.path.join(QUARANTINE_DIR, reason, rel_path)
            os.makedirs(os.path.dirname(dest_path), exist_ok=True)
            try:
                shutil.move(src_path, dest_path)
            except Exception as e:
                print(f"[WARN] Failed to move {src_path}: {e}")
    
    clean_count = len(all_files) - len(quarantine_actions)

    print("\n=================================================================")
    print("CLEANING SUMMARY RESULTS:")
    print(f"   * Total Images Scanned:     {len(all_files):,}")
    print(f"   * Clean Images Retained:    {clean_count:,} ({clean_count/max(len(all_files),1)*100:.1f}%)")
    print(f"   * Bad Images Quarantined:   {len(quarantine_actions):,}")
    print("-----------------------------------------------------------------")
    print("Breakdown of Removed Bad Files:")
    for reason, count in sorted(reasons_count.items(), key=lambda x: -x[1]):
        print(f"   - {reason:<25}: {count:,} files")
    print("=================================================================")
    print(f"Quarantine location: {os.path.abspath(QUARANTINE_DIR)}")
    print("Note: You can safely delete the '_quarantine_trash' folder once satisfied.")

if __name__ == "__main__":
    import sys
    target = sys.argv[1] if len(sys.argv) > 1 else DATASET_DIR
    clean_dataset(target)
