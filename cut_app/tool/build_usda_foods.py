"""Builds assets/foods/foods_usda.json from USDA's public-domain FNDDS data.

Download "Survey Foods (FNDDS)" as JSON from
https://fdc.nal.usda.gov/download-datasets, then run from cut_app:

    python tool/build_usda_foods.py path/to/survey_food.zip
"""
import json
import re
import sys
import zipfile

OUTPUT = 'assets/foods/foods_usda.json'

# Near-duplicates, ingredients and things nobody logs by hand.
SKIP_NAME = re.compile(
    r'NS as to|baby|infant|toddler|formula|reduced sodium|low sodium|reduced fat'
    r'|fat added|cooked with (oil|butter|margarine)|made with|for use|ingredient'
    r'|frozen|diet|imitation|lactose|decaffeinated|calcium added|puerto rican'
    r'|home recipe|excluding|including|carrots, broccoli|dry mix|gluten free'
    r'|sugar.free|reconstituted|, coated|skin (not )?eaten|from fresh'
    r'|school|lunch|K\'s|powder', re.I)
SKIP_CATEGORY = re.compile(
    r'baby|formula|not included|on a sandwich|tap water|substitutes|diet', re.I)
SKIP_PORTION = re.compile(r'not specified|guideline|fl oz|NFS|cubic|yield|^1 oz', re.I)
MAX_NAME = 48


def clean_name(name):
    name = re.sub(r',? ?NFS\b', '', name)
    name = re.sub(r', no added fat', '', name)
    name = name.replace('Soybean curd', 'Tofu')
    return re.sub(r'\s+', ' ', name).strip(' ,')


def number(value):
    return int(value) if value == int(value) else value


def servings(food):
    result = []
    for p in sorted(food['foodPortions'], key=lambda p: p['sequenceNumber']):
        label, grams = p.get('portionDescription', ''), p['gramWeight']
        if grams <= 0 or not label or SKIP_PORTION.search(label) or len(label) > 28:
            continue
        if all(label != s['label'] for s in result):
            result.append({'label': label, 'grams': number(round(grams, 1))})
    return result[:3]


def main(path):
    with zipfile.ZipFile(path) as z:
        foods = json.loads(z.read(z.namelist()[0]))['SurveyFoods']

    seen, result = set(), []
    for food in foods:
        name = food['description']
        category = food['wweiaFoodCategory']['wweiaFoodCategoryDescription']
        if SKIP_NAME.search(name) or SKIP_CATEGORY.search(category):
            continue
        name = clean_name(name)
        if len(name) > MAX_NAME or name.lower() in seen:
            continue

        amounts = {n['nutrient']['number']: n['amount'] for n in food['foodNutrients']}
        if not amounts.get('208'):
            continue
        seen.add(name.lower())
        result.append({
            'name': name,
            'kcal': number(round(amounts['208'], 1)),
            'carbs': number(round(amounts['205'], 1)),
            'fat': number(round(amounts['204'], 1)),
            'protein': number(round(amounts['203'], 1)),
            'servings': servings(food),
        })

    result.sort(key=lambda f: f['name'].lower())
    rows = ',\n'.join(json.dumps(f, ensure_ascii=False) for f in result)
    with open(OUTPUT, 'w', encoding='utf-8', newline='\n') as out:
        out.write(f'[\n{rows}\n]\n')
    print(f'{len(result)} foods written to {OUTPUT}')


if __name__ == '__main__':
    main(sys.argv[1])
