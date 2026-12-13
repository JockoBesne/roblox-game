import numpy as np, wave, sys, os
out = sys.argv[sys.argv.index("--")+1]
SR = 44100
rng = np.random.default_rng(7)
def t(d): return np.arange(int(SR*d))/SR
def lowpass(x, fc):
    fc = np.broadcast_to(np.asarray(fc, float), x.shape)
    a = 1 - np.exp(-2*np.pi*fc/SR); y = np.zeros_like(x); s = 0.0
    for i in range(len(x)):
        s += a[i]*(x[i]-s); y[i] = s
    return y
def highpass(x, fc): return x - lowpass(x, fc)
def thump(d, f0, f1, decay, amp):
    tt = t(d); f = f1 + (f0-f1)*np.exp(-tt/0.04)
    ph = 2*np.pi*np.cumsum(f)/SR
    return amp*np.sin(ph)*np.exp(-tt/decay)*(1-np.exp(-tt/0.002))
def crack(d, decay, amp, lo=1500, hi=7000):
    tt = t(d); n = rng.standard_normal(len(tt))
    n = highpass(lowpass(n, hi), lo)
    return amp*n*np.exp(-tt/decay)*(1-np.exp(-tt/0.0008))
def whoomp(d, decay, amp, f0=1800, f1=250):
    tt = t(d); n = rng.standard_normal(len(tt))
    fc = f1 + (f0-f1)*np.exp(-tt/0.05)
    n = lowpass(lowpass(n, fc), fc)
    return amp*n*np.exp(-tt/decay)*(1-np.exp(-tt/0.003))
def mix(d, *parts):
    y = np.zeros(int(SR*d))
    for off, p in parts:
        i = int(SR*off); y[i:i+len(p)] += p[:len(y)-i]
    return y
def echo(y, delay, fb, n=3):
    out = y.copy(); k = int(SR*delay)
    for j in range(1, n+1):
        out[k*j:] += (fb**j)*lowpass(y, 2500)[:len(y)-k*j]
    return out
def save(name, y):
    y = y/np.max(np.abs(y))*0.89
    fade = int(SR*0.03); y[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(os.path.join(out, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y*32767).astype(np.int16).tobytes())
    print("ok", name)
D = 0.55
save("pouf_A_grave.wav", mix(D, (0, thump(0.4, 130, 42, 0.11, 1.0)), (0, whoomp(0.4, 0.09, 0.35)), (0, crack(0.1, 0.015, 0.25))))
save("pouf_B_sec.wav", mix(D, (0, thump(0.3, 160, 60, 0.05, 0.7)), (0, crack(0.15, 0.025, 1.0, 1200, 8000)), (0.004, whoomp(0.3, 0.06, 0.4, 2500, 400))))
save("pouf_C_large.wav", echo(mix(D, (0, thump(0.45, 120, 40, 0.13, 0.9)), (0, whoomp(0.5, 0.16, 0.6, 2000, 200)), (0, crack(0.12, 0.02, 0.45))), 0.06, 0.35))
save("pouf_D_double.wav", mix(D, (0, thump(0.3, 150, 50, 0.06, 0.75)), (0, crack(0.1, 0.018, 0.7)), (0.045, thump(0.4, 125, 42, 0.1, 1.0)), (0.045, whoomp(0.4, 0.1, 0.5)), (0.045, crack(0.1, 0.02, 0.5))))
