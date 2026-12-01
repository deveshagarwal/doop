# Score photo runs on Nutrition5k: model's own macros vs. model grams + USDA lookup.
import json, sys, math, re, statistics as st, os
foods = json.load(open(os.path.expanduser("~/doop-eval/data/foods.json")))
STOP = {"a","an","the","of","and","with","or","in","on","to","for","from","nfs","ns","as"}
def toks(s):
    out = []
    for w in re.split(r"[^a-z0-9]+", s.lower()):
        if len(w) < 2 or w in STOP: continue
        out.append(w[:-2] if w.endswith("es") and len(w) > 4 else (w[:-1] if w.endswith("s") and len(w) > 3 else w))
    return out
docs = [toks(f["name"]) for f in foods]
df = {}
for d in docs:
    for w in set(d): df[w] = df.get(w, 0) + 1
avg = sum(map(len, docs)) / len(docs); N = len(docs)
def search(q):
    qt = toks(q); best, bi = 0, None
    for i, d in enumerate(docs):
        s = 0
        for w in qt:
            tf = d.count(w)
            if tf: s += math.log(1 + (N - df[w] + .5) / (df[w] + .5)) * tf * 2.2 / (tf + 1.2 * (.25 + .75 * len(d) / avg))
        # prefer plain foods ("Broccoli, raw") over mixed dishes when tied
        s -= 0.02 * len(d)
        if s > best: best, bi = s, i
    return foods[bi] if bi is not None else None

def num(x):
    try: return float(x)
    except Exception: return 0.0

for f in sys.argv[1:]:
    R = [json.loads(l) for l in open(f)]
    rows = []
    for r in R:
        t = r["truth"]; own = [0, 0, 0, 0]; usda = [0, 0, 0, 0]
        for it in r["items"] if isinstance(r["items"], list) else []:
            if not isinstance(it, dict): continue
            own = [own[0] + num(it.get("kcal")), own[1] + num(it.get("protein")), own[2] + num(it.get("carb")), own[3] + num(it.get("fat"))]
            m = search(str(it.get("food", "")))
            if m:
                g = num(it.get("grams")) / 100; p = m["per100"]
                usda = [usda[0] + p.get("kcal", 0) * g, usda[1] + p.get("protein", 0) * g, usda[2] + p.get("carb", 0) * g, usda[3] + p.get("fat", 0) * g]
        rows.append((t, own, usda, r["sec"]))
    for name, k in (("model's own numbers", 1), ("model grams + USDA", 2)):
        e = [abs(x[k][0] - x[0]["kcal"]) for x in rows]
        within = sum(abs(x[k][0] - x[0]["kcal"]) <= max(0.2 * x[0]["kcal"], 25) for x in rows) / len(rows)
        print(f"{os.path.basename(f)} | {name:20s} n={len(rows)} kcal MAE {st.mean(e):.0f} (median {st.median(e):.0f}), "
              f"protein {st.mean(abs(x[k][1]-x[0]['protein']) for x in rows):.1f}g, carb {st.mean(abs(x[k][2]-x[0]['carb']) for x in rows):.1f}g, "
              f"fat {st.mean(abs(x[k][3]-x[0]['fat']) for x in rows):.1f}g, within±20%: {within:.0%}, "
              f"MAE as % of mean {st.mean(e)/st.mean(x[0]['kcal'] for x in rows):.0%}, sec/photo {st.mean(x[3] for x in rows):.1f}")
    print(f"   mean true kcal {st.mean(x[0]['kcal'] for x in rows):.0f}; 'always say the average' baseline MAE "
          f"{st.mean(abs(x[0]['kcal'] - st.mean(y[0]['kcal'] for y in rows)) for x in rows):.0f}")
