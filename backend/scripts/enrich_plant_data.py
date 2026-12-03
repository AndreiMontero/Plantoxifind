import requests
import boto3
import json
import time
from decimal import Decimal

# AWS Configuration
REGION = 'ap-southeast-1'
TABLE_NAME = 'PlanToxiFindPlants'

dynamodb = boto3.resource('dynamodb', region_name=REGION)
table = dynamodb.Table(TABLE_NAME)

# High-Quality Toxicological Data for the first 10 Plants
ENRICHED_DATA = {
    "Codiaeum variegatum": {
        "family": "Euphorbiaceae",
        "danger_level": "Caution",
        "toxicity_source": "Milky sap in stems and leaves",
        "symptoms": "Skin irritation (dermatitis), swelling of mouth/throat if chewed, vomiting, and diarrhea if ingested.",
        "first_aid": "Wash skin with soap and water. If ingested, rinse mouth and seek medical advice. Do not induce vomiting."
    },
    "Aglaonema commutatum": {
        "family": "Araceae",
        "danger_level": "Caution",
        "toxicity_source": "Calcium oxalate crystals in all parts",
        "symptoms": "Intense burning of the lips and mouth, excessive salivation, and swelling of the throat.",
        "first_aid": "Rinse mouth thoroughly. Drink cold water or milk to soothe the throat. Seek medical help if swelling hinders breathing."
    },
    "Caladium bicolor": {
        "family": "Araceae",
        "danger_level": "Toxic",
        "toxicity_source": "Calcium oxalate crystals and asparagine",
        "symptoms": "Immediate burning, severe swelling of the tongue and throat, inability to speak, and potential airway obstruction.",
        "first_aid": "Rinse mouth with cool water. Apply cold compresses to the mouth area. Seek emergency medical attention if breathing is difficult."
    },
    "Epipremnum aureum": {
        "family": "Araceae",
        "danger_level": "Caution",
        "toxicity_source": "Insoluble calcium oxalates",
        "symptoms": "Oral irritation, intense burning, drooling, vomiting, and difficulty swallowing.",
        "first_aid": "Rinse mouth with water or milk. Contact poison control if large amounts are ingested."
    },
    "Dracaena trifasciata": {
        "family": "Asparagaceae",
        "danger_level": "Caution",
        "toxicity_source": "Saponins in leaves",
        "symptoms": "Nausea, vomiting, and diarrhea. More dangerous for pets (cats/dogs) than humans.",
        "first_aid": "Drink plenty of water. If symptoms persist or in case of pet ingestion, seek professional help."
    },
    "Tradescantia zebrina": {
        "family": "Commelinaceae",
        "danger_level": "Caution",
        "toxicity_source": "Sap (contact irritant)",
        "symptoms": "Mild skin rash or itching upon contact. Redness of the eyes if touched after handling.",
        "first_aid": "Wash affected skin with soap and water. Flush eyes with clean water for 15 minutes."
    },
    "Catharanthus roseus": {
        "family": "Apocynaceae",
        "danger_level": "Toxic",
        "toxicity_source": "Alkaloids (vincristine and vinblastine)",
        "symptoms": "Hallucinations, severe stomach cramps, muscle tremors, and potential organ damage if ingested in quantity.",
        "first_aid": "DO NOT WAIT for symptoms. Seek immediate medical attention or contact poison control."
    },
    "Dieffenbachia seguine": {
        "family": "Araceae",
        "danger_level": "Toxic",
        "toxicity_source": "Calcium oxalate Raphides",
        "symptoms": "Instant burning sensation, massive swelling of the tongue (preventing speech), and possible closure of the throat.",
        "first_aid": "Immediately rinse mouth. Cold milk can help. Seek URGENT medical attention for throat swelling."
    },
    "Coleus scutellarioides": {
        "family": "Lamiaceae",
        "danger_level": "Safe",
        "toxicity_source": "None (Non-toxic to humans)",
        "symptoms": "Generally safe. Rare mild skin irritation for highly sensitive individuals.",
        "first_aid": "None usually required. Wash hands after handling if skin is sensitive."
    },
    "Syngonium podophyllum": {
        "family": "Araceae",
        "danger_level": "Caution",
        "toxicity_source": "Calcium oxalate crystals",
        "symptoms": "Mouth irritation, vomiting, and localized swelling.",
        "first_aid": "Rinse mouth. Drink milk. Seek medical attention if symptoms are severe."
    }
}

def get_inaturalist_data(scientific_name):
    """Fetch family and image URLs from iNaturalist"""
    print(f"Fetching data for {scientific_name}...")
    
    # 1. Get Family
    taxon_url = f"https://api.inaturalist.org/v1/taxa?q={scientific_name}"
    family = "Unknown"
    try:
        r = requests.get(taxon_url, timeout=10)
        data = r.json()
        if data['results']:
            # Taxon result - find the ancestor that is a family
            taxon = data['results'][0]
            for ancestor in taxon.get('ancestors', []):
                if ancestor.get('rank') == 'family':
                    family = ancestor.get('name')
                    break
    except Exception as e:
        print(f"  Error fetching taxon: {e}")

    # 2. Get Images
    obs_url = f"https://api.inaturalist.org/v1/observations?taxon_name={scientific_name}&photos=true&per_page=5&quality_grade=research"
    images = []
    try:
        r = requests.get(obs_url, timeout=10)
        data = r.json()
        for res in data['results']:
            for photo in res.get('photos', []):
                url = photo.get('url', '').replace('square', 'medium')
                if url:
                    images.append(url)
            if len(images) >= 5: break
    except Exception as e:
        print(f"  Error fetching images: {e}")

    return family, images[:5]

def enrich_and_update():
    """Update DynamoDB with enriched data"""
    for name, static_data in ENRICHED_DATA.items():
        # Get dynamic data
        family, images = get_inaturalist_data(name)
        
        # Override family if we found a better one, else use static
        if family != "Unknown":
            static_data['family'] = family
        
        # Update DynamoDB
        print(f"Updating {name} in DynamoDB...")
        try:
            table.update_item(
                Key={'scientific_name': name},
                UpdateExpression="SET #fam = :f, danger_level = :d, toxicity_source = :ts, symptoms = :s, first_aid = :fa, image_references = :i",
                ExpressionAttributeNames={
                    '#fam': 'family'
                },
                ExpressionAttributeValues={
                    ':f': static_data['family'],
                    ':d': static_data['danger_level'],
                    ':ts': static_data['toxicity_source'],
                    ':s': static_data['symptoms'],
                    ':fa': static_data['first_aid'],
                    ':i': images
                }
            )
            print(f"  [SUCCESS] {name} updated")
        except Exception as e:
            print(f"  [FAILED] {name}: {e}")
        
        # Respect API rate limits
        time.sleep(1)

if __name__ == "__main__":
    enrich_and_update()
    print("\nEnrichment complete for first 10 plants!")
