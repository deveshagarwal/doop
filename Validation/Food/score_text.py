import json,sys,statistics as st
for f in sys.argv[1:]:
    R=[json.loads(l) for l in open(f)]
    err=lambda j:[abs(r['pred'][j]-r['true'][j]) for r in R]
    w20=sum(abs(r['pred'][0]-r['true'][0])<=max(0.2*r['true'][0],25) for r in R)/len(R)
    print(f"{f}: n={len(R)}  kcal MAE {st.mean(err(0)):.0f} (median {st.median(err(0)):.0f})  protein {st.mean(err(1)):.1f}g  carb {st.mean(err(2)):.1f}g  fat {st.mean(err(3)):.1f}g  within±20%: {w20:.0%}  mean true kcal {st.mean(r['true'][0] for r in R):.0f}")
