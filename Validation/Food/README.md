# Food logging validation

How typed and photo meal logging were tested before shipping. Data isn't committed; download links below.

**Typed meals (NutriBench v1, WWEIA "natural" split, 200 shuffled meals, seed 7).**
`swiftc -O nutribench.swift -o nb && ./nb wweia.json foods.json pipeline 200 out.jsonl && python3 score_text.py out.jsonl`
runs Apple's on-device model (the same one the iPhone uses) on a Mac with Apple Intelligence.

| Approach | Mean miss | Median miss | Protein miss | Within 20% |
|---|---|---|---|---|
| Model estimates calories directly | 121 kcal | 91 kcal | 5.4 g | 38% |
| Split → USDA match → rule-based portions (shipped) | 107 kcal | 60 kcal | 4.3 g | 50% |

Caveat: NutriBench meals are written from USDA food names, so real typing may match a little less cleanly.
The review screen exists for that.

**Photos (Nutrition5k overhead test split, 162 plates).** `nutrition5k_vlm.py` runs on-device-sized vision models
through MLX; `score_photo.py` scores them. Qwen3-VL-2B and -4B both name most of each plate but can't judge portions
(median calorie miss 108 and 85 kcal), so DOOP's photo logging (in progress) will name the foods and let you set the amounts.

Data: NutriBench at huggingface.co/datasets/dongx1997/NutriBench, Nutrition5k at github.com/google-research-datasets/Nutrition5k,
USDA FNDDS 2021–2023 at fdc.nal.usda.gov (`foods.json` is built from it and ships in `App/Resources/`).
