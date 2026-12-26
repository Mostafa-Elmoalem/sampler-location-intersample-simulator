# Sampler Location & Inter-Sample Behavior Simulator

**Digital Control Systems — MATLAB Project #5**  
*A rigorous, modular MATLAB simulator, interactive App Designer-free `uifigure` dashboard, Simulink cross-validator, and mathematically verified engineering study proving how sampler/ZOH placement reshapes closed-loop pulse transfer functions, shrinks stability margins, and hides dangerous inter-sample oscillations.*

---

## Team Members

| # | Name (Arabic) | Name (English) | Student ID | Role |
|---|---|---|---|---|
| 1 | مصطفى السيد الحسانين المعلم | Mostafa El-Sayed El-Hassanein El-Moalem | `403066` | Project Lead, Architecture & Interactive App UI |
| 2 | عبدالله حسن محمد سلامة | Abdullah Hassan Mohamed Salama | `403030` | Math & Z-Transform Modeling Lead |
| 3 | اسلام مجدي حسني فتوح خورشيد | Islam Magdy Hosny Fotouh Khorshid | `403009` | Hybrid `expm()` Engine & Simulink Validation Lead |
| 4 | يوسف حسين مرسي خطاب | Youssef Hussein Morsi Khattab | `—` | Inter-Sample Oscillations, Stability & Metrics Lead |
| 5 | عبد الله خالد مسلم محمد على | Abdullah Khaled Mosallam Mohamed Ali | `403031` | Scientific Visualization & Technical Report Lead |

---

## What Makes This Project Non-Generic

1. **Dynamic Sensor ($H(s) = \frac{2}{s+2}$, $H(0) = 1$) — NOT Unity Feedback:** Exposes the fundamental digital-control inequality $\mathcal{Z}\{G(s)H(s)\} = GH(z) \neq G(z)H(z)$ (verified difference `0.5603` at $z = 0.5 + 0.3j$ for $K = 1.0, T = 0.5\text{ s}$).
2. **All 5 Standard Discrete Closed-Loop Configurations:** Including **Config 3 (Feedback-Sampled Only)** and **Config 4 (Inter-Stage Only)**, which have **no isolated transfer function $Y(z)/R(z)$** — simulated exactly with an augmented continuous-time matrix-exponential propagator (`expm(M*dt)`).
3. **Avoids Both Classic MATLAB Traps:** Multiplies `G*H` in the $s$-domain before `c2d(..., 'zoh')`, and evaluates analytical inverse Z-transforms via `filter(num, den, [1, 0, ...])` instead of `impulse(Y_z)` (which silently divides by `T`).
4. **Analytical vs. Hybrid Proof to `< 1e-10`:** Every configuration on both **Unit Step** and **Unit Ramp** matches exact Z-transform long division to `5.1e-13 – 3.1e-11`.
5. **Two "Illusion Plot" Showcases:**
   - **Mode 1 — Stroboscopic Aliasing:** Samples show **`0.0%` overshoot** while the real plant spikes to **`238.7%` overshoot** (`ISRI = 1.417`).
   - **Mode 2 — Deadbeat Ringing vs. 2-Step Ripple-Free Fix:** 1-step deadbeat hits $y[k]=1$ identically for all $k \ge 1$ while $u[k]$ rings violently (`36.4%` hidden overshoot); switching to a 2-step ripple-free controller drives post-$2T$ ripple to **`3.25e-14`** (mathematically zero).
6. **Interactive Live-Tuning App (`SamplerSimulatorApp.m`):** Pure programmatic `uifigure` (R2019b+) with live $K$ & $T$ sliders, Step/Ramp dropdown, 5-config checkboxes, real-time Unit Circle stability badges, Illusion Plot tab, and analytical proof tables.

---

## Visual Highlights

### 1. All 5 Configurations — Unit Step Overlay & ZOH Actuation ($K=1.0, T=0.5\text{ s}$)
![Unit Step 5 Configs Overlay](docs/figures/fig1_step_5configs_overlay.png)

### 2. All 5 Configurations — Unit Ramp & Tracking Error ($K=1.0, T=0.5\text{ s}$)
![Unit Ramp 5 Configs Overlay](docs/figures/fig2_ramp_5configs_overlay.png)

### 3. Theorem Zoom: Config 1 vs. Config 3 (Identical Step Samples, Distinct Inter-Sample Paths)
![Config 1 vs Config 3 Zoom](docs/figures/fig3_config1_vs_config3_zoom.png)

### 4. The Illusion Plot — Mode 1: Stroboscopic Aliasing ($M_{p,\text{disc}}=0\%$ vs. $M_{p,\text{true}}=238.7\%$)
![Mode 1 Stroboscopic Aliasing](docs/figures/fig4_illusion_aliasing.png)

### 5. The Illusion Plot — Mode 2: Deadbeat Ringing vs. 2-Step Ripple-Free Fix
![Mode 2 Deadbeat Ringing](docs/figures/fig5_illusion_ringing.png)

