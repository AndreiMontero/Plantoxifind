# PlantToxifind Dataset Scraper - Quick Start Guide

## What It Does

- Downloads images from iNaturalist for 500 plant species
- Automatically resizes to 224x224 (EfficientNet-B0 format)
- Organizes into train/val/test splits (70/15/15)
- Kaggle-ready directory layout
- Can pause and resume anytime
- Logs failed downloads without halting the run

---

## Installation

```bash
cd backend/scripts
pip install -r requirements_scraper.txt
```

---

## Usage

### Basic Usage (Default Settings)
```bash
python scrape_inaturalist.py
```

This will:
- Read species from `docs/DATASET LIST.md`
- Download 60 images per species
- Resize all to 224x224
- Output to `training_data/kaggle_dataset/`

### Custom Settings
```bash
python scrape_inaturalist.py \
  --species-file "../../docs/DATASET LIST.md" \
  --output "../../training_data" \
  --images-per-species 80 \
  --size 224
```

---

## Output Structure

```
training_data/
├── kaggle_dataset/          # ← UPLOAD THIS TO KAGGLE
│   ├── train/
│   │   ├── Nerium_oleander/
│   │   │   ├── Nerium_oleander_0000.jpg  (224x224)
│   │   │   ├── Nerium_oleander_0001.jpg
│   │   │   └── ...
│   │   ├── Mangifera_indica/
│   │   └── ... (500 species folders)
│   ├── val/
│   │   └── ... (same structure)
│   └── test/
│       └── ... (same structure)
├── raw_backup/             # Metadata backups
│   └── <species>/
│       └── metadata.csv
├── scraper_checkpoint.json # Resume progress
└── error_log.txt          # Error tracking
```

---

## Safety Features

### 1. Resume Capability
If interrupted (Ctrl+C or crash):
```bash
# Just run again - it will continue where it stopped
python scrape_inaturalist.py
```

Progress is saved in `scraper_checkpoint.json`

### 2. Image Validation
- Minimum size check (rejects < 100x100)
- Corruption detection
- Format conversion (all -> RGB JPEG)
- Quality resize (LANCZOS resampling)

### 3. Error Handling
- All errors logged to `error_log.txt`
- Failed downloads are skipped
- Species with no images are marked
- Network errors don't crash the script

### 4. Rate Limiting
- 0.3s delay between images
- 1s delay between species
- Respects iNaturalist API limits

---

## Expected Runtime

- **500 species × 60 images = 30,000 images**
- **~0.3s per image** (download + process)
- **~1s per species** (API search)
- **Total: ~3-4 hours**

Can pause and resume anytime!

---

## Monitoring Progress

The script will print:
```
[1/500] Processing: Nerium oleander
  Searching iNaturalist...
  Found 120 candidate images
  Downloaded 60/60 images
     Train: 42, Val: 9, Test: 9
```

---

## After Scraping

### 1. Check Statistics
```bash
cd training_data
# Check how many images were downloaded
find kaggle_dataset/train -type f | wc -l
find kaggle_dataset/val -type f | wc -l
find kaggle_dataset/test -type f | wc -l
```

### 2. Zip for Kaggle
```bash
cd training_data
# Windows PowerShell
Compress-Archive -Path kaggle_dataset -DestinationPath planttoxifind_dataset.zip

# Or use 7-Zip
7z a -tzip planttoxifind_dataset.zip kaggle_dataset/
```

### 3. Upload to Kaggle
1. Go to kaggle.com/datasets
2. Click "New Dataset"
3. Upload `planttoxifind_dataset.zip`
4. Title: "PlantToxifind - 500 Philippine Plant Species"
5. Visibility: **Public** or **Private** (your choice)

---

## Troubleshooting

### Problem: "No images found"
**Cause**: Species name not in iNaturalist
**Solution**: Check spelling, try common name, or skip

### Problem: "Connection timeout"
**Cause**: Internet connection issue
**Solution**: Script will retry next run

### Problem: "Too few images"
**Cause**: Rare species
**Solution**: Lower `--images-per-species` or accept fewer

### Problem: Script is slow
**Cause**: Rate limiting (intentional)
**Solution**: This is normal - be patient!

---

## Advanced Options

### Skip Specific Species
Edit `scraper_checkpoint.json`:
```json
{
  "Problem Species Name": {
    "status": "completed",
    "count": 0
  }
}
```

### Change Split Ratio
Edit `scrape_inaturalist.py`:
```python
def assign_split(self, index: int, total: int) -> str:
    ratio = index / total
    if ratio < 0.80:    # Change this (80% train)
        return 'train'
    elif ratio < 0.90:  # Change this (10% val)
        return 'val'
    else:               # Remaining (10% test)
        return 'test'
```

---

## Tips for Best Results

1. **Run overnight** - 3-4 hours is long
2. **Stable internet** - Download will fail on poor connection
3. **Check error log** - Review `error_log.txt` after completion
4. **Validate dataset** - Manually check a few images
5. **Backup checkpoint** - Save `scraper_checkpoint.json` to resume later

---

## Next Steps After Scraping

1. **Validate dataset** - Check train/val/test have images
2. **Upload to Kaggle** - Create dataset
3. **Create training notebook** - EfficientNet-B0
4. **Train model** - Use Kaggle GPUs (free)
5. **Convert to TFLite** - Deploy to mobile app

Ready to scrape? Run:
```bash
python scrape_inaturalist.py
```
