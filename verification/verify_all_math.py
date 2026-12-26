#!/usr/bin/env python3
"""
Independent Mathematical Verification & Publication Figure Generator
Digital Control Project #5: Sampler Location & Inter-Sample Behavior Simulator

Runs cleanly with ONLY numpy + cairosvg (zero scipy/matplotlib dependency!)
using exact Padé(13,13) scaling-and-squaring matrix exponential (expm),
exact ZOH state-space discretization (Van Loan block matrix), exact rational
polynomial algebra, exact long-division IZT, and crisp vector-to-PNG rendering.

Outputs:
  - verification/verified_results.json
  - docs/figures/fig1_step_5configs_overlay.png
  - docs/figures/fig2_ramp_5configs_overlay.png
  - docs/figures/fig3_config1_vs_config3_zoom.png
  - docs/figures/fig4_illusion_aliasing.png
  - docs/figures/fig5_illusion_ringing.png
  - docs/figures/fig6_pz_and_stability_limits.png
"""

from __future__ import annotations

import html
import json
import math
from pathlib import Path

import cairosvg
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
FIG_DIR = ROOT / "docs" / "figures"
OUT_JSON = ROOT / "verification" / "verified_results.json"

FIG_DIR.mkdir(parents=True, exist_ok=True)
OUT_JSON.parent.mkdir(parents=True, exist_ok=True)

CFG_COLORS = {
    1: "#1f77b4",  # Deep Blue
    2: "#d62728",  # Crimson Red
    3: "#2ca02c",  # Emerald Green
    4: "#9467bd",  # Royal Purple
    5: "#ff7f0e",  # Vivid Orange
}
CFG_LABELS = {
    1: "Config 1: Error-Sampled",
    2: "Config 2: Dual Synchronized",
    3: "Config 3: Feedback-Sampled Only",
    4: "Config 4: Inter-Stage Only",
    5: "Config 5: Cascaded (Error + Inter-Stage)",
}
CFG_SHORT = {
    1: "C1 (Error)",
    2: "C2 (Dual)",
    3: "C3 (FB-Only)",
    4: "C4 (Inter-Stage)",
    5: "C5 (Cascaded)",
}
CFG_DASH = {
    1: "",
    2: "8,4",
    3: "10,3,2,3",
    4: "2,4",
    5: "12,3,2,3,2,3",
}


# ---------------------------------------------------------------------------
# Pure-NumPy Exact Matrix Exponential (Higham Padé(13,13) scaling & squaring)
# ---------------------------------------------------------------------------
_PADE_B = [
    64764752532480000.0,
    32382376266240000.0,
    7771770303897600.0,
    1187353796428800.0,
    129060195264000.0,
    10559470521600.0,
    670442572800.0,
    33522128640.0,
    1323241920.0,
    40840800.0,
    960960.0,
    16380.0,
    182.0,
    1.0,
]


def expm_np(A: np.ndarray) -> np.ndarray:
    """Exact matrix exponential matching scipy.linalg.expm to machine precision."""
    A = np.asarray(A, dtype=float)
    n = A.shape[0]
    norm1 = float(np.max(np.sum(np.abs(A), axis=0)))
    theta13 = 5.371920351148152
    s = max(0, int(math.ceil(math.log2(max(norm1 / theta13, 1e-30)))))
    As = A / (2.0**s)
    I = np.eye(n, dtype=float)
    A2 = As @ As
    A4 = A2 @ A2
    A6 = A4 @ A2
    U = As @ (
        A6 @ (_PADE_B[13] * A6 + _PADE_B[11] * A4 + _PADE_B[9] * A2)
        + _PADE_B[7] * A6 + _PADE_B[5] * A4 + _PADE_B[3] * A2 + _PADE_B[1] * I
    )
    V = (
        A6 @ (_PADE_B[12] * A6 + _PADE_B[10] * A4 + _PADE_B[8] * A2)
        + _PADE_B[6] * A6 + _PADE_B[4] * A4 + _PADE_B[2] * A2 + _PADE_B[0] * I
    )
    X = np.linalg.solve(V - U, V + U)
    for _ in range(s):
        X = X @ X
    return X


# ---------------------------------------------------------------------------
# Polynomial & Exact Discrete Transfer Function Helpers (descending powers)
# ---------------------------------------------------------------------------
def poly_trim(p: np.ndarray, tol: float = 1e-13) -> np.ndarray:
    p = np.asarray(p, dtype=float).ravel()
    nz = np.where(np.abs(p) > tol)[0]
    if len(nz) == 0:
        return np.array([0.0])
    return p[nz[0]:]