### 6. Z-Plane Poles & Stability Envelope ($T_{\max}$ & $K_{\max}$)
![Z-Plane and Stability Limits](docs/figures/fig6_pz_and_stability_limits.png)

---

## Verified Benchmark Snapshot ($K = 1.0, T = 0.5\text{ s}, t_{\text{end}} = 20.0\text{ s}$)

| Config | Has $Y/R$? | $\max|z_i|$ | $M_{p,\text{disc}}$ | $M_{p,\text{true}}$ | ISRI (Step) | $T_{\max}$ at $K=1$ | $K_{\max}$ at $T=0.5\text{ s}$ | Max Ana. Err (Step) |
|---|---|---|---|---|---|---|---|---|
| **C1 (Error-Sampled)** | Yes | `0.9316` | `60.92%` | `61.31%` | `0.0245` | **`1.703 s`** | **`1.779`** | `5.54e-13` |
| **C2 (Dual Sync)** | Yes | `0.9748` | `84.53%` | `85.75%` | `0.0245` | **`0.685 s`** | **`1.220`** | `5.13e-13` |
| **C3 (FB-Only)** | **No** | `0.9316` | `60.92%` | `61.28%` | `0.0245` | **`1.703 s`** | **`1.779`** | `5.46e-13` |
| **C4 (Inter-Stage)** | **No** | `0.9316` | `62.39%` | `62.39%` | `0.0219` | **`1.703 s`** | **`1.779`** | `5.14e-13` |
| **C5 (Cascaded)** | Yes | `0.9696` | `83.90%` | `83.90%` | `0.0232` | **`0.756 s`** | **`1.272`** | `5.19e-13` |

> At **$T = 1.0\text{ s}$ ($K = 1.0$)**: **C2** ($\max|z|=1.064$) and **C5** ($\max|z|=1.046$) are **UNSTABLE**, while **C1, C3, and C4** ($\max|z|=0.936$) remain **STABLE**.

---

## Repository Architecture

```text
sampler-location-intersample-simulator/
├── main_runner.m                          # One-click runner (tables, proofs, all figures)
├── config/
│   └── default_plants.m                   # Benchmark, Aliasing, and Deadbeat plant definitions
├── core/
│   ├── get_discrete_models.m              # Exact Z-domain equations for all 5 configs
│   ├── simulate_hybrid_loop.m             # Exact augmented expm() hybrid solver
│   ├── compute_metrics.m                  # Mp_disc, Mp_true, ISRI, ess, analytical error
│   ├── compute_stability_limits.m         # Exact bisection T_max and K_max boundaries
│   └── simulate_hidden_oscillations.m     # Mode 1 Aliasing + Mode 2 Deadbeat Ringing/Fix
├── plotting/
│   ├── apply_pub_style.m                  # Shared color palette & styling
│   ├── plot_overlay_comparison.m          # y(t) + y[k] + ZOH u(t) / tracking error plots
│   ├── plot_illusion_showcase.m           # Side-by-side "Illusion Plot" generator
│   └── plot_pz_and_sensitivity.m          # Unit Circle, rho(T), and K_max(T) curves
├── app/
│   └── SamplerSimulatorApp.m              # Interactive MATLAB UI (live K, T sliders + 4 tabs)
├── simulink_validation/
│   └── build_and_verify_simulink.m        # Builds five_configs_verify.slx & cross-checks
├── tests/
│   └── run_verification_tests.m           # Automated MATLAB math test suite (T1–T6)
├── verification/
│   ├── verify_all_math.py                 # Independent NumPy + Padé expm + CairoSVG verifier
│   └── verified_results.json              # Machine-verified numerical ground truth
└── docs/
    ├── TECHNICAL_REPORT.md                # Full derivations, proofs, tables & figures
    ├── TEAM_EXECUTION_GUIDE.md            # Arabic/English team roles, demo script & Viva Q&A
    └── figures/                           # 6 crisp high-DPI PNG figures
```

---

## Quick Start

### MATLAB (R2019b+ with Control System Toolbox)
```matlab
% 1. Run automated verification suite
run('tests/run_verification_tests.m')

% 2. Execute full benchmark, tables, and export plots
main_runner

% 3. Launch interactive live-tuning dashboard
app = SamplerSimulatorApp();

% 4. (Optional — requires Simulink) Build & cross-validate five_configs_verify.slx
build_and_verify_simulink()
```

### Independent Python Verification (no MATLAB required)
```bash
uv run --offline --with numpy --with cairosvg python3 verification/verify_all_math.py
```

---

## Documentation
- **[Full Technical Report](docs/TECHNICAL_REPORT.md)** — Derivations, block diagrams, First-5-Samples analytical proof, metrics, stability boundaries, and hidden-oscillation analysis.
- **[Team Execution & Defense Guide (Arabic/English)](docs/TEAM_EXECUTION_GUIDE.md)** — Role matrix, MATLAB setup, 3-minute live demo script, and 6 expected professor Viva questions with model answers.

---

## License
Released under the [MIT License](LICENSE).
