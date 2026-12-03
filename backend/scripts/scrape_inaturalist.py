"""
Production-Ready iNaturalist Image Scraper for PlantToxifind
- Downloads images for 500 plant species
- Resizes to 224x224 (EfficientNet-B0 format)
- Organizes into train/val/test splits (70/15/15)
- Comprehensive error handling and validation
- Resume capability with checkpoints
- Kaggle-ready output format
"""

import requests
import time
import os
import json
from pathlib import Path
from PIL import Image
from io import BytesIO
import pandas as pd
import random
from typing import Dict, List, Optional
import hashlib
from datetime import datetime

class KaggleReadyScraper:
    def __init__(self, 
                 output_dir='../../training_data',
                 target_size=(224, 224),
                 images_per_species=100):
        """
        Initialize scraper
        
        Args:
            output_dir: Base output directory
            target_size: Target image size (width, height)
            images_per_species: Target images per species
        """
        self.output_dir = Path(output_dir)
        self.target_size = target_size
        self.images_per_species = images_per_species
        
        # Create directory structure
        self.raw_dir = self.output_dir / 'raw_backup'  # Keep originals
        self.final_dir = self.output_dir / 'kaggle_dataset'
        
        for split in ['train', 'val', 'test']:
            (self.final_dir / split).mkdir(parents=True, exist_ok=True)
        
        self.raw_dir.mkdir(parents=True, exist_ok=True)
        
        # API configuration
        self.api_base = 'https://api.inaturalist.org/v1'
        self.checkpoint_file = self.output_dir / 'scraper_checkpoint.json'
        self.error_log_file = self.output_dir / 'error_log.txt'
        
        # Load checkpoint
        self.checkpoint = self.load_checkpoint()
        
        # Statistics
        self.stats = {
            'total_species': 0,
            'completed_species': 0,
            'total_images_downloaded': 0,
            'total_images_processed': 0,
            'errors': 0,
            'skipped': 0
        }
    
    def log_error(self, message: str):
        """Log errors to file"""
        timestamp = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        with open(self.error_log_file, 'a', encoding='utf-8') as f:
            f.write(f"[{timestamp}] {message}\n")
    
    def load_checkpoint(self) -> Dict:
        """Load checkpoint from file"""
        if self.checkpoint_file.exists():
            try:
                with open(self.checkpoint_file, 'r', encoding='utf-8') as f:
                    return json.load(f)
            except Exception as e:
                self.log_error(f"Failed to load checkpoint: {e}")
                return {}
        return {}
    
    def save_checkpoint(self):
        """Save checkpoint to file"""
        try:
            with open(self.checkpoint_file, 'w', encoding='utf-8') as f:
                json.dump(self.checkpoint, f, indent=2, ensure_ascii=False)
        except Exception as e:
            self.log_error(f"Failed to save checkpoint: {e}")
    
    def sanitize_name(self, name: str) -> str:
        """Sanitize species name for filesystem"""
        return name.replace(' ', '_').replace('/', '_').replace("'", "").replace('"', '')
    
    def resize_image(self, image: Image.Image) -> Image.Image:
        """
        Resize image to target size with proper aspect ratio handling
        
        Args:
            image: PIL Image
            
        Returns:
            Resized PIL Image (224x224)
        """
        # Convert to RGB if needed
        if image.mode != 'RGB':
            image = image.convert('RGB')
        
        # Calculate resize to maintain aspect ratio
        width, height = image.size
        target_width, target_height = self.target_size
        
        # Resize so smaller dimension matches target
        if width < height:
            new_width = target_width
            new_height = int((target_width / width) * height)
        else:
            new_height = target_height
            new_width = int((target_height / height) * width)
        
        # Resize with high-quality resampling
        image = image.resize((new_width, new_height), Image.Resampling.LANCZOS)
        
        # Center crop to exact target size
        left = (new_width - target_width) // 2
        top = (new_height - target_height) // 2
        image = image.crop((left, top, left + target_width, top + target_height))
        
        return image
    
    def validate_image(self, image: Image.Image, min_size: int = 100) -> bool:
        """
        Validate image meets quality requirements
        
        Args:
            image: PIL Image
            min_size: Minimum dimension size
            
        Returns:
            Boolean indicating if image is valid
        """
        try:
            # Check minimum size
            if image.width < min_size or image.height < min_size:
                return False
            
            # Check if image is corrupt (try to load pixel data)
            image.load()
            
            return True
        except Exception:
            return False
    
    def download_and_process_image(self, url: str) -> Optional[Image.Image]:
        """
        Download image from URL and process it
        
        Args:
            url: Image URL
            
        Returns:
            Processed PIL Image or None if failed
        """
        try:
            response = requests.get(url, timeout=15)
            if response.status_code != 200:
                return None
            
            # Open image
            image = Image.open(BytesIO(response.content))
            
            # Validate
            if not self.validate_image(image):
                return None
            
            # Resize to target size
            processed_image = self.resize_image(image)
            
            return processed_image
            
        except Exception as e:
            self.log_error(f"Failed to process image from {url}: {e}")
            return None
    
    def search_species(self, scientific_name: str, place_id: Optional[int] = None) -> List[Dict]:
        """
        Search iNaturalist for species observations
        
        Args:
            scientific_name: Scientific name of plant
            place_id: iNaturalist place ID (7161 for Philippines, None for Global)
            
        Returns:
            List of image URLs with metadata
        """
        params = {
            'taxon_name': scientific_name,
            'quality_grade': 'research',
            'photos': 'true',
            'per_page': 200,
            'order_by': 'votes'
        }
        
        if place_id:
            params['place_id'] = place_id
        
        try:
            response = requests.get(
                f'{self.api_base}/observations',
                params=params,
                timeout=30
            )
            
            if response.status_code != 200:
                self.log_error(f"HTTP {response.status_code} for {scientific_name}")
                return []
            
            data = response.json()
            observations = data.get('results', [])
            
            # Extract unique image URLs
            image_data = []
            seen_urls = set()
            
            for obs in observations:
                photos = obs.get('photos', [])
                for photo in photos[:2]:  # Max 2 per observation
                    url = photo.get('url', '').replace('square', 'medium')
                    
                    if url and url not in seen_urls:
                        seen_urls.add(url)
                        image_data.append({
                            'url': url,
                            'observation_id': obs.get('id'),
                            'observer': obs.get('user', {}).get('login', 'unknown'),
                            'date': obs.get('observed_on', 'unknown'),
                            'location': obs.get('place_guess', 'Philippines')
                        })
                    
                    if len(image_data) >= self.images_per_species * 2:
                        break
                
                if len(image_data) >= self.images_per_species * 2:
                    break
            
            return image_data
            
        except Exception as e:
            self.log_error(f"Exception searching iNaturalist for {scientific_name}: {e}")
            return []

    def search_philippine_plants(self, scientific_name: str) -> List[Dict]:
        """
        Search PhilippinePlants.org (via Cornell CUBIC) for plant images
        
        Args:
            scientific_name: Scientific name
            
        Returns:
            List of image URLs with metadata
        """
        # Cornell CUBIC search URL
        base_url = 'http://herbarium.bh.cornell.edu'
        search_url = f'{base_url}/cgi-bin/bhbase/cubic_gallery_public.pl'
        params = {'taxon_name': scientific_name}
        
        try:
            response = requests.get(search_url, params=params, timeout=30)
            if response.status_code != 200:
                self.log_error(f"HTTP {response.status_code} for {scientific_name} on PhilippinePlants")
                return []
            
            html = response.text
            image_data = []
            seen_urls = set()
            
            # Simple manual parsing of the gallery HTML
            # Images are in <img src='/CUBIC_IMAGES/...'>
            import re
            img_pattern = re.compile(r"<img\s+src='(/CUBIC_IMAGES/[^']+)'")
            matches = img_pattern.findall(html)
            
            for img_path in matches:
                # Get the larger version by removing .400.jpg if it exists
                # Or just use the URL provided
                full_url = f"{base_url}{img_path}"
                
                if full_url not in seen_urls:
                    seen_urls.add(full_url)
                    image_data.append({
                        'url': full_url,
                        'source': 'PhilippinePlants',
                        'observation_id': 'cubic_ext',
                        'observer': 'Cornell CUBIC',
                        'date': 'unknown',
                        'location': 'Philippines'
                    })
                
                if len(image_data) >= self.images_per_species:
                    break
            
            return image_data
            
        except Exception as e:
            self.log_error(f"Exception searching PhilippinePlants for {scientific_name}: {e}")
            return []
    
    def assign_split(self, index: int, total: int) -> str:
        """
        Assign image to train/val/test split
        
        Args:
            index: Image index
            total: Total images for species
            
        Returns:
            Split name ('train', 'val', or 'test')
        """
        # 70% train, 15% val, 15% test
        ratio = index / total
        
        if ratio < 0.70:
            return 'train'
        elif ratio < 0.85:
            return 'val'
        else:
            return 'test'
    
    def scrape_species(self, scientific_name: str, index: int, total: int):
        """
        Scrape and process images for a single species
        
        Args:
            scientific_name: Scientific name
            index: Current species index
            total: Total number of species
        """
        # Check if already completed
        if scientific_name in self.checkpoint:
            status = self.checkpoint[scientific_name].get('status')
            if status == 'completed':
                print(f"Skipping {scientific_name} (already completed)")
                self.stats['skipped'] += 1
                return
        
        print(f"\n[{index + 1}/{total}] Processing: {scientific_name}")
        
        safe_name = self.sanitize_name(scientific_name)
        
        # Create backup directory
        species_backup_dir = self.raw_dir / safe_name
        species_backup_dir.mkdir(exist_ok=True)
        
        # Search for images from multiple sources
        print(f"  Searching iNaturalist (Global)...")
        inat_images = self.search_species(scientific_name, place_id=getattr(self, 'place_id', None))
        
        print(f"  Searching PhilippinePlants.org...")
        ph_images = self.search_philippine_plants(scientific_name)
        
        # Combine and deduplicate if necessary (unlikely to have exact same URL)
        image_data = ph_images + inat_images
        
        if not image_data:
            print(f"  No images found from any source")
            self.checkpoint[scientific_name] = {
                'status': 'no_images',
                'count': 0,
                'timestamp': datetime.now().isoformat()
            }
            self.save_checkpoint()
            self.stats['errors'] += 1
            return
        
        print(f"  Found {len(image_data)} candidate images")
        
        # Download and process images
        downloaded = 0
        metadata_records = []
        split_counts = {'train': 0, 'val': 0, 'test': 0}
        
        # Shuffle for better split distribution
        random.shuffle(image_data)
        
        for img_info in image_data:
            if downloaded >= self.images_per_species:
                break
            
            # Download and process
            processed_image = self.download_and_process_image(img_info['url'])
            
            if processed_image is None:
                continue
            
            # Determine split
            split = self.assign_split(downloaded, self.images_per_species)
            split_counts[split] += 1
            
            # Create species folder in split
            species_split_dir = self.final_dir / split / safe_name
            species_split_dir.mkdir(exist_ok=True)
            
            # Save processed image
            filename = f"{safe_name}_{downloaded:04d}.jpg"
            processed_path = species_split_dir / filename
            
            try:
                processed_image.save(processed_path, 'JPEG', quality=95, optimize=True)
                downloaded += 1
                self.stats['total_images_processed'] += 1
                
                # Track metadata
                metadata_records.append({
                    'filename': filename,
                    'scientific_name': scientific_name,
                    'split': split,
                    'observation_id': img_info['observation_id'],
                    'observer': img_info['observer'],
                    'date': img_info['date'],
                    'location': img_info['location']
                })
                
            except Exception as e:
                self.log_error(f"Failed to save {filename}: {e}")
            
            # Rate limiting
            time.sleep(0.3)
        
        # Save metadata
        if metadata_records:
            meta_df = pd.DataFrame(metadata_records)
            meta_df.to_csv(species_backup_dir / 'metadata.csv', index=False)
        
        print(f"  Downloaded {downloaded}/{self.images_per_species} images")
        print(f"     Train: {split_counts['train']}, Val: {split_counts['val']}, Test: {split_counts['test']}")
        
        # Update checkpoint
        self.checkpoint[scientific_name] = {
            'status': 'completed' if downloaded >= self.images_per_species * 0.5 else 'incomplete',
            'count': downloaded,
            'splits': split_counts,
            'timestamp': datetime.now().isoformat()
        }
        self.save_checkpoint()
        
        self.stats['completed_species'] += 1
        self.stats['total_images_downloaded'] += downloaded
        
        # Rate limiting between species
        time.sleep(1)
    
    def scrape_all(self, species_list_file: str, limit: Optional[int] = None, place_id: Optional[int] = None, start_index: int = 1, end_index: Optional[int] = None):
        """
        Scrape all species from file
        
        Args:
            species_list_file: Path to file with species names (one per line)
            limit: Maximum species to process (ignored if end_index is set)
            place_id: Optional place ID filter
            start_index: 1-based start index
            end_index: 1-based end index
        """
        self.place_id = place_id
        # Read species list
        with open(species_list_file, 'r', encoding='utf-8') as f:
            lines = f.readlines()
        
        # Parse species names (handle format: "1. *Scientific name*")
        species_list = []
        for line in lines:
            line = line.strip()
            if not line:
                continue
            
            # Extract scientific name (between asterisks)
            if '*' in line:
                parts = line.split('*')
                if len(parts) >= 2:
                    species_list.append(parts[1].strip())
        
        total_available = len(species_list)
        self.stats['total_species'] = total_available
        
        # Apply Range Slicing logic
        # Convert 1-based start/end to 0-based Python indices
        py_start = max(0, start_index - 1)
        
        if end_index is not None:
            py_end = min(total_available, end_index)
            # If end is specified, it overrides limit
            species_subset = species_list[py_start:py_end]
            range_desc = f"Range: {start_index} to {end_index}"
        elif limit and limit > 0:
            # If no end specified but limit exists, take [start : start + limit]
            py_end = min(total_available, py_start + limit)
            species_subset = species_list[py_start:py_end]
            range_desc = f"Start: {start_index}, Limit: {limit}"
        else:
            # Process till end
            species_subset = species_list[py_start:]
            range_desc = f"Start: {start_index} to End"
            
        
        print("=" * 70)
        print("PlantToxifind Kaggle-Ready Dataset Scraper")
        print("=" * 70)
        print(f"Total species available: {total_available}")
        print(f"Selected Processing {range_desc}")
        print(f"Species to process: {len(species_subset)}")
        print(f"Target per species: {self.images_per_species} images")
        print(f"Image size: {self.target_size[0]}x{self.target_size[1]}")
        print(f"Estimated total: {len(species_subset) * self.images_per_species} images")
        print(f"Already completed: {len([s for s in self.checkpoint.values() if s.get('status') == 'completed'])}")
        print("=" * 70)
        
        # enumerate gives 0-based index relative to subset
        # we want to show the ACTUAL index from the full list
        for rel_idx, species in enumerate(species_subset):
            actual_idx = py_start + rel_idx
            try:
                self.scrape_species(species, actual_idx, total_available)
            except KeyboardInterrupt:
                print("\n\nInterrupted by user. Progress saved to checkpoint.")
                print("   Run again to resume from where you left off.")
                break
            except Exception as e:
                print(f"  Unexpected error: {e}")
                self.log_error(f"Unexpected error for {species}: {e}")
                self.stats['errors'] += 1
                continue
        
        # Final summary
        self.print_summary()
    
    def print_summary(self):
        """Print final summary"""
        print("\n" + "=" * 70)
        print("SCRAPING COMPLETE")
        print("=" * 70)
        print(f"Species processed: {self.stats['completed_species']}/{self.stats['total_species']}")
        print(f"Total images downloaded: {self.stats['total_images_downloaded']}")
        print(f"Total images processed: {self.stats['total_images_processed']}")
        print(f"Errors: {self.stats['errors']}")
        print(f"Skipped (already done): {self.stats['skipped']}")
        print("=" * 70)
        print(f"\nKaggle-ready dataset: {self.final_dir}")
        print(f"   Backup (raw metadata): {self.raw_dir}")
        print(f"Error log: {self.error_log_file}")
        print(f"Checkpoint: {self.checkpoint_file}")
        print("\nReady to upload to Kaggle.")

