"""
Get Plant Information Lambda Handler
Retrieves plant species data including toxicity information
"""

import json
import boto3
import os
import urllib.parse
import urllib.request
from handlers.utils import cors_response

dynamodb = boto3.resource('dynamodb')
table_name = os.environ.get('PLANTS_TABLE', 'PlanToxiFindPlants')
table = dynamodb.Table(table_name)

def get_gbif_botanical_authority(scientific_name):
    """
    Queries the free, public GBIF Species Match API (indexing PNH, PUH, and global taxonomy).
    Returns verified botanical authority and institutional citation.
    """
    if not scientific_name or scientific_name.strip() in ('Unknown', ''):
        return None
    
    clean_name = scientific_name.replace('_', ' ').strip()
    encoded = urllib.parse.quote(clean_name)
    url = f"https://api.gbif.org/v1/species/match?name={encoded}"
    
    try:
        req = urllib.request.Request(url, headers={'User-Agent': 'PlanToxiFind/1.0'})
        with urllib.request.urlopen(req, timeout=4) as resp:
            data = json.loads(resp.read().decode('utf-8'))
        
        if data.get('matchType') in ('EXACT', 'FUZZY') and data.get('confidence', 0) >= 70:
            return {
                'canonical_name': data.get('canonicalName', clean_name),
                'scientific_name_with_authority': data.get('scientificName', clean_name),
                'taxonomic_status': data.get('status', 'ACCEPTED'),
                'family': data.get('family', 'Unknown'),
                'gbif_key': data.get('usageKey'),
                'authority_citation': "Co's Digital Flora of the Philippines (CDFP) & GBIF (Philippine National Herbarium / PUH Index)",
                'toxicology_reference': "DOH-PITAHC Monographs & Dr. Quisumbing's Medicinal Plants of the Philippines (National Museum)"
            }
    except Exception as e:
        print(f"GBIF API lookup warning for {clean_name}: {e}")
    
    return None

_MODEL_CLASSES = None
_CATALOG_ENTRIES = None

def get_model_classes():
    global _MODEL_CLASSES
    if _MODEL_CLASSES is None:
        _MODEL_CLASSES = set()
        labels_path = os.path.join(os.path.dirname(__file__), 'labels.txt')
        if os.path.exists(labels_path):
            try:
                with open(labels_path, 'r', encoding='utf-8') as f:
                    _MODEL_CLASSES = set(line.strip() for line in f if line.strip())
            except Exception as e:
                print(f"Error loading labels.txt: {e}")
    return _MODEL_CLASSES

def get_catalog_entries():
    global _CATALOG_ENTRIES
    if _CATALOG_ENTRIES is None:
        _CATALOG_ENTRIES = []
        cat_path = os.path.join(os.path.dirname(__file__), 'catalog_lookup.json')
        if os.path.exists(cat_path):
            try:
                with open(cat_path, 'r', encoding='utf-8') as f:
                    _CATALOG_ENTRIES = json.load(f)
            except Exception as e:
                print(f"Error loading catalog_lookup.json: {e}")
    return _CATALOG_ENTRIES