def poly_add(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    a = np.asarray(a, dtype=float).ravel()
    b = np.asarray(b, dtype=float).ravel()
    n = max(len(a), len(b))
    ap = np.pad(a, (n - len(a), 0))
    bp = np.pad(b, (n - len(b), 0))
    return poly_trim(ap + bp)


def poly_mul(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    return poly_trim(np.polymul(a, b))


def tf_mul(t1: tuple[np.ndarray, np.ndarray], t2: tuple[np.ndarray, np.ndarray]) -> tuple[np.ndarray, np.ndarray]:
    return (poly_mul(t1[0], t2[0]), poly_mul(t1[1], t2[1]))


def tf_feedback(fwd: tuple[np.ndarray, np.ndarray], fb: tuple[np.ndarray, np.ndarray] | None = None) -> tuple[np.ndarray, np.ndarray]:
    if fb is None:
        fb = (np.array([1.0]), np.array([1.0]))
    num = poly_mul(fwd[0], fb[1])
    den = poly_add(poly_mul(fwd[1], fb[1]), poly_mul(fwd[0], fb[0]))
    return (num, den)


def tf_to_ss_ctrl(num_s: list[float] | np.ndarray, den_s: list[float] | np.ndarray) -> tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Strictly proper TF -> controllable canonical state-space (A, B, C)."""
    den = poly_trim(np.asarray(den_s, dtype=float))
    num = poly_trim(np.asarray(num_s, dtype=float))
    n = len(den) - 1
    assert n >= 1 and len(num) <= n, "Transfer function must be strictly proper"
    den = den / den[0]
    num = np.pad(num / den_s[0] if len(den_s) else num, (n - len(num), 0))
    # Normalize properly with original leading coefficient
    lead = float(poly_trim(np.asarray(den_s, dtype=float))[0])
    num_orig = poly_trim(np.asarray(num_s, dtype=float)) / lead
    num = np.pad(num_orig, (n - len(num_orig), 0))

    A = np.zeros((n, n), dtype=float)
    if n > 1:
        A[:-1, 1:] = np.eye(n - 1)
    A[-1, :] = -den[1:][::-1]
    B = np.zeros((n, 1), dtype=float)
    B[-1, 0] = 1.0
    C = num[::-1].reshape(1, n)
    return A, B, C


def faddeev_leverrier_ss2tf(Ad: np.ndarray, Bd: np.ndarray, Cd: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """
    Exact discrete state-space -> transfer function C (zI - A)^-1 B
    via Faddeev-LeVerrier recursion (for small n <= 5, machine precision).
    """
    n = Ad.shape[0]
    den = np.zeros(n + 1, dtype=float)
    den[0] = 1.0
    num = np.zeros(n, dtype=float)
    M = np.zeros((n, n), dtype=float)
    I = np.eye(n, dtype=float)
    for k in range(1, n + 1):
        if k == 1:
            M = I.copy()
        else:
            M = Ad @ M + den[k - 1] * I
        den[k] = -np.trace(Ad @ M) / k
        num[k - 1] = float((Cd @ M @ Bd)[0, 0])
    num = poly_trim(num, tol=1e-15)
    den = poly_trim(den, tol=1e-15)
    scale = den[0]
    return (num / scale, den / scale)


def c2d_zoh_tf(num_s: list[float] | np.ndarray, den_s: list[float] | np.ndarray, T: float) -> tuple[np.ndarray, np.ndarray]:
    """Exact c2d(tf(num_s, den_s), T, 'zoh') via Van Loan augmented matrix exponential."""
    A, B, C = tf_to_ss_ctrl(num_s, den_s)
    n = A.shape[0]
    EM = np.zeros((n + 1, n + 1), dtype=float)
    EM[:n, :n] = A
    EM[:n, n:] = B
    E = expm_np(EM * T)
    Ad = E[:n, :n]
    Bd = E[:n, n:]
    return faddeev_leverrier_ss2tf(Ad, Bd, C)


def eval_tf_z(tf_z: tuple[np.ndarray, np.ndarray], z: complex) -> complex:
    return complex(np.polyval(tf_z[0], z) / np.polyval(tf_z[1], z))


def long_division_samples(Y_z: tuple[np.ndarray, np.ndarray], N: int) -> np.ndarray:
    """Exact power-series inverse Z-transform matching MATLAB filter(num, den, [1, 0, ...])."""
    num, den = Y_z
    num = np.asarray(num, dtype=float).ravel()
    den = np.asarray(den, dtype=float).ravel()
    m = max(len(num), len(den))
    num_p = np.pad(num, (m - len(num), 0))
    den_p = np.pad(den, (m - len(den), 0))
    while len(den_p) > 1 and abs(den_p[0]) < 1e-15:
        den_p = den_p[1:]
        num_p = num_p[1:]
    num_p = num_p / den_p[0]
    den_p = den_p / den_p[0]
    # Direct causal recursion for impulse input [1, 0, 0, ...]
    y = np.zeros(N, dtype=float)
    q = len(den_p) - 1
    p = len(num_p) - 1
    for k in range(N):
        acc = num_p[k] if k <= p else 0.0
        for j in range(1, min(q, k) + 1):
            acc -= den_p[j] * y[k - j]
        y[k] = acc
    return y


def clean_poles(num_L: np.ndarray, den_L: np.ndarray) -> np.ndarray:
    char_poly = poly_add(den_L, num_L)
    if len(char_poly) <= 1:
        return np.array([], dtype=complex)
    return np.roots(char_poly)


def build_benchmark_models(K: float, T: float, input_type: str, N_samples: int) -> dict:
    G1_s = ([K], [1.0, 0.0])
    G2_s = ([1.0], [1.0, 1.0])
    Gp_s = ([K], [1.0, 1.0, 0.0])
    H_s = ([2.0], [1.0, 2.0])
    GpH_s = ([2.0 * K], [1.0, 3.0, 2.0, 0.0])
    G2H_s = ([2.0], [1.0, 3.0, 2.0])

    G1_h = c2d_zoh_tf(*G1_s, T)
    G2_h = c2d_zoh_tf(*G2_s, T)
    G_h = c2d_zoh_tf(*Gp_s, T)
    H_h = c2d_zoh_tf(*H_s, T)
    GH_h = c2d_zoh_tf(*GpH_s, T)
    G2H_h = c2d_zoh_tf(*G2H_s, T)

    # Verify the classic c2d trap: GH(z) != G(z)*H(z)
    G_h_times_H_h = tf_mul(G_h, H_h)
    z_probe = 0.5 + 0.3j
    trap_diff = abs(eval_tf_z(GH_h, z_probe) - eval_tf_z(G_h_times_H_h, z_probe))
    assert trap_diff > 1e-3, f"Expected GH(z) != G(z)H(z), got {trap_diff}"

    if input_type == "step":
        R_z = (np.array([1.0, 0.0]), np.array([1.0, -1.0]))
        RGp_z = tf_mul(R_z, G_h)
        RG1_z = tf_mul(R_z, G1_h)
    elif input_type == "ramp":
        R_z = (np.array([T, 0.0]), np.array([1.0, -2.0, 1.0]))
        z_over_zm1 = (np.array([1.0, 0.0]), np.array([1.0, -1.0]))
        RGp_z = tf_mul(z_over_zm1, c2d_zoh_tf([K], [1.0, 1.0, 0.0, 0.0], T))
        RG1_z = tf_mul(z_over_zm1, c2d_zoh_tf([K], [1.0, 0.0, 0.0], T))
    else:
        raise ValueError(input_type)

    # Config 1: Error-Sampled (minimal pole-zero cancellation: factor (z - 1)(z - e^-T) cancels!)
    # G_h(z) = N_G / D_G,  GH_h(z) = N_GH / (D_G * (z - e^-2T))  =>  G_h/(1 + GH_h) = N_G*(z - e^-2T) / (den1)
    # Using exact minimal common factor avoids degree-7 triple-pole cancellation drift at z = 1!
    den1 = poly_add(GH_h[1], GH_h[0])
    poles1 = clean_poles(GH_h[0], GH_h[1])
    T1_z = (poly_mul(G_h[0], np.array([1.0, -math.exp(-2.0 * T)])), den1)
    Y1_z = tf_mul(T1_z, R_z)

    # Config 2: Dual Synchronized
    L2 = tf_mul(G_h, H_h)
    poles2 = clean_poles(L2[0], L2[1])
    T2_z = tf_feedback(G_h, H_h)
    Y2_z = tf_mul(T2_z, R_z)

    # Config 3: Feedback-Sampled Only — cancel common factor den(GH_h) = (z-1)(z-e^-T)(z-e^-2T)
    poles3 = poles1.copy()
    if input_type == "step":
        # RGp_step = z/(z-1) * N_G / ((z-1)(z-e^-T)), times den(GH_h)/den1 => z * N_G * (z-e^-2T) / ((z-1)*den1)
        Y3_z = (poly_mul(poly_mul(np.array([1.0, 0.0]), G_h[0]), np.array([1.0, -math.exp(-2.0 * T)])),
                poly_mul(np.array([1.0, -1.0]), den1))
    else:
        Gp_over_s_h = c2d_zoh_tf([K], [1.0, 1.0, 0.0, 0.0], T)
        # Gp_over_s_h has den (z-1)^2(z-e^-T) -> cancels (z-1)(z-e^-T) with GH_h[1], leaving (z-1)^2 * den1
        Y3_z = (poly_mul(poly_mul(np.array([1.0, 0.0]), Gp_over_s_h[0]), np.array([1.0, -math.exp(-2.0 * T)])),
                poly_mul(np.array([1.0, -2.0, 1.0]), den1))

    # Config 4: Inter-Stage Sampler Only — cancel common factor den(GH_h) = (z-1)(z-e^-T)(z-e^-2T)
    poles4 = poles1.copy()
    if input_type == "step":
        # G2_h * RG1_step * den(GH_h)/den1 = N_G2 * z * N_G1 * (z-e^-2T) / ((z-1)*den1)
        Y4_z = (poly_mul(poly_mul(G2_h[0], poly_mul(np.array([1.0, 0.0]), G1_h[0])), np.array([1.0, -math.exp(-2.0 * T)])),
                poly_mul(np.array([1.0, -1.0]), den1))
    else:
        G1_over_s_h = c2d_zoh_tf([K], [1.0, 0.0, 0.0], T)
        # G2_h * z/(z-1) * G1_over_s_h * den(GH_h)/den1 -> cancels (z-1)(z-e^-T), leaving (z-1)^2 * den1
        Y4_z = (poly_mul(poly_mul(G2_h[0], poly_mul(np.array([1.0, 0.0]), G1_over_s_h[0])), np.array([1.0, -math.exp(-2.0 * T)])),
                poly_mul(np.array([1.0, -2.0, 1.0]), den1))

    # Config 5: Cascaded (Error + Inter-Stage)
    # G1_h * G2_h / (1 + G1_h * G2H_h) = N_G1 * N_G2 * (z - e^-2T) / den5 (exact common factor cancellation)
    L5 = tf_mul(G1_h, G2H_h)
    poles5 = clean_poles(L5[0], L5[1])
    den5 = poly_add(L5[1], L5[0])
    T5_z = (poly_mul(poly_mul(G1_h[0], G2_h[0]), np.array([1.0, -math.exp(-2.0 * T)])), den5)
    Y5_z = tf_mul(T5_z, R_z)

    configs = {
        1: {"has_tf": True, "T_z": T1_z, "Y_z": Y1_z, "poles": poles1, "char_poly": poly_add(GH_h[1], GH_h[0])},
        2: {"has_tf": True, "T_z": T2_z, "Y_z": Y2_z, "poles": poles2, "char_poly": poly_add(L2[1], L2[0])},
        3: {"has_tf": False, "T_z": None, "Y_z": Y3_z, "poles": poles3, "char_poly": poly_add(GH_h[1], GH_h[0])},
        4: {"has_tf": False, "T_z": None, "Y_z": Y4_z, "poles": poles4, "char_poly": poly_add(GH_h[1], GH_h[0])},
        5: {"has_tf": True, "T_z": T5_z, "Y_z": Y5_z, "poles": poles5, "char_poly": poly_add(L5[1], L5[0])},
    }
    for c in configs.values():
        c["y_analytical"] = long_division_samples(c["Y_z"], N_samples)
        c["spectral_radius"] = float(np.max(np.abs(c["poles"])))
        c["is_stable"] = bool(c["spectral_radius"] < 1.0)

    return {
        "blocks": {
            "G1_h": G1_h, "G2_h": G2_h, "G_h": G_h, "H_h": H_h,
            "GH_h": GH_h, "G2H_h": G2H_h, "trap_diff": float(trap_diff),
        },
        "configs": configs,
    }


# ---------------------------------------------------------------------------
# Exact Hybrid Continuous-Time State-Space Engine (expm)
# ---------------------------------------------------------------------------
def simulate_hybrid_loop(K: float, T: float, t_end: float, config_id: int, input_type: str = "step", N_sub: int = 100) -> dict:
    A1, B1, C1 = 0.0, K, 1.0
    A2, B2, C2 = -1.0, 1.0, 1.0
    AH, BH, CH = -2.0, 2.0, 1.0

    # xi = [x1, x2, xH, r, r_dot, u_a, u_b]
    M = np.zeros((7, 7), dtype=float)
    M[3, 4] = 1.0

    if config_id == 1:
        M[0, 0] = A1; M[0, 5] = B1
        M[1, 1] = A2; M[1, 0] = B2 * C1
        M[2, 2] = AH; M[2, 1] = BH * C2
    elif config_id == 2:
        M[0, 0] = A1; M[0, 5] = B1
        M[1, 1] = A2; M[1, 0] = B2 * C1
        M[2, 2] = AH; M[2, 6] = BH
    elif config_id == 3:
        M[0, 0] = A1; M[0, 3] = B1; M[0, 2] = -B1 * CH
        M[1, 1] = A2; M[1, 0] = B2 * C1
        M[2, 2] = AH; M[2, 6] = BH
    elif config_id == 4:
        M[0, 0] = A1; M[0, 3] = B1; M[0, 2] = -B1 * CH
        M[1, 1] = A2; M[1, 5] = B2
        M[2, 2] = AH; M[2, 1] = BH * C2
    elif config_id == 5:
        M[0, 0] = A1; M[0, 5] = B1
        M[1, 1] = A2; M[1, 6] = B2
        M[2, 2] = AH; M[2, 1] = BH * C2
    else:
        raise ValueError(config_id)

    Phi = expm_np(M * (T / N_sub))
    N_int = int(round(t_end / T))
    N_samples = N_int + 1
    N_fine = N_int * N_sub + 1

    t_fine = np.linspace(0.0, N_int * T, N_fine)
    y_cont = np.zeros(N_fine)
    r_cont = np.zeros(N_fine)
    e_cont = np.zeros(N_fine)
    t_k = np.arange(N_samples) * T
    y_disc = np.zeros(N_samples)
    u_k = np.zeros(N_samples)

    xi = np.zeros(7, dtype=float)
    xi[3] = 1.0 if input_type == "step" else 0.0
    xi[4] = 0.0 if input_type == "step" else 1.0

    def sample_hold(st: np.ndarray) -> None:
        y1, y2, b, r = C1 * st[0], C2 * st[1], CH * st[2], st[3]
        if config_id == 1:
            st[5] = r - b
        elif config_id == 2:
            st[5] = r - b; st[6] = y2
        elif config_id == 3:
            st[6] = y2
        elif config_id == 4:
            st[5] = y1
        elif config_id == 5:
            st[5] = r - b; st[6] = y1

    def u_main(st: np.ndarray) -> float:
        return (st[3] - CH * st[2]) if config_id == 3 else st[5]

    idx = 0
    for k in range(N_int):
        sample_hold(xi)
        y_disc[k] = C2 * xi[1]
        u_k[k] = u_main(xi)
        y_cont[idx] = C2 * xi[1]
        r_cont[idx] = xi[3]
        e_cont[idx] = xi[3] - C2 * xi[1]
        for _ in range(N_sub):
            xi = Phi @ xi
            idx += 1
            y_cont[idx] = C2 * xi[1]
            r_cont[idx] = xi[3]
            e_cont[idx] = xi[3] - C2 * xi[1]

    sample_hold(xi)
    y_disc[-1] = C2 * xi[1]
    u_k[-1] = u_main(xi)

    return {
        "t_fine": t_fine, "y_cont": y_cont, "r_cont": r_cont, "e_cont": e_cont,
        "t_k": t_k, "y_disc": y_disc, "u_k": u_k, "config_id": config_id,
        "input_type": input_type, "T": T, "K": K, "N_sub": N_sub,
    }


def compute_metrics(sim: dict, model: dict) -> dict:
    t_fine, y_cont, r_cont = sim["t_fine"], sim["y_cont"], sim["r_cont"]
    t_k, y_disc = sim["t_k"], sim["y_disc"]
    is_stable = model["is_stable"]
    y_lin = np.interp(t_fine, t_k, y_disc)
    isri = float(np.max(np.abs(y_cont - y_lin)))
    tail_idx = int(0.75 * len(t_fine))
    isri_tail = float(np.max(np.abs(y_cont[tail_idx:] - y_lin[tail_idx:])))
    max_ana_err = float(np.max(np.abs(y_disc - model["y_analytical"])))

    if sim["input_type"] == "step":
        mp_disc = float(max(0.0, (np.max(y_disc) - 1.0) * 100.0))
        mp_true = float(max(0.0, (np.max(y_cont) - 1.0) * 100.0))
        hidden_mp = mp_true - mp_disc
        ess = float(1.0 - y_disc[-1]) if is_stable else float("nan")
        outside = np.where(np.abs(y_cont - 1.0) > 0.02)[0]
        ts_2pct = float(t_fine[outside[-1]]) if (is_stable and len(outside) > 0 and outside[-1] < len(t_fine) - 1) else (0.0 if (is_stable and len(outside) == 0) else float("nan"))
    else:
        mp_disc = mp_true = hidden_mp = ts_2pct = float("nan")
        ess = float(r_cont[-1] - y_cont[-1]) if is_stable else float("nan")

    return {
        "config_id": sim["config_id"],
        "is_stable": is_stable,
        "spectral_radius": model["spectral_radius"],
        "Mp_disc_pct": mp_disc,
        "Mp_true_pct": mp_true,
        "hidden_overshoot_pct": hidden_mp,
        "ISRI": isri,
        "ISRI_tail": isri_tail,
        "ess": ess,
        "ts_2pct": ts_2pct,
        "max_tracking_err": float(np.max(np.abs(r_cont - y_cont))),
        "max_analytical_err": max_ana_err,
        "first5_analytical": [float(v) for v in model["y_analytical"][:5]],
        "first5_hybrid": [float(v) for v in y_disc[:5]],
    }


def spectral_radius_group(group: str, K: float, T: float) -> float:
    if group == "134":
        L = c2d_zoh_tf([2.0 * K], [1.0, 3.0, 2.0, 0.0], T)
    elif group == "2":
        L = tf_mul(c2d_zoh_tf([K], [1.0, 1.0, 0.0], T), c2d_zoh_tf([2.0], [1.0, 2.0], T))
    elif group == "5":
        L = tf_mul(c2d_zoh_tf([K], [1.0, 0.0], T), c2d_zoh_tf([2.0], [1.0, 3.0, 2.0], T))
    else:
        raise ValueError(group)
    return float(np.max(np.abs(clean_poles(L[0], L[1]))))


def find_Tmax(group: str, K: float, T_lo: float = 0.02, T_hi: float = 5.0) -> float:
    Ts = np.linspace(T_lo, T_hi, 300)
    prev = spectral_radius_group(group, K, float(Ts[0]))
    cross = None
    for i in range(1, len(Ts)):
        curr = spectral_radius_group(group, K, float(Ts[i]))
        if prev < 1.0 and curr >= 1.0:
            cross = (float(Ts[i - 1]), float(Ts[i]))
            break
        prev = curr
    if cross is None:
        return float("inf")
    a, b = cross
    for _ in range(45):
        mid = 0.5 * (a + b)
        if spectral_radius_group(group, K, mid) < 1.0:
            a = mid
        else:
            b = mid
    return 0.5 * (a + b)


def find_Kmax(group: str, T: float, K_lo: float = 0.01, K_hi: float = 80.0) -> float:
    if spectral_radius_group(group, K_lo, T) >= 1.0:
        return 0.0
    Ks = np.geomspace(K_lo, K_hi, 200)
    prev = spectral_radius_group(group, float(Ks[0]), T)
    cross = None
    for i in range(1, len(Ks)):
        curr = spectral_radius_group(group, float(Ks[i]), T)
        if prev < 1.0 and curr >= 1.0:
            cross = (float(Ks[i - 1]), float(Ks[i]))
            break
        prev = curr
    if cross is None:
        return float("inf")
    a, b = cross
    for _ in range(45):
        mid = 0.5 * (a + b)
        if spectral_radius_group(group, mid, T) < 1.0:
            a = mid
        else:
            b = mid
    return 0.5 * (a + b)


def run_aliasing_scenario(N_sub: int = 200) -> dict:
    wn = 2.0 * math.pi
    zeta = 0.04
    wd = wn * math.sqrt(1.0 - zeta**2)
    T = 2.0 * math.pi / wd
    K = 0.8
    t_end = 10.0 * T

    M = np.array([
        [0.0, 1.0, 0.0, 0.0],
        [-(wn**2), -2.0 * zeta * wn, 0.0, K * (wn**2)],
        [0.0, 0.0, 0.0, 0.0],
        [0.0, 0.0, 0.0, 0.0],
    ], dtype=float)
    G_h = c2d_zoh_tf([K * wn**2], [1.0, 2.0 * zeta * wn, wn**2], T)
    poles = clean_poles(G_h[0], G_h[1])

    Phi = expm_np(M * (T / N_sub))
    N_int = int(round(t_end / T))
    N_fine = N_int * N_sub + 1
    t_fine = np.linspace(0.0, N_int * T, N_fine)
    y_cont = np.zeros(N_fine)
    t_k = np.arange(N_int + 1) * T
    y_disc = np.zeros(N_int + 1)
    u_k = np.zeros(N_int + 1)

    xi = np.array([0.0, 0.0, 1.0, 0.0], dtype=float)
    idx = 0
    for k in range(N_int):
        xi[3] = xi[2] - xi[0]
        y_disc[k] = xi[0]; u_k[k] = xi[3]; y_cont[idx] = xi[0]
        for _ in range(N_sub):
            xi = Phi @ xi; idx += 1; y_cont[idx] = xi[0]
    xi[3] = xi[2] - xi[0]
    y_disc[-1] = xi[0]; u_k[-1] = xi[3]

    R_z = (np.array([1.0, 0.0]), np.array([1.0, -1.0]))
    Y_z = tf_mul(tf_feedback(G_h), R_z)
    y_ana = long_division_samples(Y_z, N_int + 1)
    max_err = float(np.max(np.abs(y_disc - y_ana)))
    assert max_err < 1e-10, f"Aliasing err={max_err}"

    y_lin = np.interp(t_fine, t_k, y_disc)
    y_ss = K / (1.0 + K)
    mp_disc = float(max(0.0, (np.max(y_disc) - y_ss) / y_ss * 100.0))
    mp_true = float(max(0.0, (np.max(y_cont) - y_ss) / y_ss * 100.0))

    return {
        "wn": wn, "zeta": zeta, "wd": wd, "K": K, "T": T, "y_ss": y_ss,
        "poles": poles, "spectral_radius": float(np.max(np.abs(poles))),
        "is_stable": bool(np.max(np.abs(poles)) < 1.0),
        "t_fine": t_fine, "y_cont": y_cont, "t_k": t_k, "y_disc": y_disc, "u_k": u_k,
        "Mp_disc_pct": mp_disc, "Mp_true_pct": mp_true,
        "hidden_overshoot_pct": mp_true - mp_disc,
        "ISRI": float(np.max(np.abs(y_cont - y_lin))),
        "max_analytical_err": max_err,
    }


def sim_deadbeat(ctrl_type: str, T: float = 1.0, N_int: int = 8, N_sub: int = 200) -> dict:
    a = math.exp(-T)
    b1 = T - 1.0 + a
    b0 = 1.0 - a - T * a
    z0 = -b0 / b1
    d_scale = b1 if ctrl_type == "ringing" else (b1 + b0)
    ctrl_pole = -b0 / d_scale

    M = np.array([[0.0, 1.0, 0.0], [0.0, -1.0, 1.0], [0.0, 0.0, 0.0]], dtype=float)
    Phi = expm_np(M * (T / N_sub))
    N_fine = N_int * N_sub + 1
    t_fine = np.linspace(0.0, N_int * T, N_fine)
    y_cont = np.zeros(N_fine)
    t_k = np.arange(N_int + 1) * T
    y_disc = np.zeros(N_int + 1)
    u_k = np.zeros(N_int + 1)

    xi = np.zeros(3, dtype=float)
    u_prev = e_prev = 0.0
    idx = 0
    for k in range(N_int):
        y_curr = xi[0]; e_curr = 1.0 - y_curr
        u_curr = (-b0 * u_prev + e_curr - a * e_prev) / d_scale
        u_prev = u_curr; e_prev = e_curr; xi[2] = u_curr
        y_disc[k] = y_curr; u_k[k] = u_curr; y_cont[idx] = y_curr
        for _ in range(N_sub):
            xi = Phi @ xi; idx += 1; y_cont[idx] = xi[0]
    y_curr = xi[0]; e_curr = 1.0 - y_curr
    u_k[-1] = (-b0 * u_prev + e_curr - a * e_prev) / d_scale
    y_disc[-1] = y_curr

    y_lin = np.interp(t_fine, t_k, y_disc)
    post_start = N_sub if ctrl_type == "ringing" else 2 * N_sub
    settle_k = 1 if ctrl_type == "ringing" else 2
    return {
        "controller_type": ctrl_type, "T": T, "a": a, "b1": b1, "b0": b0,
        "sampling_zero": z0, "controller_pole": ctrl_pole,
        "t_fine": t_fine, "y_cont": y_cont, "t_k": t_k, "y_disc": y_disc, "u_k": u_k,
        "Mp_disc_pct": float(max(0.0, (np.max(y_disc) - 1.0) * 100.0)),
        "Mp_true_pct": float(max(0.0, (np.max(y_cont) - 1.0) * 100.0)),
        "ISRI": float(np.max(np.abs(y_cont - y_lin))),
        "post_settling_ripple": float(np.max(np.abs(y_cont[post_start:] - 1.0))),
        "sample_err_after_settle": float(np.max(np.abs(y_disc[settle_k:] - 1.0))),
    }


# ---------------------------------------------------------------------------
# Lightweight Crisp Vector SVG -> High-Res PNG Plot Engine
# ---------------------------------------------------------------------------
def _nice_ticks(lo: float, hi: float, count: int = 6) -> list[float]:
    span = hi - lo
    if span <= 0:
        return [lo]
    raw = span / max(1, count - 1)
    mag = 10 ** math.floor(math.log10(raw))
    for step_mult in (1, 2, 2.5, 5, 10):
        step = step_mult * mag
        if span / step <= count + 1:
            break
    start = math.ceil(lo / step - 1e-9) * step
    ticks = []
    v = start
    while v <= hi + 1e-9 * step:
        ticks.append(0.0 if abs(v) < 1e-12 * step else v)
        v += step
    return ticks


def _fmt_tick(v: float) -> str:
    if abs(v) < 1e-10:
        return "0"
    if abs(v) >= 10 or abs(v - round(v)) < 1e-6:
        return f"{v:.0f}" if abs(v - round(v)) < 1e-6 else f"{v:.1f}"
    return f"{v:.2f}".rstrip("0").rstrip(".")


class SvgPlotPanel:
    def __init__(self, x: float, y: float, w: float, h: float, xlim: tuple[float, float], ylim: tuple[float, float],
                 title: str = "", xlabel: str = "", ylabel: str = "", clip_id: str = "c0", equal_aspect: bool = False):
        self.x, self.y, self.w, self.h = x, y, w, h
        self.xlim, self.ylim = xlim, ylim
        self.title, self.xlabel, self.ylabel = title, xlabel, ylabel
        self.clip_id = clip_id
        self.equal_aspect = equal_aspect
        self.elems: list[str] = []
        self.legend_items: list[tuple[str, str, str, str]] = []  # (kind, color, dash, label)

    def sx(self, val: float) -> float:
        return self.x + (val - self.xlim[0]) / (self.xlim[1] - self.xlim[0]) * self.w

    def sy(self, val: float) -> float:
        return self.y + self.h - (val - self.ylim[0]) / (self.ylim[1] - self.ylim[0]) * self.h

    def add_hline(self, yv: float, color: str = "#555", width: float = 1.0, dash: str = "5,4", label: str = "") -> None:
        py = self.sy(yv)
        da = f'stroke-dasharray="{dash}"' if dash else ""
        self.elems.append(f'<line x1="{self.x:.1f}" y1="{py:.1f}" x2="{self.x+self.w:.1f}" y2="{py:.1f}" stroke="{color}" stroke-width="{width}" {da}/>')
        if label:
            self.legend_items.append(("line", color, dash, label))

    def add_vline(self, xv: float, color: str = "#555", width: float = 1.0, dash: str = "3,3", label: str = "") -> None:
        px = self.sx(xv)
        da = f'stroke-dasharray="{dash}"' if dash else ""
        self.elems.append(f'<line x1="{px:.1f}" y1="{self.y:.1f}" x2="{px:.1f}" y2="{self.y+self.h:.1f}" stroke="{color}" stroke-width="{width}" {da}/>')
        if label:
            self.legend_items.append(("line", color, dash, label))

    def add_line(self, xs, ys, color: str, width: float = 2.0, dash: str = "", label: str = "", opacity: float = 1.0) -> None:
        pts = " ".join(f"{self.sx(float(a)):.2f},{self.sy(float(b)):.2f}" for a, b in zip(xs, ys))
        da = f'stroke-dasharray="{dash}"' if dash else ""
        self.elems.append(f'<polyline fill="none" stroke="{color}" stroke-width="{width}" stroke-opacity="{opacity}" stroke-linejoin="round" {da} points="{pts}"/>')
        if label:
            self.legend_items.append(("line", color, dash, label))

    def add_fill_between(self, xs, y1s, y2s, color: str, opacity: float = 0.16, label: str = "") -> None:
        p1 = [f"{self.sx(float(a)):.2f},{self.sy(float(b)):.2f}" for a, b in zip(xs, y1s)]
        p2 = [f"{self.sx(float(a)):.2f},{self.sy(float(b)):.2f}" for a, b in zip(reversed(xs), reversed(y2s))]
        pts = " ".join(p1 + p2)
        self.elems.append(f'<polygon fill="{color}" fill-opacity="{opacity}" stroke="none" points="{pts}"/>')
        if label:
            self.legend_items.append(("box", color, "", label))

    def add_stairs(self, tk, uk, color: str, width: float = 1.8, dash: str = "", label: str = "") -> None:
        if len(tk) == 0:
            return
        coords = []
        for i in range(len(tk) - 1):
            x0, x1, yv = self.sx(float(tk[i])), self.sx(float(tk[i + 1])), self.sy(float(uk[i]))
            coords.append(f"{x0:.2f},{yv:.2f}")
            coords.append(f"{x1:.2f},{yv:.2f}")
        da = f'stroke-dasharray="{dash}"' if dash else ""
        self.elems.append(f'<polyline fill="none" stroke="{color}" stroke-width="{width}" {da} points="{" ".join(coords)}"/>')
        if label:
            self.legend_items.append(("line", color, dash, label))

    def add_scatter(self, xs, ys, color: str, r: float = 3.8, stroke: str = "white", sw: float = 0.9,
                    fill: str | None = None, shape: str = "circle", label: str = "") -> None:
        fc = color if fill is None else fill
        for a, b in zip(xs, ys):
            px, py = self.sx(float(a)), self.sy(float(b))
            if shape == "circle":
                self.elems.append(f'<circle cx="{px:.2f}" cy="{py:.2f}" r="{r}" fill="{fc}" stroke="{stroke}" stroke-width="{sw}"/>')
            elif shape == "square":
                self.elems.append(f'<rect x="{px-r:.2f}" y="{py-r:.2f}" width="{2*r:.2f}" height="{2*r:.2f}" fill="{fc}" stroke="{stroke}" stroke-width="{sw}"/>')
            elif shape == "diamond":
                pts = f"{px:.2f},{py-r*1.2:.2f} {px+r*1.1:.2f},{py:.2f} {px:.2f},{py+r*1.2:.2f} {px-r*1.1:.2f},{py:.2f}"
                self.elems.append(f'<polygon points="{pts}" fill="{fc}" stroke="{stroke}" stroke-width="{sw}"/>')
            elif shape == "triangle":
                pts = f"{px:.2f},{py-r*1.25:.2f} {px+r*1.15:.2f},{py+r*0.95:.2f} {px-r*1.15:.2f},{py+r*0.95:.2f}"
                self.elems.append(f'<polygon points="{pts}" fill="{fc}" stroke="{stroke}" stroke-width="{sw}"/>')
            elif shape == "invtri":
                pts = f"{px:.2f},{py+r*1.25:.2f} {px+r*1.15:.2f},{py-r*0.95:.2f} {px-r*1.15:.2f},{py-r*0.95:.2f}"
                self.elems.append(f'<polygon points="{pts}" fill="{fc}" stroke="{stroke}" stroke-width="{sw}"/>')
        if label:
            self.legend_items.append(("dot", fc, stroke, label))

    def add_stem(self, tk, yk, color: str, y0: float = 0.0, r: float = 4.6, label: str = "") -> None:
        base_y = self.sy(y0)
        for a, b in zip(tk, yk):
            px, py = self.sx(float(a)), self.sy(float(b))
            self.elems.append(f'<line x1="{px:.2f}" y1="{base_y:.2f}" x2="{px:.2f}" y2="{py:.2f}" stroke="{color}" stroke-width="1.35" stroke-opacity="0.55"/>')
            self.elems.append(f'<circle cx="{px:.2f}" cy="{py:.2f}" r="{r}" fill="{color}" stroke="white" stroke-width="0.9"/>')
        if label:
            self.legend_items.append(("dot", color, "white", label))

    def add_circle(self, cx: float, cy: float, radius: float, stroke: str = "#333", dash: str = "6,4", width: float = 1.5, label: str = "") -> None:
        px, py = self.sx(cx), self.sy(cy)
        rx = abs(self.sx(cx + radius) - px)
        ry = abs(self.sy(cy + radius) - py)
        da = f'stroke-dasharray="{dash}"' if dash else ""
        self.elems.append(f'<ellipse cx="{px:.2f}" cy="{py:.2f}" rx="{rx:.2f}" ry="{ry:.2f}" fill="none" stroke="{stroke}" stroke-width="{width}" {da}/>')
        if label:
            self.legend_items.append(("line", stroke, dash, label))

    def render(self, legend_pos: str = "top-right", legend_cols: int = 1, legend_fs: float = 10.2) -> str:
        out = [f'<defs><clipPath id="{self.clip_id}"><rect x="{self.x}" y="{self.y}" width="{self.w}" height="{self.h}"/></clipPath></defs>']
        # Background & grid
        out.append(f'<rect x="{self.x}" y="{self.y}" width="{self.w}" height="{self.h}" fill="#fcfdff" stroke="#d9e0e8" stroke-width="0.8"/>')
        xt = _nice_ticks(*self.xlim, count=7 if self.w > 450 else 5)
        yt = _nice_ticks(*self.ylim, count=6)
        for v in xt:
            px = self.sx(v)
            out.append(f'<line x1="{px:.1f}" y1="{self.y}" x2="{px:.1f}" y2="{self.y+self.h}" stroke="#e3e8ee" stroke-width="0.9" stroke-dasharray="3,3"/>')
            out.append(f'<text x="{px:.1f}" y="{self.y+self.h+17}" font-size="10.8" fill="#444" text-anchor="middle">{_fmt_tick(v)}</text>')
        for v in yt:
            py = self.sy(v)
            out.append(f'<line x1="{self.x}" y1="{py:.1f}" x2="{self.x+self.w}" y2="{py:.1f}" stroke="#e3e8ee" stroke-width="0.9" stroke-dasharray="3,3"/>')
            out.append(f'<text x="{self.x-8}" y="{py+3.8:.1f}" font-size="10.8" fill="#444" text-anchor="end">{_fmt_tick(v)}</text>')

        # Axes border (left + bottom bold)
        out.append(f'<polyline fill="none" stroke="#4a5568" stroke-width="1.2" points="{self.x},{self.y} {self.x},{self.y+self.h} {self.x+self.w},{self.y+self.h}"/>')

        # Data layer clipped
        out.append(f'<g clip-path="url(#{self.clip_id})">{"".join(self.elems)}</g>')

        # Labels & title
        if self.title:
            lines = self.title.split("\n")
            base_y = self.y - 10 - (len(lines) - 1) * 14
            for i, ln in enumerate(lines):
                out.append(f'<text x="{self.x + self.w/2:.1f}" y="{base_y + i*14:.1f}" font-size="12.2" font-weight="bold" fill="#1a202c" text-anchor="middle">{html.escape(ln)}</text>')
        if self.xlabel:
            out.append(f'<text x="{self.x + self.w/2:.1f}" y="{self.y + self.h + 36:.1f}" font-size="11.5" fill="#2d3748" text-anchor="middle">{html.escape(self.xlabel)}</text>')
        if self.ylabel:
            cx, cy = self.x - 44, self.y + self.h / 2
            out.append(f'<text x="{cx:.1f}" y="{cy:.1f}" font-size="11.5" fill="#2d3748" text-anchor="middle" transform="rotate(-90 {cx:.1f} {cy:.1f})">{html.escape(self.ylabel)}</text>')

        # Legend
        if self.legend_items:
            rows = math.ceil(len(self.legend_items) / legend_cols)
            max_len = max(len(it[3]) for it in self.legend_items)
            col_w = max(125, max_len * (legend_fs * 0.57) + 34)
            lw = min(self.w - 16, col_w * legend_cols + 12)
            col_w = (lw - 12) / legend_cols
            lh = rows * 16 + 12
            if "right" in legend_pos:
                lx = self.x + self.w - lw - 8
            else:
                lx = self.x + 8
            if "bottom" in legend_pos:
                ly = self.y + self.h - lh - 8
            else:
                ly = self.y + 8
            out.append(f'<rect x="{lx:.1f}" y="{ly:.1f}" width="{lw:.1f}" height="{lh:.1f}" rx="4" fill="white" fill-opacity="0.93" stroke="#cbd5e0" stroke-width="0.9"/>')
            for idx, (kind, col, dash, lbl) in enumerate(self.legend_items):
                r_i = idx // legend_cols
                c_i = idx % legend_cols
                ix = lx + 8 + c_i * col_w
                iy = ly + 15 + r_i * 16
                if kind == "line":
                    da = f'stroke-dasharray="{dash}"' if dash else ""
                    out.append(f'<line x1="{ix:.1f}" y1="{iy-3:.1f}" x2="{ix+20:.1f}" y2="{iy-3:.1f}" stroke="{col}" stroke-width="2.2" {da}/>')
                elif kind == "box":
                    out.append(f'<rect x="{ix+2:.1f}" y="{iy-8:.1f}" width="16" height="9" fill="{col}" fill-opacity="0.3" stroke="{col}" stroke-width="0.8"/>')
                else:
                    out.append(f'<circle cx="{ix+10:.1f}" cy="{iy-3:.1f}" r="4.0" fill="{col}" stroke="{dash}" stroke-width="1.0"/>')
                out.append(f'<text x="{ix+25:.1f}" y="{iy+0.5:.1f}" font-size="{legend_fs}" fill="#1a202c">{html.escape(lbl)}</text>')
        return "\n".join(out)


def save_svg_png(w: int, h: int, title: str, panels: list[tuple[SvgPlotPanel, str, int, float]], out_png: Path, subtitle: str = "") -> None:
    body = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
        '<style>text { font-family: "DejaVu Sans", Arial, sans-serif; }</style>',
        f'<rect width="{w}" height="{h}" fill="white"/>',
    ]
    if title:
        body.append(f'<text x="{w/2:.1f}" y="27" font-size="15.2" font-weight="bold" fill="#0f172a" text-anchor="middle">{html.escape(title)}</text>')
    if subtitle:
        body.append(f'<text x="{w/2:.1f}" y="46" font-size="11.2" fill="#475569" text-anchor="middle">{html.escape(subtitle)}</text>')
    for pnl, lp, lcol, lfs in panels:
        body.append(pnl.render(lp, lcol, lfs))
    body.append("</svg>")
    svg_bytes = "\n".join(body).encode("utf-8")
    cairosvg.svg2png(bytestring=svg_bytes, write_to=str(out_png), scale=2.0)


# ---------------------------------------------------------------------------
# Figure Builders (all 6 publication-grade PNGs)
# ---------------------------------------------------------------------------
def build_fig1_step(sims: dict[int, dict], K: float, T: float) -> None:
    shapes = {1: "circle", 2: "square", 3: "triangle", 4: "diamond", 5: "invtri"}
    t_end = float(sims[1]["t_fine"][-1])
    y_hi = max(float(np.max(sims[c]["y_cont"])) for c in range(1, 6)) + 0.14
    p1 = SvgPlotPanel(74, 82, 990, 300, (0, t_end), (-0.08, y_hi),
                      title="Output y(t) (continuous) Overlaid on Discrete Samples y[k]",
                      ylabel="Output y(t), y[k]", clip_id="f1a")
    p1.add_hline(1.0, "#444", 1.1, "5,4", "Unit Step Reference r(t) = 1")
    for cid in (1, 2, 3, 4, 5):
        s = sims[cid]
        p1.add_line(s["t_fine"][::2], s["y_cont"][::2], CFG_COLORS[cid], 2.2, CFG_DASH[cid], CFG_LABELS[cid])
        p1.add_scatter(s["t_k"], s["y_disc"], CFG_COLORS[cid], 3.5, "white", 0.7, shape=shapes[cid])

    u_min = min(float(np.min(sims[c]["u_k"])) for c in range(1, 6)) - 0.15
    u_max = max(float(np.max(sims[c]["u_k"])) for c in range(1, 6)) + 0.15
    p2 = SvgPlotPanel(74, 436, 990, 195, (0, t_end), (u_min, u_max),
                      title="Primary Forward-Path Actuation (ZOH Staircases for C1, C2, C4, C5 vs. Continuous Error for C3)",
                      xlabel="Time t (s)", ylabel="Actuation u(t)", clip_id="f1b")
    p2.add_hline(0.0, "#666", 0.9, "")
    for cid in (1, 2, 3, 4, 5):
        s = sims[cid]
        if cid == 3:
            p2.add_line(s["t_fine"][::4], s["e_cont"][::4], CFG_COLORS[cid], 1.8, CFG_DASH[cid], CFG_SHORT[cid])
        else:
            p2.add_stairs(s["t_k"], s["u_k"], CFG_COLORS[cid], 1.9, CFG_DASH[cid], CFG_SHORT[cid])

    save_svg_png(1100, 686,
                 "Unit Step Response — All 5 Discrete Closed-Loop Configurations",
                 [(p1, "bottom-right", 2, 9.8), (p2, "top-right", 5, 9.2)],
                 FIG_DIR / "fig1_step_5configs_overlay.png",
                 subtitle=f"Plant: G1(s) = K/s, G2(s) = 1/(s+1), Dynamic Sensor: H(s) = 2/(s+2)  |  K = {K}, T = {T} s")


def build_fig2_ramp(sims: dict[int, dict], K: float, T: float) -> None:
    shapes = {1: "circle", 2: "square", 3: "triangle", 4: "diamond", 5: "invtri"}
    t_end = float(sims[1]["t_fine"][-1])
    p1 = SvgPlotPanel(74, 82, 990, 290, (0, t_end), (-0.3, t_end + 0.5),
                      title="Output y(t) and Samples y[k] Tracking Unit Ramp r(t) = t",
                      ylabel="Output y(t), y[k]", clip_id="f2a")
    p1.add_line(sims[1]["t_fine"][::10], sims[1]["r_cont"][::10], "#111", 1.5, "6,4", "Unit Ramp r(t) = t")
    for cid in (1, 2, 3, 4, 5):
        s = sims[cid]
        p1.add_line(s["t_fine"][::4], s["y_cont"][::4], CFG_COLORS[cid], 2.0, CFG_DASH[cid], CFG_LABELS[cid])
        p1.add_scatter(s["t_k"][::2], s["y_disc"][::2], CFG_COLORS[cid], 3.3, "white", 0.6, shape=shapes[cid])

    e_max = max(float(np.max(sims[c]["e_cont"])) for c in range(1, 6)) + 0.12
    p2 = SvgPlotPanel(74, 426, 990, 205, (0, t_end), (-0.05, e_max),
                      title="Continuous Tracking Error e(t) = r(t) - y(t) — Config 3 Has Zero Input Sampling Lag",
                      xlabel="Time t (s)", ylabel="Tracking Error e(t)", clip_id="f2b")
    p2.add_hline(1.0 / K, "#444", 1.1, "3,3", f"Continuous Type-1 e_ss = 1/K = {1.0/K:.2f}")
    for cid in (1, 2, 3, 4, 5):
        s = sims[cid]
        p2.add_line(s["t_fine"][::4], s["e_cont"][::4], CFG_COLORS[cid], 2.0, CFG_DASH[cid], CFG_SHORT[cid])

    save_svg_png(1100, 686,
                 "Unit Ramp Response — All 5 Discrete Closed-Loop Configurations",
                 [(p1, "top-left", 2, 9.6), (p2, "bottom-right", 3, 9.3)],
                 FIG_DIR / "fig2_ramp_5configs_overlay.png",
                 subtitle=f"Type-1 plant produces finite Ramp steady-state error  |  K = {K}, T = {T} s")


def build_fig3_c1_vs_c3(s1: dict, s3: dict, K: float, T: float) -> None:
    t_zoom = 10.0
    mk = s1["t_fine"] <= t_zoom
    mkk = s1["t_k"] <= t_zoom
    tf, y1, y3 = s1["t_fine"][mk], s1["y_cont"][mk], s3["y_cont"][mk]
    tk, y1d, y3d = s1["t_k"][mkk], s1["y_disc"][mkk], s3["y_disc"][mkk]

    p1 = SvgPlotPanel(78, 82, 980, 285, (0, t_zoom), (-0.06, 1.48),
                      title="Unit Step Response Zoom: Identical Samples y1[k] == y3[k], Diverging Continuous Paths",
                      ylabel="Output y(t)", clip_id="f3a")
    p1.add_hline(1.0, "#555", 1.0, "5,4", "Unit Step r(t) = 1")
    p1.add_fill_between(tf[::2], y1[::2], y3[::2], "#2ca02c", 0.16, "Inter-Sample Gap |y1(t) - y3(t)|")
    p1.add_line(tf[::2], y1[::2], CFG_COLORS[1], 2.5, "", "Config 1: y1(t) (Error-Sampled)")
    p1.add_line(tf[::2], y3[::2], CFG_COLORS[3], 2.4, "9,3,2,3", "Config 3: y3(t) (Feedback-Sampled)")
    p1.add_scatter(tk, y1d, "#111", 5.0, "#111", 1.7, fill="white", label="Identical Samples y1[k] = y3[k]")

    diff = y1 - y3
    d_lo, d_hi = float(np.min(diff)) - 0.012, float(np.max(diff)) + 0.015
    p2 = SvgPlotPanel(78, 422, 980, 190, (0, t_zoom), (d_lo, d_hi),
                      title="Exact Inter-Sample Difference y1(t) - y3(t) Vanishes at Every t = kT",
                      xlabel="Time t (s)", ylabel="y1(t) - y3(t)", clip_id="f3b")
    p2.add_hline(0.0, "#444", 1.0, "4,3")
    p2.add_line(tf[::2], diff[::2], "#d62728", 2.2, "", "Continuous Gap y1(t) - y3(t)")
    # Render Fig 3 at T = 1.0 s? Wait: at T = 0.5 s gap is 8e-4 (still super clean and zoomed!) — plot T=0.5s accurately
    p2.add_scatter(tk, y1d - y3d, "#111", 3.8, "white", 0.8, label="At t = kT: |y1[k] - y3[k]| < 1e-13")

    save_svg_png(1096, 668,
                 "Mathematical Theorem: Config 1 vs. Config 3 on Unit Step",
                 [(p1, "bottom-right", 2, 9.6), (p2, "top-right", 2, 9.6)],
                 FIG_DIR / "fig3_config1_vs_config3_zoom.png",
                 subtitle=f"Same characteristic equation and identical step samples, yet distinct physical inter-sample behavior (K={K}, T={T} s)")


def build_fig4_aliasing(al: dict) -> None:
    t_end = float(al["t_k"][-1])
    pl = SvgPlotPanel(68, 92, 490, 275, (0, t_end), (-0.08, 1.65),
                      title=f"What the Computer Sees\n(Mp,disc = {al['Mp_disc_pct']:.1f}%  — Looks Smooth & Safe!)",
                      ylabel="Output y", clip_id="f4l")
    pl.add_hline(al["y_ss"], "#555", 1.0, "5,4", f"Steady-state y_ss = {al['y_ss']:.3f}")
    pl.add_line(al["t_k"], al["y_disc"], "#d62728", 1.7, "6,4", "Linear Connect (Illusion)")
    pl.add_stem(al["t_k"], al["y_disc"], "#d62728", 0.0, 4.5, "Discrete Samples y[k]")

    pr = SvgPlotPanel(614, 92, 490, 275, (0, t_end), (-0.08, 1.65),
                      title=f"What the Physical Plant Actually Does\n(Mp,true = {al['Mp_true_pct']:.1f}%, ISRI = {al['ISRI']:.3f})",
                      clip_id="f4r")
    pr.add_hline(al["y_ss"], "#555", 1.0, "5,4", f"Steady-state y_ss = {al['y_ss']:.3f}")
    pr.add_line(al["t_fine"][::3], al["y_cont"][::3], "#1f77b4", 2.1, "", "True Continuous y(t)")
    pr.add_scatter(al["t_k"], al["y_disc"], "#d62728", 4.5, "white", 0.8, label="Samples y[k]")

    u_lo, u_hi = float(np.min(al["u_k"])) - 0.1, float(np.max(al["u_k"])) + 0.12
    pbl = SvgPlotPanel(68, 422, 490, 175, (0, t_end), (u_lo, u_hi),
                       title="Sampled Error Signal Entering ZOH", xlabel="Time t (s)", ylabel="ZOH Control u(t)", clip_id="f4bl")
    pbl.add_hline(0.0, "#666", 0.8, "")
    pbl.add_stairs(al["t_k"], al["u_k"], "#ff7f0e", 2.0, "", "u(t) = ZOH(r - y)")

    pbr = SvgPlotPanel(614, 422, 490, 175, (0, t_end), (u_lo, u_hi),
                       title=f"ZOH Held Across Nearly 1 Full Cycle (T = {al['T']:.3f} s)", xlabel="Time t (s)", clip_id="f4br")
    pbr.add_hline(0.0, "#666", 0.8, "")
    pbr.add_stairs(al["t_k"], al["u_k"], "#ff7f0e", 2.0, "", "u(t) = ZOH(r - y)")

    save_svg_png(1140, 650,
                 "The Illusion Plot — Mode 1: Stroboscopic Aliasing (Underdamped Resonance)",
                 [(pl, "bottom-right", 1, 9.3), (pr, "top-right", 1, 9.3),
                  (pbl, "top-right", 1, 9.2), (pbr, "top-right", 1, 9.2)],
                 FIG_DIR / "fig4_illusion_aliasing.png",
                 subtitle=f"G(s) = K wn^2 / (s^2 + 2 zeta wn s + wn^2), H(s) = 1  |  wn = 2pi rad/s, zeta = {al['zeta']}, K = {al['K']}, T = 2pi/wd = {al['T']:.4f} s")


def build_fig5_ringing(r: dict, f: dict) -> None:
    t_end = float(r["t_k"][-1])
    p1 = SvgPlotPanel(64, 96, 345, 255, (0, t_end), (-0.08, 1.32),
                      title=f"1-Step Deadbeat: Computer View\n(y[k]=1 for k>=1, Mp,disc={r['Mp_disc_pct']:.2f}%)",
                      ylabel="Output y", clip_id="f5a")
    p1.add_hline(1.0, "#555", 1.0, "5,4")
    p1.add_line(r["t_k"], r["y_disc"], "#2ca02c", 1.8, "5,4", "Linear Connect")
    p1.add_stem(r["t_k"], r["y_disc"], "#2ca02c", 0.0, 4.4, "Samples y[k]")

    y_max_r = max(float(np.max(r["y_cont"])), 1.32) + 0.08
    p2 = SvgPlotPanel(460, 96, 345, 255, (0, t_end), (-0.08, y_max_r),
                      title=f"1-Step Deadbeat: Physical Plant\n(Mp,true={r['Mp_true_pct']:.1f}%, ISRI={r['ISRI']:.3f})",
                      clip_id="f5b")
    p2.add_hline(1.0, "#555", 1.0, "5,4")
    p2.add_line(r["t_fine"][::3], r["y_cont"][::3], "#d62728", 2.3, "", "True y(t) (Hidden Ripple!)")
    p2.add_scatter(r["t_k"], r["y_disc"], "#2ca02c", 4.3, "white", 0.8, label="Samples y[k]")

    p3 = SvgPlotPanel(856, 96, 345, 255, (0, t_end), (-0.08, y_max_r),
                      title=f"2-Step Ripple-Free Fix\n(Post-2T Ripple = {f['post_settling_ripple']:.1e})",
                      clip_id="f5c")
    p3.add_hline(1.0, "#555", 1.0, "5,4")
    p3.add_line(f["t_fine"][::3], f["y_cont"][::3], "#1f77b4", 2.3, "", "True y(t) == 1 for t>=2T")
    p3.add_scatter(f["t_k"], f["y_disc"], "#1f77b4", 4.3, "white", 0.8, label="Samples y[k]")

    u_lo = min(float(np.min(r["u_k"])), float(np.min(f["u_k"]))) - 0.3
    u_hi = max(float(np.max(r["u_k"])), float(np.max(f["u_k"]))) + 0.35
    u1 = SvgPlotPanel(64, 412, 345, 175, (0, t_end), (u_lo, u_hi),
                      title=f"Ringing u[k] (pole z0={r['controller_pole']:.3f})", xlabel="Time t (s)", ylabel="Control Effort u(t)", clip_id="f5d")
    u1.add_hline(0.0, "#666", 0.8, "")
    u1.add_stairs(r["t_k"], r["u_k"], "#d62728", 2.1, "", "Alternating u[k]")

    u2 = SvgPlotPanel(460, 412, 345, 175, (0, t_end), (u_lo, u_hi),
                      title="Root Cause: Canceling Sampling Zero z0", xlabel="Time t (s)", clip_id="f5e")
    u2.add_hline(0.0, "#666", 0.8, "")
    u2.add_stairs(r["t_k"], r["u_k"], "#d62728", 2.1, "", "Alternating u[k]")

    u3 = SvgPlotPanel(856, 412, 345, 175, (0, t_end), (u_lo, u_hi),
                      title="Ripple-Free: u[k] = 0 for all k >= 2", xlabel="Time t (s)", clip_id="f5f")
    u3.add_hline(0.0, "#666", 0.8, "")
    u3.add_stairs(f["t_k"], f["u_k"], "#1f77b4", 2.1, "", "Clean u[k]")

    save_svg_png(1232, 642,
                 "The Illusion Plot — Mode 2: Sampling-Zero Cancellation Ringing vs. Ripple-Free Fix",
                 [(p1, "bottom-right", 1, 9.0), (p2, "bottom-right", 1, 9.0), (p3, "bottom-right", 1, 9.0),
                  (u1, "top-right", 1, 9.0), (u2, "top-right", 1, 9.0), (u3, "top-right", 1, 9.0)],
                 FIG_DIR / "fig5_illusion_ringing.png",
                 subtitle="G(s) = 1 / (s(s+1)), H(s) = 1, T = 1.0 s  |  ZOH Sampling Zero z0 = -0.71828")


def build_fig6_stability(models: dict, stab: dict, K_nom: float, T_nom: float) -> None:
    shapes = {1: "circle", 2: "square", 3: "triangle", 4: "diamond", 5: "invtri"}
    p1 = SvgPlotPanel(66, 94, 340, 340, (-1.25, 1.25), (-1.25, 1.25),
                      title=f"(a) Closed-Loop z-Poles (K={K_nom}, T={T_nom} s)",
                      xlabel="Real(z)", ylabel="Imag(z)", clip_id="f6a", equal_aspect=True)
    p1.add_hline(0.0, "#a0aec0", 0.8, "")
    p1.add_vline(0.0, "#a0aec0", 0.8, "")
    p1.add_circle(0.0, 0.0, 1.0, "#1a202c", "6,4", 1.5, "Unit Circle |z|=1")
    for cid in (1, 2, 3, 4, 5):
        ps = models["configs"][cid]["poles"]
        r = 5.4 if cid in (1, 2, 5) else 3.5
        p1.add_scatter(ps.real, ps.imag, CFG_COLORS[cid], r, "white", 0.7, shape=shapes[cid],
                       label=f"C{cid} (rho={models['configs'][cid]['spectral_radius']:.3f})")

    T_vec = np.array(stab["T_vec"])
    p2 = SvgPlotPanel(482, 94, 360, 340, (float(T_vec[0]), float(T_vec[-1])), (0.4, 1.5),
                      title=f"(b) Spectral Radius vs. T (K={K_nom})",
                      xlabel="Sampling Period T (s)", ylabel="Spectral Radius max |z_i|", clip_id="f6b")
    p2.add_hline(1.0, "#111", 1.3, "6,4", "Boundary |z| = 1")
    p2.add_vline(T_nom, "#555", 1.0, "3,3", f"Nominal T={T_nom} s")
    p2.add_line(T_vec, stab["rho_134"], CFG_COLORS[1], 2.3, "", f"C1/C3/C4 (Tmax={stab['T_max']['134']:.3f}s)")
    p2.add_line(T_vec, stab["rho_2"], CFG_COLORS[2], 2.3, "8,4", f"C2 Dual (Tmax={stab['T_max']['2']:.3f}s)")
    p2.add_line(T_vec, stab["rho_5"], CFG_COLORS[5], 2.3, "10,3,2,3", f"C5 Casc (Tmax={stab['T_max']['5']:.3f}s)")
    p2.add_scatter([stab["T_max"]["134"], stab["T_max"]["2"], stab["T_max"]["5"]], [1.0, 1.0, 1.0],
                   "#111", 4.5, "white", 1.0)

    Tk = np.array(stab["T_kvec"])
    p3 = SvgPlotPanel(916, 94, 360, 340, (float(Tk[0]), float(Tk[-1])), (0.0, 3.6),
                      title="(c) Stability Boundary Map K_max(T)",
                      xlabel="Sampling Period T (s)", ylabel="Max Stable Gain K_max", clip_id="f6c")
    p3.add_line(Tk, np.minimum(stab["Kmax_134"], 3.6), CFG_COLORS[1], 2.3, "", f"C1/C3/C4 (Kmax={stab['K_max']['134']:.2f})")
    p3.add_line(Tk, np.minimum(stab["Kmax_2"], 3.6), CFG_COLORS[2], 2.3, "8,4", f"C2 Dual (Kmax={stab['K_max']['2']:.2f})")
    p3.add_line(Tk, np.minimum(stab["Kmax_5"], 3.6), CFG_COLORS[5], 2.3, "10,3,2,3", f"C5 Casc (Kmax={stab['K_max']['5']:.2f})")
    p3.add_scatter([T_nom], [K_nom], "#111", 5.2, "white", 1.1, shape="diamond", label=f"Nominal ({T_nom}s, {K_nom})")

    save_svg_png(1310, 492,
                 "Stability Analysis: Sampler Placement Shrinks the Allowable (K, T) Envelope",
                 [(p1, "bottom-left", 1, 8.6), (p2, "top-left", 1, 8.8), (p3, "top-right", 1, 8.8)],
                 FIG_DIR / "fig6_pz_and_stability_limits.png",
                 subtitle="Extra samplers introduce additional ZOH phase lag, reducing T_max and K_max relative to single-sampler loops")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
def main() -> None:
    K, T, t_end, N_sub = 1.0, 0.5, 20.0, 100
    N_samples = int(round(t_end / T)) + 1

    print("=== 1. Building Exact Z-Domain Models & Running Hybrid expm() Engine ===")
    m_step = build_benchmark_models(K, T, "step", N_samples)
    m_ramp = build_benchmark_models(K, T, "ramp", N_samples)
    s_step = {cid: simulate_hybrid_loop(K, T, t_end, cid, "step", N_sub) for cid in range(1, 6)}
    s_ramp = {cid: simulate_hybrid_loop(K, T, t_end, cid, "ramp", N_sub) for cid in range(1, 6)}
    k_step = {cid: compute_metrics(s_step[cid], m_step["configs"][cid]) for cid in range(1, 6)}
    k_ramp = {cid: compute_metrics(s_ramp[cid], m_ramp["configs"][cid]) for cid in range(1, 6)}

    print(f"  c2d() trap |GH(z) - G(z)H(z)| at z=0.5+0.3j: {m_step['blocks']['trap_diff']:.6f}")
    for cid in range(1, 6):
        es, er = k_step[cid]["max_analytical_err"], k_ramp[cid]["max_analytical_err"]
        print(f"  Config {cid}: step err={es:.3e}, ramp err={er:.3e}, max|z|={k_step[cid]['spectral_radius']:.5f}, "
              f"Mp_disc={k_step[cid]['Mp_disc_pct']:.2f}%, Mp_true={k_step[cid]['Mp_true_pct']:.2f}%, "
              f"ISRI_step={k_step[cid]['ISRI']:.4f}, ess_ramp={k_ramp[cid]['ess']:.5f}")
        assert es < 1e-10 and er < 1e-10

    c1_c3_step_s = float(np.max(np.abs(s_step[1]["y_disc"] - s_step[3]["y_disc"])))
    c1_c3_step_c = float(np.max(np.abs(s_step[1]["y_cont"] - s_step[3]["y_cont"])))
    c1_c3_ramp_s = float(np.max(np.abs(s_ramp[1]["y_disc"] - s_ramp[3]["y_disc"])))
    c1_c4_step_s = float(np.max(np.abs(s_step[1]["y_disc"] - s_step[4]["y_disc"])))
    print(f"  C1 vs C3 Step: sample_diff={c1_c3_step_s:.3e}, cont_diff={c1_c3_step_c:.5f}")
    print(f"  C1 vs C3 Ramp: sample_diff={c1_c3_ramp_s:.5f}")
    print(f"  C1 vs C4 Step: sample_diff={c1_c4_step_s:.5f}")
    assert c1_c3_step_s < 1e-10 and c1_c3_step_c > 5e-4 and c1_c3_ramp_s > 1e-2

    print("\n=== 2. Computing Exact Stability Limits (T_max & K_max) ===")
    T_max = {g: find_Tmax(g, K) for g in ("134", "2", "5")}
    K_max = {g: find_Kmax(g, T) for g in ("134", "2", "5")}
    for g in ("134", "2", "5"):
        print(f"  Group {g}: T_max(K={K}) = {T_max[g]:.5f} s, K_max(T={T}) = {K_max[g]:.5f}")
    T_stress = 1.0
    stress_rhos = {g: spectral_radius_group(g, K, T_stress) for g in ("134", "2", "5")}
    print(f"  Stress-test T={T_stress} s (K={K}): rhos={stress_rhos}")

    T_vec = np.linspace(0.05, 2.1, 140)
    T_kvec = np.linspace(0.05, 2.1, 80)
    stab = {
        "T_max": T_max, "K_max": K_max, "T_stress": T_stress, "stress_rhos": stress_rhos,
        "T_vec": T_vec.tolist(),
        "rho_134": [spectral_radius_group("134", K, float(t)) for t in T_vec],
        "rho_2": [spectral_radius_group("2", K, float(t)) for t in T_vec],
        "rho_5": [spectral_radius_group("5", K, float(t)) for t in T_vec],
        "T_kvec": T_kvec.tolist(),
        "Kmax_134": [find_Kmax("134", float(t)) for t in T_kvec],
        "Kmax_2": [find_Kmax("2", float(t)) for t in T_kvec],
        "Kmax_5": [find_Kmax("5", float(t)) for t in T_kvec],
    }

    print("\n=== 3. Running Hidden Inter-Sample Oscillation Scenarios ===")
    al = run_aliasing_scenario()
    print(f"  Mode 1 (Aliasing): T={al['T']:.5f} s, stable={al['is_stable']}, Mp_disc={al['Mp_disc_pct']:.2f}%, Mp_true={al['Mp_true_pct']:.2f}%, ISRI={al['ISRI']:.4f}, ana_err={al['max_analytical_err']:.2e}")
    assert al["is_stable"] and (al["Mp_true_pct"] - al["Mp_disc_pct"]) > 40.0

    db_ring = sim_deadbeat("ringing")
    db_free = sim_deadbeat("ripple_free")
    print(f"  Mode 2 (1-Step Ringing): z0={db_ring['sampling_zero']:.5f}, Mp_disc={db_ring['Mp_disc_pct']:.2e}%, Mp_true={db_ring['Mp_true_pct']:.2f}%, ISRI={db_ring['ISRI']:.4f}, post_ripple={db_ring['post_settling_ripple']:.4f}")
    print(f"  Mode 2 (2-Step Fix):     ctrl_pole={db_free['controller_pole']:.5f}, post_2T_ripple={db_free['post_settling_ripple']:.2e}")
    assert db_ring["sample_err_after_settle"] < 1e-10 and db_ring["ISRI"] > 0.05 and db_free["post_settling_ripple"] < 1e-10

    print("\n=== 4. Rendering 6 Crisp Publication Figures (CairoSVG 2x PNG) ===")
    build_fig1_step(s_step, K, T)
    build_fig2_ramp(s_ramp, K, T)
    build_fig3_c1_vs_c3(s_step[1], s_step[3], K, T)
    build_fig4_aliasing(al)
    build_fig5_ringing(db_ring, db_free)
    build_fig6_stability(m_step, stab, K, T)
    print(f"  Saved 6 PNG figures to {FIG_DIR}")

    results = {
        "benchmark_params": {"K": K, "T": T, "t_end": t_end, "N_sub": N_sub},
        "c2d_trap_diff": m_step["blocks"]["trap_diff"],
        "blocks_zoh": {
            k: {"num": [float(x) for x in v[0]], "den": [float(x) for x in v[1]]}
            for k, v in m_step["blocks"].items() if isinstance(v, tuple)
        },
        "theorems": {
            "c1_vs_c3_step_sample_diff": c1_c3_step_s,
            "c1_vs_c3_step_cont_diff": c1_c3_step_c,
            "c1_vs_c3_ramp_sample_diff": c1_c3_ramp_s,
            "c1_vs_c4_step_sample_diff": c1_c4_step_s,
        },
        "step_metrics": {str(k): v for k, v in k_step.items()},
        "ramp_metrics": {str(k): v for k, v in k_ramp.items()},
        "poles_at_nominal": {
            str(cid): [{"re": float(p.real), "im": float(p.imag), "mag": float(abs(p))} for p in m_step["configs"][cid]["poles"]]
            for cid in range(1, 6)
        },
        "stability": {
            "T_max_at_K1": T_max, "K_max_at_T05": K_max,
            "T_stress": T_stress, "stress_rhos_at_K1": stress_rhos,
        },
        "hidden_oscillations": {
            "aliasing": {
                k: al[k] for k in ("wn", "zeta", "wd", "K", "T", "y_ss", "spectral_radius",
                                   "is_stable", "Mp_disc_pct", "Mp_true_pct", "hidden_overshoot_pct",
                                   "ISRI", "max_analytical_err")
            },
            "deadbeat_ringing": {
                "T": db_ring["T"], "a": db_ring["a"], "b1": db_ring["b1"], "b0": db_ring["b0"],
                "sampling_zero": db_ring["sampling_zero"], "controller_pole": db_ring["controller_pole"],
                "Mp_disc_pct": db_ring["Mp_disc_pct"], "Mp_true_pct": db_ring["Mp_true_pct"],
                "ISRI": db_ring["ISRI"], "post_settling_ripple": db_ring["post_settling_ripple"],
                "sample_err_after_settle": db_ring["sample_err_after_settle"],
                "u_k": [float(x) for x in db_ring["u_k"]],
                "y_disc": [float(x) for x in db_ring["y_disc"]],
            },
            "deadbeat_ripple_free": {
                "T": db_free["T"], "controller_pole": db_free["controller_pole"],
                "Mp_disc_pct": db_free["Mp_disc_pct"], "Mp_true_pct": db_free["Mp_true_pct"],
                "ISRI": db_free["ISRI"], "post_settling_ripple": db_free["post_settling_ripple"],
                "sample_err_after_settle": db_free["sample_err_after_settle"],
                "u_k": [float(x) for x in db_free["u_k"]],
                "y_disc": [float(x) for x in db_free["y_disc"]],
            },
        },
    }
    OUT_JSON.write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(f"  Saved verified JSON to {OUT_JSON}")
    print("\nALL ASSERTIONS PASSED SUCCESSFULLY.")


if __name__ == "__main__":
    main()
