# PlantToxifind Dataset Scraper - Package for Friends

## What To Send

Send your friend this **entire folder** with these files:

```
planttoxifind_scraper/
├── scrape_inaturalist.py      ← Main script
├── requirements_scraper.txt   ← Dependencies
├── DATASET_LIST.md            ← 500 plant species
├── README.md                  ← Setup instructions (this file)
└── SCRAPER_GUIDE.md          ← Detailed guide
```

---

## Quick Setup (For Your Friend)

### Step 1: Install Python
- Download Python 3.9+ from python.org
- Make sure to check "Add Python to PATH" during installation

### Step 2: Install Dependencies
Open terminal/command prompt:
```bash
cd planttoxifind_scraper
pip install -r requirements_scraper.txt
```

### Step 3: Run the Scraper
```bash
python scrape_inaturalist.py
```

That's it! The script will:
- Download 30,000 plant images
- Resize all to 224x224
- Organize into train/val/test folders
- Take about 3-4 hours
- Can pause and resume anytime (Ctrl+C)

### Step 4: After Completion
1. Zip the `training_data/kaggle_dataset/` folder
2. Send the zip file back to you
3. Or upload directly to Kaggle if they have an account

---

## What Gets Created

```
training_data/
├── kaggle_dataset/          ← The dataset (send this back)
│   ├── train/
│   ├── val/
│   └── test/
├── raw_backup/              ← Metadata only
├── scraper_checkpoint.json  ← Progress tracker
└── error_log.txt           ← Any errors
```

---

## Troubleshooting

**"pip not found"**
- Python not installed or not in PATH. Reinstall Python with "Add to PATH" checked

**"No module named requests"**
- Run: `pip install -r requirements_scraper.txt`

**Script is slow**
- Normal! It downloads 30,000 images with rate limiting

**Can I stop it?**
- Yes! Press Ctrl+C. Run again to continue where it stopped

---

## Computer Requirements

- **OS**: Windows, Mac, or Linux
- **Python**: 3.9 or newer
- **Disk Space**: ~5 GB free
- **Internet**: Stable connection (3-4 hours)
- **RAM**: 4 GB minimum

---

## For Advanced Users

Change settings:
```bash
python scrape_inaturalist.py \
  --images-per-species 80 \
  --size 224 \
  --output "./my_dataset"
```

See `SCRAPER_GUIDE.md` for details.