def resolve_catalog_species(raw_label):
    """
    Resolves any plant name (common name, Tagalog name, or scientific name) against:
    1. Bundled Philippine botanical catalog lookup (495 species with common/local/scientific names)
    2. Model training classes (labels.txt)
    3. Live PlanToxiFindPlants DynamoDB table (fallback)
    
    Returns dict:
    {
        'is_existing_class': bool,
        'candidate_type': 'AUGMENTATION' or 'EXPANSION',
        'canonical_name': str,
        'target_folder': str,
        'common_name': str,
        'danger_level': str,
        'description': str
    }
    """
    if not raw_label:
        return {
            'is_existing_class': False,
            'candidate_type': 'EXPANSION',
            'canonical_name': 'Unknown',
            'target_folder': 'Unknown',
            'common_name': 'Unknown',
            'danger_level': 'caution',
            'description': ''
        }

    clean_label = raw_label.strip()
    norm_name = clean_label.replace('_', ' ')
    norm_underscore = clean_label.replace(' ', '_')
    target_lower = clean_label.lower()

    # 1. High-speed In-Memory Botanical Catalog Match (Matches Common Name, Tagalog Name, Scientific Name)
    catalog = get_catalog_entries()
    for p in catalog:
        c_name = str(p.get('common_name', '')).lower()
        s_name = str(p.get('scientific_name', '')).lower()
        l_name = str(p.get('local_name', '')).lower()
        
        # Check exact or normalized matches
        if (target_lower == c_name or 
            target_lower == s_name or 
            target_lower == l_name or 
            target_lower == s_name.replace(' ', '_') or 
            target_lower in c_name.split(' / ') or 
            target_lower in [x.strip() for x in c_name.split(',')]):
            sci = p.get('scientific_name')
            target_folder = sci.replace(' ', '_')
            return {
                'is_existing_class': True,
                'candidate_type': 'AUGMENTATION',
                'canonical_name': sci,
                'target_folder': target_folder,
                'common_name': p.get('common_name') or clean_label,
                'danger_level': p.get('danger_level', 'caution'),
                'description': p.get('description', '')
            }

    # 2. Check if normalized name matches model classes directly (labels.txt)
    model_classes = get_model_classes()
    for candidate in [norm_underscore, clean_label, norm_name]:
        for mc in model_classes:
            if candidate.lower() == mc.lower():
                sci = mc.replace('_', ' ')
                return {
                    'is_existing_class': True,
                    'candidate_type': 'AUGMENTATION',
                    'canonical_name': sci,
                    'target_folder': mc,
                    'common_name': clean_label,
                    'danger_level': 'caution',
                    'description': ''
                }

    # 3. Fallback: Direct DynamoDB get by exact or space-normalized scientific_name
    for candidate in [clean_label, norm_name, norm_underscore]:
        try:
            res = table.get_item(Key={'scientific_name': candidate})
            if 'Item' in res:
                item = res['Item']
                sci = item.get('scientific_name')
                return {
                    'is_existing_class': True,
                    'candidate_type': 'AUGMENTATION',
                    'canonical_name': sci,
                    'target_folder': sci.replace(' ', '_'),
                    'common_name': item.get('common_name') or clean_label,
                    'danger_level': item.get('danger_level') or item.get('toxic_level') or 'caution',
                    'description': item.get('description', '')
                }
        except Exception:
            pass

    # 3. Check PlanToxiFindPlants by scanning for common_name or local_name match
    try:
        from boto3.dynamodb.conditions import Attr
        res = table.scan(
            FilterExpression=Attr('common_name').eq(clean_label) | Attr('common_name').eq(norm_name)
        )
        items = res.get('Items', [])
        if not items:
            all_plants = table.scan(
                ProjectionExpression='scientific_name, common_name, local_name, danger_level, toxic_level, description'
            ).get('Items', [])
            target_lower = clean_label.lower()
            for p in all_plants:
                c_name = str(p.get('common_name', '')).lower()
                s_name = str(p.get('scientific_name', '')).lower()
                l_name = str(p.get('local_name', '')).lower()
                if target_lower == c_name or target_lower == s_name or target_lower == l_name or target_lower in c_name.split(' / '):
                    items = [p]
                    break
        
        if items:
            item = items[0]
            sci = item.get('scientific_name')
            target_folder = sci.replace(' ', '_')
            return {
                'is_existing_class': True,
                'candidate_type': 'AUGMENTATION',
                'canonical_name': sci,
                'target_folder': target_folder,
                'common_name': item.get('common_name') or clean_label,
                'danger_level': item.get('danger_level') or item.get('toxic_level') or 'caution',
                'description': item.get('description', '')
            }
    except Exception as e:
        print(f"Catalog scan lookup warning: {e}")

    # 4. If truly not found in database or model, it is a new species (EXPANSION)
    return {
        'is_existing_class': False,
        'candidate_type': 'EXPANSION',
        'canonical_name': clean_label,
        'target_folder': norm_underscore,
        'common_name': clean_label,
        'danger_level': 'caution',
        'description': ''
    }

def lambda_handler(event, context):
    """
    Get plant information by scientific name
    
    Path Parameters:
        name: Scientific name of plant (URL encoded)
    
    Returns:
        200: Plant information
        404: Plant not found
        500: Server error
    """
    
    try:
        # Get scientific name from path parameters
        scientific_name = event.get('pathParameters', {}).get('name', '')
        
        # URL decode
        scientific_name = urllib.parse.unquote(scientific_name)
        
        if not scientific_name:
            return cors_response(400, {'error': 'Missing scientific name parameter'})
        
        # Query DynamoDB
        response = table.get_item(
            Key={'scientific_name': scientific_name}
        )
        
        if 'Item' not in response:
            return cors_response(404, {
                'error': 'Plant not found',
                'scientific_name': scientific_name,
                'message': 'This plant species is not in our database'
            })
        
        plant_info = response['Item']
        
        # Return all enriched fields for mobile app
        display_info = {
            'scientific_name': plant_info.get('scientific_name'),
            'common_name': plant_info.get('common_name'),
            'family': plant_info.get('family'),
            'toxic_level': plant_info.get('toxic_level'),
            'danger_level': plant_info.get('danger_level'),
            'how_toxic': plant_info.get('how_toxic'),
            'toxicity_source': plant_info.get('toxicity_source'),
            'description': plant_info.get('description'),
            'symptoms': plant_info.get('symptoms'),
            'first_aid': plant_info.get('first_aid'),
            'image_references': plant_info.get('image_references', []),
            'primary_uses': plant_info.get('primary_uses', ''),
            'edibility_status': plant_info.get('edibility_status', ''),
        }
        
        return cors_response(200, display_info)
        
    except Exception as e:
        print(f"Error: {str(e)}")
        return cors_response(500, {'error': 'Internal server error'})
