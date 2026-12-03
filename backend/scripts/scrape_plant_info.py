"""
Web Scraper for Plant Information
Scrapes plant data from online databases (Wikipedia, ASPCA, etc.)
Creates a simplified CSV with only essential display fields
"""

import requests
from bs4 import BeautifulSoup
import pandas as pd
import time
from typing import Dict, Optional

class PlantInfoScraper:
    def __init__(self):
        self.session = requests.Session()
        self.session.headers.update({
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36'
        })
    
    def scrape_wikipedia(self, scientific_name: str) -> Optional[Dict]:
        """
        Scrape plant info from Wikipedia
        
        Returns:
            dict with common_name, description, toxic_level, how_toxic
        """
        try:
            # Search Wikipedia
            search_url = f"https://en.wikipedia.org/wiki/{scientific_name.replace(' ', '_')}"
            response = self.session.get(search_url, timeout=10)
            
            if response.status_code != 200:
                return None
            
            soup = BeautifulSoup(response.content, 'html.parser')
            
            # Extract common name
            common_name = scientific_name  # Default
            title = soup.find('h1', class_='firstHeading')
            if title:
                common_name = title.text.strip()
            
            # Extract description (first paragraph)
            description = ""
            content_div = soup.find('div', class_='mw-parser-output')
            if content_div:
                paragraphs = content_div.find_all('p', recursive=False)
                for p in paragraphs:
                    text = p.text.strip()
                    if len(text) > 50:  # Skip short paragraphs
                        description = text
                        break
            
            # Basic toxicity check (keyword search)
            page_text = soup.get_text().lower()
            toxic_level = "safe"
            how_toxic = "No known toxicity"
            
            if any(word in page_text for word in ['highly toxic', 'poisonous', 'deadly']):
                toxic_level = "toxic"
                how_toxic = "Contains toxic compounds. Avoid ingestion and contact."
            elif any(word in page_text for word in ['toxic', 'irritant', 'mildly toxic']):
                toxic_level = "caution"
                how_toxic = "May cause mild irritation. Handle with care."
            
            return {
                'scientific_name': scientific_name,
                'common_name': common_name,
                'toxic_level': toxic_level,
                'how_toxic': how_toxic,
                'description': description[:500] if description else "No description available."
            }
            
        except Exception as e:
            print(f"  Error scraping {scientific_name}: {e}")
            return None
    
    def scrape_all(self, species_list_file: str, output_csv: str):
        """
        Scrape all species from file
        
        Args:
            species_list_file: Path to DATASET LIST.md
            output_csv: Output CSV path
        """
        # Read species list
        with open(species_list_file, 'r', encoding='utf-8') as f:
            lines = f.readlines()
        
        # Parse species names
        species_list = []
        for line in lines:
            line = line.strip()
            if '*' in line:
                parts = line.split('*')
                if len(parts) >= 2:
                    species_list.append(parts[1].strip())
        
        print(f"Found {len(species_list)} species to scrape")
        print("=" * 60)
        
        results = []
        
        for idx, species in enumerate(species_list):
            print(f"[{idx + 1}/{len(species_list)}] Scraping: {species}")
            
            info = self.scrape_wikipedia(species)
            
            if info:
                results.append(info)
                print(f"  [OK] Success")
            else:
                # Add placeholder entry
                results.append({
                    'scientific_name': species,
                    'common_name': species,
                    'toxic_level': 'unknown',
                    'how_toxic': 'Toxicity information not available',
                    'description': 'Plant information not available.'
                })
                print(f"  [WARN] No data found - using placeholder")
            
            # Rate limiting
            time.sleep(1)
        
        # Save to CSV
        df = pd.DataFrame(results)
        df.to_csv(output_csv, index=False, encoding='utf-8')
        
        print("\n" + "=" * 60)
        print(f"Scraping complete!")
        print(f"Results saved to: {output_csv}")
        print(f"Total species: {len(results)}")
        print("=" * 60)
        
        # Show toxic level distribution
        print("\nToxic Level Distribution:")
        print(df['toxic_level'].value_counts())

def main():
    """Main entry point"""
    import argparse
    
    parser = argparse.ArgumentParser(description='Scrape plant information from web')
    parser.add_argument('--species-file', type=str, 
                       default='../../docs/DATASET LIST.md',
                       help='Path to species list')
    parser.add_argument('--output', type=str,
                       default='../../docs/plant_database.csv',
                       help='Output CSV file')
    
    args = parser.parse_args()
    
    scraper = PlantInfoScraper()
    scraper.scrape_all(args.species_file, args.output)

if __name__ == '__main__':
    main()
