# Nutrition5k photo eval for on-device vision-language models (MLX = what would run on iPhone via MLX Swift).
# usage: vlm.py <model> <n> <out.jsonl>
import sys, json, csv, re, time, os
from mlx_vlm import load, generate
from mlx_vlm.prompt_utils import apply_chat_template
from mlx_vlm.utils import load_config

model_id, n, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
IMG = os.path.expanduser("~/doop-eval/n5k/img")
lab = {}
for r in csv.reader(open(os.path.expanduser("~/doop-eval/n5k/cafe1.csv"))):
    lab[r[0]] = {"kcal": float(r[1]), "mass": float(r[2]), "fat": float(r[3]), "carb": float(r[4]), "protein": float(r[5]),
                 "items": [(r[i], float(r[i + 1])) for i in range(7, len(r), 7)]}

PROMPT = ("This is a photo of one plate of food taken from above. List every food on the plate with your best estimate of its "
          "weight in grams and its nutrition. Reply with JSON only, as a list of objects with keys: "
          "food, grams, kcal, protein, carb, fat.")

model, processor = load(f"mlx-community/{model_id}")
config = load_config(f"mlx-community/{model_id}")
files = sorted(f for f in os.listdir(IMG) if f.endswith(".png"))[:n]
with open(out, "w") as fh:
    for i, f in enumerate(files):
        t = time.time()
        prompt = apply_chat_template(processor, config, PROMPT, num_images=1)
        res = generate(model, processor, prompt, [f"{IMG}/{f}"], max_tokens=600, temperature=0.0, verbose=False)
        text = res.text if hasattr(res, "text") else str(res)
        m = re.search(r"\[.*\]", text, re.S)
        try: items = json.loads(m.group(0)) if m else []
        except Exception: items = []
        fh.write(json.dumps({"dish": f[:-4], "truth": lab[f[:-4]], "items": items, "raw": text[:1500], "sec": time.time() - t}) + "\n")
        fh.flush()
        if i % 20 == 0: print(i, round(time.time() - t, 1), "s", flush=True)