def main():
    """Main entry point"""
    import argparse
    
    parser = argparse.ArgumentParser(
        description='Scrape plant images from iNaturalist (Kaggle-ready format)'
    )
    parser.add_argument(
        '--species-file',
        type=str,
        default='../../docs/DATASET LIST.md',
        help='Path to species list file'
    )
    parser.add_argument(
        '--output',
        type=str,
        default='../../training_data',
        help='Output directory'
    )
    parser.add_argument(
        '--images-per-species',
        type=int,
        default=100,
        help='Target images per species (will be split 70/15/15)'
    )
    parser.add_argument(
        '--size',
        type=int,
        default=224,
        help='Target image size (square)'
    )
    parser.add_argument(
        '--start',
        type=int,
        default=1,
        help='Start index (1-based, inclusive)'
    )
    parser.add_argument(
        '--end',
        type=int,
        default=None,
        help='End index (1-based, inclusive)'
    )
    
    args = parser.parse_args()
    
    scraper = KaggleReadyScraper(
        output_dir=args.output,
        target_size=(args.size, args.size),
        images_per_species=args.images_per_species
    )
    
    place_id = 7161 if args.philippines_only else None
    
    # Calculate range-based limit if start/end provided
    # The scraping logic needs to be handled inside scrape_all to support slicing
    
    scraper.scrape_all(
        args.species_file, 
        limit=args.limit,
        place_id=place_id,
        start_index=args.start,
        end_index=args.end
    )

if __name__ == '__main__':
    main()
