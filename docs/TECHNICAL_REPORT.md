# Technical Report — Digital Control Project #5
# Sampler Location & Inter-Sample Behavior Simulator

**Course:** Digital Control Systems — MATLAB Projects (Project #5, Section 2)  
**Benchmark Plant:** $G_1(s) = \frac{K}{s}$, $G_2(s) = \frac{1}{s+1}$, $G_p(s) = G_1(s)G_2(s) = \frac{K}{s(s+1)}$  
**Dynamic Feedback Sensor:** $H(s) = \frac{2}{s+2}$ ($H(0) = 1$)  
**Nominal Operating Point:** $K = 1.0$, $T = 0.5\text{ s}$, Horizon $t_{\text{end}} = 20.0\text{ s}$, Sub-steps $N_{\text{sub}} = 100$ ($\Delta t = 5\text{ ms}$)

---

## Team Members

| # | Name (Arabic) | Name (English) | Student ID | Role |
|---|---|---|---|---|
| 1 | مصطفى السيد الحسانين المعلم | Mostafa El-Sayed El-Hassanein El-Moalem | `403066` | Project Lead, Architecture & Interactive MATLAB UI |
| 2 | عبدالله حسن محمد سلامة | Abdullah Hassan Mohamed Salama | `403030` | Mathematical Modeling & Z-Transform Lead |
| 3 | اسلام مجدي حسني فتوح خورشيد | Islam Magdy Hosny Fotouh Khorshid | `403009` | Hybrid `expm()` Engine & Simulink Validation Lead |
| 4 | يوسف حسين مرسي خطاب | Youssef Hussein Morsi Khattab | `—` *(to be added)* | Inter-Sample Oscillations, Stability & Metrics Lead |
| 5 | عبد الله خالد مسلم محمد على | Abdullah Khaled Mosallam Mohamed Ali | `403031` | Scientific Visualization & Technical Report Lead |

---

## 1. Executive Summary & Core Engineering Pitfalls

In sampled-data control systems, the **location of each sampler and Zero-Order Hold (ZOH)** fundamentally alters the closed-loop pulse transfer function, the characteristic equation, the stability boundary $(K_{\max}, T_{\max})$, and the continuous-time trajectory $y(t)$ between sampling instants $t = kT$.

This project avoids two classic pitfalls that undermine naive implementations:

1. **Dynamic Sensor Requirement ($H(s) \neq 1$):** Using unity feedback forces $G_h H(z) = G_h(z)$ and $H_h(z) = 1$, collapsing Configurations 1 and 2 into the same equation. Selecting $H(s) = \frac{2}{s+2}$ preserves unit DC gain ($H(0) = 1$) for clean steady-state error comparison while guaranteeing:
   $$\mathcal{Z}\{G_p(s)H(s)\} \;\neq\; G_p(z)H(z)$$
   At $z = 0.5 + 0.3j$ (with $K = 1.0, T = 0.5\text{ s}$), our verifier measures:
   $$\left| G_h H(z) - G_h(z) H_h(z) \right|_{z=0.5+0.3j} = 0.560287$$

2. **The MATLAB `c2d()` Trap & `impulse()` Scaling Pitfall:**
   - Calling `feedback(c2d(G,T), c2d(H,T))` assumes a sampler separates $G$ and $H$ (Config 2), NOT Config 1. Whenever no sampler separates two continuous blocks, they **must** be multiplied in the $s$-domain before calling `c2d(G*H, T, 'zoh')`.
   - Computing analytical sample sequences with `impulse(Y_z)` introduces an unwanted $1/T$ scaling factor in MATLAB. We instead evaluate exact power-series long division using `filter(num, den, [1, zeros(1, N-1)])`.

---

## 2. Exact Mathematical Derivations of the 5 Standard Configurations

Each ideal sampler is modeled together with its physical Zero-Order Hold $G_{\text{ZOH}}(s) = \frac{1 - e^{-sT}}{s}$ so that every discretized block is physically realizable:
$$G_h(z) = \mathcal{Z}\{G_{\text{ZOH}}(s) G(s)\} = (1 - z^{-1})\mathcal{Z}\left\{\frac{G(s)}{s}\right\} = \texttt{c2d}(G, T, \text{'zoh'})$$

### Verified ZOH-Discretized Blocks ($K = 1.0, T = 0.5\text{ s}$)

| Block | Continuous Form | Exact Pulse Transfer Function $B(z)$ |
|---|---|---|
| $G_{1h}(z)$ | $K/s$ | $\dfrac{0.500000}{z - 1}$ |
| $G_{2h}(z)$ | $1/(s+1)$ | $\dfrac{0.393469}{z - 0.606531}$ |
| $G_h(z)$ | $K/[s(s+1)]$ | $\dfrac{0.106531\,z + 0.090204}{z^2 - 1.606531\,z + 0.606531}$ |
| $H_h(z)$ | $2/(s+2)$ | $\dfrac{0.632121}{z - 0.367879}$ |
| $G_h H(z)$ | $2K/[s(s+1)(s+2)]$ | $\dfrac{0.029122\,z^2 + 0.081472\,z + 0.013767}{z^3 - 1.974410\,z^2 + 1.197540\,z - 0.223130}$ |
| $G_{2h} H(z)$ | $2/[(s+1)(s+2)]$ | $\dfrac{0.154818\,z + 0.093902}{z^2 - 0.974410\,z + 0.223130}$ |

### Summary of All 5 Closed-Loop Topologies

| # | Configuration | Sampler/ZOH Locations | Output Equation $Y(z)$ | Isolated $Y(z)/R(z)$? | Characteristic Eq. |
|---|---|---|---|---|---|
| **1** | **Error-Sampled** | After summing junction on $e(t)$ | $\dfrac{G_h(z)}{1 + G_h H(z)} R(z)$ | Yes | $1 + G_h H(z) = 0$ |
| **2** | **Dual Synchronized** | On $e(t)$ AND before $H(s)$ | $\dfrac{G_h(z)}{1 + G_h(z) H_h(z)} R(z)$ | Yes | $1 + G_h(z) H_h(z) = 0$ |
| **3** | **Feedback-Sampled Only** | Before $H(s)$ only (continuous forward path) | $\dfrac{RG_p(z)}{1 + G_p H_h(z)}$ | **No** | $1 + G_h H(z) = 0$ |
| **4** | **Inter-Stage Only** | Between $G_1(s)$ and $G_2(s)$ only | $\dfrac{G_{2h}(z)\,RG_1(z)}{1 + G_1 G_{2h} H(z)}$ | **No** | $1 + G_h H(z) = 0$ |
| **5** | **Cascaded Samplers** | On $e(t)$ AND between $G_1(s)$ and $G_2(s)$ | $\dfrac{G_{1h}(z) G_{2h}(z)}{1 + G_{1h}(z)\,G_{2h}H(z)} R(z)$ | Yes | $1 + G_{1h}(z)\,G_{2h}H(z) = 0$ |

```mermaid
flowchart LR
    subgraph C1["Config 1: Error-Sampled"]
        direction LR
        r1["R(s)"] --> s1(("Σ")) --> z1["ZOH / T"] --> gp1["G_p(s)"] --> y1["Y(t)"]
        y1 --> h1["H(s)"] --> s1
    end
    subgraph C2["Config 2: Dual Synchronized"]
        direction LR
        r2["R(s)"] --> s2(("Σ")) --> z2a["ZOH / T"] --> gp2["G_p(s)"] --> y2["Y(t)"]
        y2 --> z2b["ZOH / T"] --> h2["H(s)"] --> s2
    end
    subgraph C3["Config 3: Feedback-Sampled Only"]
        direction LR
        r3["R(s)"] --> s3(("Σ")) --> gp3["G_p(s)"] --> y3["Y(t)"]
        y3 --> z3["ZOH / T"] --> h3["H(s)"] --> s3
    end
    subgraph C4["Config 4: Inter-Stage Only"]
        direction LR
        r4["R(s)"] --> s4(("Σ")) --> g14["G_1(s)"] --> z4["ZOH / T"] --> g24["G_2(s)"] --> y4["Y(t)"]
        y4 --> h4["H(s)"] --> s4
    end
    subgraph C5["Config 5: Cascaded (Error + Inter-Stage)"]
        direction LR
        r5["R(s)"] --> s5(("Σ")) --> z5a["ZOH / T"] --> g15["G_1(s)"] --> z5b["ZOH / T"] --> g25["G_2(s)"] --> y5["Y(t)"]
        y5 --> h5["H(s)"] --> s5
    end
```

### Why Configurations 3 & 4 Have No Isolated Transfer Function $Y(z)/R(z)$
In Config 3, the continuous reference $R(s)$ enters $G_p(s)$ **before** any sampler, producing the inseparable Laplace-domain product $R(s)G_p(s)$, whose Z-transform $RG_p(z)$ cannot be factored into $R(z) \cdot G_p(z)$. Similarly, in Config 4, $R(s)$ enters the analog pre-stage $G_1(s)$ before the inter-stage sampler, yielding $RG_1(z)$:
- **Unit Step:** $RG_{p,\text{step}}(z) = \frac{z}{z-1}\,\texttt{c2d}(G_p, T, \text{'zoh'})$, $\quad RG_{1,\text{step}}(z) = \frac{z}{z-1}\,\texttt{c2d}(G_1, T, \text{'zoh'})$.
- **Unit Ramp:** $RG_{p,\text{ramp}}(z) = \frac{z}{z-1}\,\texttt{c2d}(G_p/s, T, \text{'zoh'})$, $\quad RG_{1,\text{ramp}}(z) = \frac{z}{z-1}\,\texttt{c2d}(G_1/s, T, \text{'zoh'})$.

### Key Theorem Proven: Config 1 vs. Config 3 Step Equivalence & Inter-Sample Divergence
For a **Unit Step** input, $RG_p(z) = \frac{z}{z-1} G_h(z) = R(z) G_h(z)$, and because both loops contain a single ZOH driving the continuous series $G_p H$, we have $G_p H_h(z) = G_h H(z)$. Therefore:
- **At every sampling instant $t = kT$ (Unit Step):**
  $$\max_k \left|y_1[k] - y_3[k]\right| = 3.109 \times 10^{-14} \approx 0$$
- **Between samples $t \in (kT, (k+1)T)$ (Unit Step):**
  $$\max_t \left|y_1(t) - y_3(t)\right| = 8.023 \times 10^{-4} \quad (T = 0.5\text{ s}), \qquad 8.347 \times 10^{-3} \quad (T = 1.0\text{ s})$$
- **Under a Unit Ramp input:** They diverge **even at the sampling instants** because continuous $R(s) = 1/s^2$ passes straight into $G_p(s)$ in Config 3 with zero sampling lag:
  $$\max_k \left|y_1[k] - y_3[k]\right| = 0.400969$$

![Config 1 vs Config 3 Zoom](figures/fig3_config1_vs_config3_zoom.png)

---

## 3. Exact Hybrid Simulation Engine (`expm`)

To obtain the true continuous-time trajectory $y(t)$ for all 5 configurations (including Configs 3 & 4), we construct the exact augmented state vector:
$$\xi(t) = \begin{bmatrix} x_1(t) & x_2(t) & x_H(t) & r(t) & \dot{r}(t) & u_a(t) & u_b(t) \end{bmatrix}^T$$
with $\dot{\xi} = M_i \xi$ between sampling instants, where $u_a, u_b$ are held constant ($\dot{u}_a = \dot{u}_b = 0$) and updated exclusively at $t = kT$. Computing the single exact matrix exponential $\Phi_i = e^{M_i \Delta t}$ ($\Delta t = T / 100$) advances the continuous plant to **machine precision** with zero ODE discretization drift.

---

## 4. Verified Results: First-5-Samples Proof ($k = 0..4$)

Exact Z-transform power-series **long division** compared against the **hybrid `expm()` engine** at $K = 1.0, T = 0.5\text{ s}$ (Unit Step):

| Config | Source | $k = 0$ | $k = 1$ | $k = 2$ | $k = 3$ | $k = 4$ | Max Error (All 41 Samples) |
|---|---|---|---|---|---|---|---|
| **C1 (Error)** | Analytical Z | `0.000000` | `0.106531` | `0.364777` | `0.697703` | `1.037343` | — |
| **C1 (Error)** | Hybrid `expm` | `0.000000` | `0.106531` | `0.364777` | `0.697703` | `1.037343` | `5.54e-13` |
| **C2 (Dual)** | Analytical Z | `0.000000` | `0.106531` | `0.367879` | `0.715956` | `1.090324` | — |
| **C2 (Dual)** | Hybrid `expm` | `0.000000` | `0.106531` | `0.367879` | `0.715956` | `1.090324` | `5.13e-13` |
| **C3 (FB-Only)** | Analytical Z | `0.000000` | `0.106531` | `0.364777` | `0.697703` | `1.037343` | — |
| **C3 (FB-Only)** | Hybrid `expm` | `0.000000` | `0.106531` | `0.364777` | `0.697703` | `1.037343` | `5.46e-13` |
| **C4 (Inter-Stage)** | Analytical Z | `0.000000` | `0.000000` | `0.196735` | `0.507066` | `0.859123` | — |
| **C4 (Inter-Stage)** | Hybrid `expm` | `0.000000` | `0.000000` | `0.196735` | `0.507066` | `0.859123` | `5.14e-13` |
| **C5 (Cascaded)** | Analytical Z | `0.000000` | `0.000000` | `0.196735` | `0.512795` | `0.886001` | — |
| **C5 (Cascaded)** | Hybrid `expm` | `0.000000` | `0.000000` | `0.196735` | `0.512795` | `0.886001` | `5.19e-13` |

> Notice the immediate physical delay of 2 samples in **C4** and **C5** ($y[0] = y[1] = 0$) because the inter-stage sampler sits between $G_1$ and $G_2$, creating an extra unit delay before energy enters $G_2(s)$.

---

## 5. Quantitative Performance Comparison ($K = 1.0, T = 0.5\text{ s}, t_{\text{end}} = 20.0\text{ s}$)

### Unit Step Response Metrics

| Config | Has $Y/R$? | $\max|z_i|$ | Stable? | $M_{p,\text{disc}}$ (%) | $M_{p,\text{true}}$ (%) | Hidden $\Delta M_p$ (%) | ISRI | Max Ana. Err |
|---|---|---|---|---|---|---|---|---|
| **C1 (Error)** | Yes | `0.93165` | Yes | `60.92%` | `61.31%` | `+0.40%` | `0.0245` | `5.54e-13` |
| **C2 (Dual)** | Yes | `0.97484` | Yes | `84.53%` | `85.75%` | `+1.22%` | `0.0245` | `5.13e-13` |
| **C3 (FB-Only)** | **No** | `0.93165` | Yes | `60.92%` | `61.28%` | `+0.36%` | `0.0245` | `5.46e-13` |
| **C4 (Inter-Stage)** | **No** | `0.93165` | Yes | `62.39%` | `62.39%` | `0.00%` | `0.0219` | `5.14e-13` |
| **C5 (Cascaded)** | Yes | `0.96955` | Yes | `83.90%` | `83.90%` | `0.00%` | `0.0232` | `5.19e-13` |

![Unit Step 5 Configs Overlay](figures/fig1_step_5configs_overlay.png)

### Unit Ramp Response Metrics

| Config | Has $Y/R$? | $\max|z_i|$ | ISRI | Tracking Error $e(20\text{ s})$ | Max $|e(t)|$ | Max Ana. Err |
|---|---|---|---|---|---|---|
| **C1 (Error)** | Yes | `0.93165` | `0.0219` | `0.46201` | `1.4281` | `6.71e-12` |
| **C2 (Dual)** | Yes | `0.97484` | `0.0234` | `0.25022` | `1.4117` | `3.10e-11` |
| **C3 (FB-Only)** | **No** | `0.93165` | `0.0211` | **`0.20156`** | **`1.1709`** | `2.88e-12` |
| **C4 (Inter-Stage)** | **No** | `0.93165` | `0.0501` | `0.48380` | `1.4333` | `6.44e-12` |
| **C5 (Cascaded)** | Yes | `0.96955` | `0.0573` | `0.59131` | `1.7022` | `8.79e-12` |

*(Note: Because the dominant complex poles have $\rho \approx 0.93$–$0.975$, residual oscillations are still decaying at $t = 20\text{ s}$, so the table reports $e(20\text{ s})$ directly; Config 3 consistently achieves the smallest tracking error across the horizon because the reference ramp enters $G_p(s)$ continuously without ZOH lag.)*

![Unit Ramp 5 Configs Overlay](figures/fig2_ramp_5configs_overlay.png)

---

## 6. Stability Analysis & Critical Sampling Limits

Closed-loop poles at nominal $(K = 1.0, T = 0.5\text{ s})$ and exact bisection stability boundaries:

| Characteristic Group | Closed-Loop z-Poles ($K=1, T=0.5\text{ s}$) | $T_{\max}$ at $K=1.0$ | $K_{\max}$ at $T=0.5\text{ s}$ | $\max|z_i|$ at Stress Test $T=1.0\text{ s}$ |
|---|---|---|---|---|
| **C1 / C3 / C4** ($1 + G_h H(z) = 0$) | $0.8520 \pm 0.3768j,\; 0.2412$ | **`1.7033 s`** | **`1.7787`** | `0.9357` (**STABLE**) |
| **C5 Cascaded** ($1 + G_{1h}(z) G_{2h}H(z) = 0$) | $0.8935 \pm 0.3764j,\; 0.1874$ | **`0.7556 s`** | **`1.2715`** | `1.0460` (**UNSTABLE**) |
| **C2 Dual Sync** ($1 + G_h(z) H_h(z) = 0$) | $0.8998 \pm 0.3751j,\; 0.1748$ | **`0.6854 s`** | **`1.2195`** | `1.0644` (**UNSTABLE**) |

Adding a second sampler introduces a second ZOH half-sample delay ($\approx T/2$ phase lag), dramatically shrinking the stable envelope: at $K = 1.0$, **Config 2 destabilizes 2.49× earlier** than Configs 1/3/4, and **Config 5 destabilizes 2.25× earlier**.

![Z-Plane and Stability Boundaries](figures/fig6_pz_and_stability_limits.png)

---

## 7. Hidden Inter-Sample Oscillations ("The Illusion Plots")

### Mode 1 — Stroboscopic Aliasing (Underdamped Resonance)
- **Plant:** $G_p(s) = \frac{K\omega_n^2}{s^2 + 2\zeta\omega_n s + \omega_n^2}$, $H(s) = 1$, $\omega_n = 2\pi\text{ rad/s}$, $\zeta = 0.04$, $K = 0.8$
- **Sampling Period:** $T = \frac{2\pi}{\omega_d} = 1.0008\text{ s}$ (nearly one full damped period per sample!)
- **Result:** The closed-loop discrete system is strictly stable ($\max|z_i| = 0.7776$, analytical match error $1.12 \times 10^{-13}$).
  - **What the Computer Sees:** Monotonically smooth rise with **$M_{p,\text{disc}} = 0.00\%$**.
  - **What the Physical Plant Actually Does:** Violent resonance reaching **$M_{p,\text{true}} = 238.73\%$** (above $y_{ss} = 0.444$) with **$\text{ISRI} = 1.4170$**!

![Mode 1 Stroboscopic Aliasing Illusion](figures/fig4_illusion_aliasing.png)

### Mode 2 — Sampling-Zero Cancellation Ringing vs. Ripple-Free Fix
- **Plant:** $G_p(s) = \frac{1}{s(s+1)}$, $H(s) = 1$, $T = 1.0\text{ s}$. Exact ZOH parameters: $a = e^{-1} = 0.36788$, $b_1 = 0.36788$, $b_0 = 0.26424$, yielding a negative real sampling zero at **$z_0 = -b_0/b_1 = -0.71828$**.
- **1-Step Ringing Deadbeat Controller:** $D_{\text{ring}}(z) = \frac{z - a}{b_1 z + b_0}$ cancels $z_0$, placing a controller pole at $z = -0.71828$.
  - Samples hit $y[k] = 1.000000$ for all $k \ge 1$ (**$M_{p,\text{disc}} = 0.00\%$**, sample error $4.54 \times 10^{-14}$).
  - Control effort alternates violently ($u[0] = +2.718,\; u[1] = -2.952,\; u[2] = +2.121,\; u[3] = -1.523, \dots$), causing **$M_{p,\text{true}} = 36.40\%$** hidden inter-sample ripple ($\text{ISRI} = 0.3640$).
- **Engineering Remedy — 2-Step Ripple-Free Deadbeat Controller:** $D_{\text{free}}(z) = \frac{z - a}{(b_1 + b_0)z + b_0}$ preserves the sampling zero without canceling it (controller pole moves to $-0.41802$).
  - Output settles in 2 steps ($y[0]=0,\; y[1]=0.58198,\; y[k]=1$ for $k \ge 2$).
  - Control effort vanishes identically ($u[k] = 0$ for all $k \ge 2$), achieving **post-$2T$ continuous ripple $= 3.25 \times 10^{-14}$** (mathematically **zero**!).

![Mode 2 Deadbeat Ringing Illusion](figures/fig5_illusion_ringing.png)

---

## 8. Reproducibility & Validation Summary

All numbers and figures in this report were verified deterministically by:
- **Independent Python/NumPy Engine:** `verification/verify_all_math.py` (`uv run --offline --with numpy --with cairosvg python3 verification/verify_all_math.py`) — Padé(13,13) matrix exponential + Van Loan ZOH discretization; machine-readable output archived in `verification/verified_results.json`.
- **MATLAB Automated Test Suite:** `tests/run_verification_tests.m` (verifies Tests T1–T6 including all 5 configs on Step & Ramp, `c2d()` trap, stability ordering, and both hidden oscillation scenarios).
- **Simulink Validation:** `simulink_validation/build_and_verify_simulink.m` programmatically generates and cross-checks `five_configs_verify.slx` using fixed-step `ode4` ($\Delta t = T/100$).
