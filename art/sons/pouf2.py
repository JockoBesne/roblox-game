import sys, os
exec(open(os.path.join(os.path.dirname(sys.argv[sys.argv.index("--")+1]), "pouf.py")).read().split("D = 0.55")[0])
def snap(amp):
    tt = t(0.012); n = rng.standard_normal(len(tt))
    return amp*highpass(n, 3000)*np.exp(-tt/0.0025)
def airy(d, decay, amp, lo=1800, hi=5000):
    return crack(d, decay, amp, lo, hi)
D = 0.38
save("pouf_A2_plus_aigu.wav", mix(D, (0, thump(0.35, 210, 70, 0.09, 1.0)), (0, whoomp(0.35, 0.08, 0.35, 2200, 350)), (0, crack(0.1, 0.015, 0.3))))
save("pouf_A3_aigu_net.wav", mix(D, (0, snap(0.6)), (0.002, thump(0.35, 210, 70, 0.085, 1.0)), (0.002, whoomp(0.3, 0.06, 0.3, 2500, 400)), (0.002, airy(0.2, 0.04, 0.45))))
save("pouf_A4_tres_aigu.wav", mix(D, (0, snap(0.7)), (0.002, thump(0.3, 300, 100, 0.07, 0.9)), (0.002, whoomp(0.3, 0.055, 0.3, 3000, 500)), (0.002, airy(0.2, 0.035, 0.5, 2200, 6500))))
