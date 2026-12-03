import csv
import re

def generate():
    with open('mobile/assets/model/labels.txt', encoding='utf-8') as f:
        labels = {line.strip().replace('_', ' ').lower() for line in f if line.strip() and line.strip().lower() not in ('non plant', 'manual images')}

    with open('dataset/Revised 2 DATASET - Plant Toxicity List.csv', encoding='utf-8') as f:
        reader = csv.DictReader(f)
        csv_rows = list(reader)

    all_sci = set(labels)
    all_comm = set()

    for r in csv_rows:
        sci = r.get('Scientific Name', '').strip().lower()
        if sci:
            all_sci.add(sci)
        comm = r.get('Common Name', '').strip().lower()
        if comm:
            parts = re.split(r'[\(\)/,]', comm)
            for p in parts:
                p_clean = p.strip()
                if len(p_clean) > 2:
                    all_comm.add(p_clean)

    sorted_sci = sorted(list(all_sci))
    sorted_comm = sorted(list(all_comm))

    dart_code = []
    dart_code.append('// GENERATED FILE - DO NOT EDIT MANUALLY')
    dart_code.append('// Sourced from `labels.txt` (offline TFLite classes) & `Revised 2 DATASET - Plant Toxicity List.csv` (DynamoDB)')
    dart_code.append('')
    dart_code.append('class DatasetCatalog {')
    dart_code.append('  /// All verified scientific names and genus classes in the PlanToxiFind dataset.')
    dart_code.append('  static const Set<String> verifiedScientificNames = {')
    for s in sorted_sci:
        escaped = s.replace("'", "\\'")
        dart_code.append(f"    '{escaped}',")
    dart_code.append('  };')
    dart_code.append('')
    dart_code.append('  /// Verified common names and aliases in the PlanToxiFind dataset.')
    dart_code.append('  static const Set<String> verifiedCommonNames = {')
    for c in sorted_comm:
        escaped = c.replace("'", "\\'")
        dart_code.append(f"    '{escaped}',")
    dart_code.append('  };')
    dart_code.append('')
    dart_code.append('  /// Validates whether a plant species belongs to the verified PlanToxiFind dataset.')
    dart_code.append('  static bool containsSpecies({String? scientificName, String? commonName}) {')
    dart_code.append("    final rawSci = (scientificName ?? '').trim().toLowerCase().replaceAll('_', ' ');")
    dart_code.append("    final cleanSci = rawSci.replaceAll(RegExp(r'\\s*\\([^)]*\\)'), '').trim();")
    dart_code.append('')
    dart_code.append("    if (cleanSci.isNotEmpty && cleanSci != 'unknown') {")
    dart_code.append('      if (verifiedScientificNames.contains(rawSci) || verifiedScientificNames.contains(cleanSci)) {')
    dart_code.append('        return true;')
    dart_code.append('      }')
    dart_code.append('')
    dart_code.append("      final words = cleanSci.split(RegExp(r'[\\s\\.\\,]+')).where((w) => w.isNotEmpty).toList();")
    dart_code.append('      if (words.length >= 2) {')
    dart_code.append("        final binomial = '${words[0]} ${words[1]}';")
    dart_code.append('        if (verifiedScientificNames.contains(binomial)) {')
    dart_code.append('          return true;')
    dart_code.append('        }')
    dart_code.append('      }')
    dart_code.append('')
    dart_code.append('      // Genus matching for genus-level dataset classes (e.g. Begonia, Aglaonema)')
    dart_code.append('      if (words.isNotEmpty && verifiedScientificNames.contains(words[0])) {')
    dart_code.append('        return true;')
    dart_code.append('      }')
    dart_code.append('      return false;')
    dart_code.append('    }')
    dart_code.append('')
    dart_code.append('    // Fallback to common name if scientific name is Unknown')
    dart_code.append("    final rawComm = (commonName ?? '').trim().toLowerCase();")
    dart_code.append('    if (rawComm.isNotEmpty) {')
    dart_code.append('      if (verifiedCommonNames.contains(rawComm)) return true;')
    dart_code.append("      final parts = rawComm.split(RegExp(r'[\\(\\)\\/\\,]')).map((s) => s.trim()).where((s) => s.length > 2);")
    dart_code.append('      for (final part in parts) {')
    dart_code.append('        if (verifiedCommonNames.contains(part)) return true;')
    dart_code.append('      }')
    dart_code.append('    }')
    dart_code.append('')
    dart_code.append('    return false;')
    dart_code.append('  }')
    dart_code.append('}')
    dart_code.append('')

    import os
    os.makedirs('mobile/lib/core/constants', exist_ok=True)
    with open('mobile/lib/core/constants/dataset_catalog.dart', 'w', encoding='utf-8') as f:
        f.write('\n'.join(dart_code))
    print('Generated mobile/lib/core/constants/dataset_catalog.dart successfully!')

if __name__ == '__main__':
    generate()
