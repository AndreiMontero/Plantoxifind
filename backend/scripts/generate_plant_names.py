import csv
import os

def generate():
    labels_file = 'mobile/assets/model/labels.txt'
    csv_file = 'dataset/Revised 2 DATASET - Plant Toxicity List.csv'
    
    with open(labels_file, encoding='utf-8') as f:
        labels = [line.strip() for line in f if line.strip()]

    csv_files = [
        'dataset/Revised 2 DATASET - Plant Toxicity List.csv',
        'dataset/plant info/Plant-Toxicity-List-UPDATED - Plant Toxicity List.csv',
    ]

    csv_map = {}
    for csv_file in csv_files:
        if not os.path.exists(csv_file):
            continue
        with open(csv_file, encoding='utf-8') as f:
            rows = list(csv.DictReader(f))
        for r in rows:
            sci = r.get('Scientific Name', '').strip().replace('_', ' ').lower()
            comm = r.get('Common Name', '').strip()
            danger = r.get('Toxicity Level', r.get('Toxic Level', r.get('Danger Level', ''))).strip().lower()
            if sci and sci not in csv_map:
                primary_comm = comm.split(',')[0].strip()
                csv_map[sci] = (primary_comm, danger)

    MANUAL_OVERRIDES = {
        'Aechmea': ('Urn Plant', 'safe'),
        'Aeonium': ('Tree Houseleek', 'safe'),
        'Aglaonema': ('Chinese Evergreen', 'toxic'),
        'Alocasia': ('Elephant Ear', 'toxic'),
        'Aloe_vera': ('Aloe Vera', 'caution'),
        'Astrophytum': ('Star Cactus', 'safe'),
        'Begonia': ('Begonia', 'toxic'),
        'Bougainvillea': ('Bougainvillea', 'caution'),
        'Bromelia': ('Bromeliad', 'safe'),
        'Bulbophyllum': ('Bulbophyllum Orchid', 'safe'),
        'Cattleya': ('Cattleya Orchid', 'safe'),
        'Chrysanthemum': ('Chrysanthemum', 'toxic'),
        'Citrus_maxima': ('Pomelo', 'safe'),
        'Citrus_sinensis': ('Orange', 'safe'),
        'Cleistocactus': ('Golden Torch Cactus', 'safe'),
        'Cocos_nucifera': ('Coconut Palm', 'safe'),
        'Copiapoa': ('Copiapoa Cactus', 'safe'),
        'Dendrobium': ('Dendrobium Orchid', 'safe'),
        'Disocactus': ('Orchid Cactus', 'safe'),
        'Dypsis_lutescens': ('Areca Palm', 'safe'),
        'Epidendrum': ('Star Orchid', 'safe'),
        'Epiphyllum': ('Queen of the Night', 'safe'),
        'Ferocactus': ('Barrel Cactus', 'safe'),
        'Ficus_elastica': ('Rubber Plant', 'caution'),
        'Gardenia jasminoides, Gardenia': ('Gardenia', 'toxic'),
        'Gasteria': ('Ox Tongue', 'safe'),
        'Geranium': ('Geranium', 'caution'),
        'Gladiolus': ('Gladiolus', 'toxic'),
        'Golden Pothos-Epipremnum aureum': ('Golden Pothos', 'toxic'),
        'Graptopetalum': ('Ghost Plant', 'safe'),
        'Guzmania': ('Scarlet Star Bromeliad', 'safe'),
        'Gymnocalycium': ('Chin Cactus', 'safe'),
        'Hatiora': ('Easter Cactus', 'safe'),
        'Haworthia': ('Zebra Cactus', 'safe'),
        'Hibiscus': ('Gumamela (Hibiscus)', 'safe'),
        'Hydrangea': ('Hydrangea', 'toxic'),
        'Insulin plant-Chamaecostus': ('Insulin Plant', 'safe'),
        'Ixora': ('Santan', 'safe'),
        'Lantana': ('Lantana (Kantutay)', 'toxic'),
        'Lithops': ('Living Stone', 'safe'),
        'Mammillaria': ('Pincushion Cactus', 'safe'),
        'Melocactus': ("Turk's Cap Cactus", 'safe'),
        'Musa_paradisiaca': ('Banana Plant', 'safe'),
        'Mussaenda': ('Doña Aurora', 'safe'),
        'NON PLANT': ('No Plant Detected', 'safe'),
        'Neoregelia': ('Blushing Bromeliad', 'safe'),
        'Notocactus': ('Ball Cactus', 'safe'),
        'Oncidium': ('Dancing Lady Orchid', 'safe'),
        'Opuntia': ('Prickly Pear', 'caution'),
        'Pelargonium': ('Storksbill Geranium', 'caution'),
        'Petunia': ('Petunia', 'safe'),
        'Phalaenopsis': ('Moth Orchid', 'safe'),
        'Philodendron': ('Philodendron', 'toxic'),
        'Rebutia': ('Crown Cactus', 'safe'),
        'Rhipsalis': ('Mistletoe Cactus', 'safe'),
        'Rhododendron': ('Azalea (Rhododendron)', 'toxic'),
        'Rosa': ('Rose', 'safe'),
        'Schlumbergera': ('Christmas Cactus', 'safe'),
        'Sempervivum': ('Houseleek', 'safe'),
        'Spathiphyllum': ('Peace Lily', 'toxic'),
        'Sulcorebutia': ('Sulcorebutia Cactus', 'safe'),
        'Ti Plant-Cordyline fruticosa': ('Ti Plant', 'caution'),
        'Tillandsia': ('Air Plant', 'safe'),
        'Vanda': ('Vanda Orchid', 'safe'),
        'Viola': ('Pansy', 'safe'),
        'Vriesea': ('Flaming Sword', 'safe'),
        'Wrightia Antidysentrica-White Angel': ('White Angel', 'caution'),
        'Zamioculcas_zamiifolia': ('ZZ Plant', 'toxic'),
        'manual_images': ('Manual Scan', 'safe'),
    }
    lines = []
    lines.append('// GENERATED FILE - Offline Plant Names & Danger Levels for zero-latency camera preview')
    lines.append('class PlantNames {')
    lines.append('  static const Map<String, String> commonNames = {')
    missing = []
    for l in labels:
        if l in MANUAL_OVERRIDES:
            comm, _ = MANUAL_OVERRIDES[l]
        else:
            sci = l.replace('_', ' ').lower()
            comm, _ = csv_map.get(sci, (l.replace('_', ' '), 'unknown'))
            comm = comm.split('(')[0].strip()
            if not comm or comm.lower() == sci:
                missing.append(l)
                comm = l.replace('_', ' ')
        comm_escaped = comm.replace("'", "\\'")
        lines.append(f"    '{l}': '{comm_escaped}',")
    lines.append('  };')
    print(f'Unmatched common names: {len(missing)} out of {len(labels)}')
    if missing:
        print('First 10 missing:', missing[:10])
    lines.append('')
    lines.append('  static const Map<String, String> dangerLevels = {')
    for l in labels:
        if l in MANUAL_OVERRIDES:
            _, danger = MANUAL_OVERRIDES[l]
        else:
            sci = l.replace('_', ' ').lower()
            _, danger = csv_map.get(sci, ('', 'caution'))
        d_clean = danger if danger in ('toxic', 'caution', 'safe') else 'caution'
        lines.append(f"    '{l}': '{d_clean}',")
    lines.append('  };')
    lines.append('')
    lines.append('  static String getCommonName(String label) {')
    lines.append('    if (label == "NON PLANT" || label == "NON_PLANT") return "No Plant Detected";')
    lines.append('    return commonNames[label] ?? label.replaceAll("_", " ");')
    lines.append('  }')
    lines.append('')
    lines.append('  static String getDangerLevel(String label) {')
    lines.append('    return dangerLevels[label] ?? "caution";')
    lines.append('  }')
    lines.append('}')
    lines.append('')

    os.makedirs('mobile/lib/core/constants', exist_ok=True)
    out_path = 'mobile/lib/core/constants/plant_names.dart'
    with open(out_path, 'w', encoding='utf-8') as f:
        f.write('\n'.join(lines))
    print(f'Successfully generated {out_path} with {len(labels)} plant names!')

if __name__ == '__main__':
    generate()
