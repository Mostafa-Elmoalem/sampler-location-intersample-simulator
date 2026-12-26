%% main_runner.m
%  Digital Control — Project #5:
%  Sampler Location & Inter-Sample Behavior Simulator
%
%  One-click entry point:
%    1. Runs all 5 configurations on Unit Step and Unit Ramp
%    2. Prints Quantitative Comparison Tables (discrete vs. continuous)
%    3. Prints First-5-Samples Analytical Long Division vs. Hybrid Proof
%    4. Prints Stability Envelope Limits (T_max at K=2, K_max at T=0.5 s)
%    5. Executes both Hidden Inter-Sample Oscillation Showcases
%    6. Exports all publication figures to docs/figures/
%
%  To launch the interactive UI after running:
%      app = SamplerSimulatorApp();
%
%  To run the automated verification test suite:
%      run_verification_tests();

clear; clc; close all;

rootDir = fileparts(mfilename('fullpath'));
addpath(fullfile(rootDir, 'config'), fullfile(rootDir, 'core'), ...
        fullfile(rootDir, 'plotting'), fullfile(rootDir, 'app'), ...
        fullfile(rootDir, 'tests'), fullfile(rootDir, 'simulink_validation'));

figDir = fullfile(rootDir, 'docs', 'figures');
if ~exist(figDir, 'dir'), mkdir(figDir); end

cfg = default_plants('type1_benchmark');
N_samples = round(cfg.t_end / cfg.T) + 1;

fprintf('======================================================================\n');
fprintf('  DIGITAL CONTROL PROJECT #5\n');
fprintf('  Sampler Location & Inter-Sample Behavior Simulator\n');
fprintf('======================================================================\n');
fprintf('  Plant : G1(s) = K/s, G2(s) = 1/(s+1), H(s) = 2/(s+2)  [H(0) = 1]\n');
fprintf('  Params: K = %.2f, T = %.2f s, Horizon = %.1f s, Sub-steps = %d\n\n', ...
    cfg.K, cfg.T, cfg.t_end, cfg.N_sub);

%% 1. Compute Exact Z-Domain Models & Run Hybrid expm() Engine
mStep = get_discrete_models(cfg.G1, cfg.G2, cfg.H, cfg.T, 'step', N_samples);
mRamp = get_discrete_models(cfg.G1, cfg.G2, cfg.H, cfg.T, 'ramp', N_samples);

fprintf('[Check] c2d() Trap Verified: |GH(z) - G(z)*H(z)| at z=0.5+0.3j = %.6f\n\n', ...
    mStep.blocks.trap_diff);

sStep = cell(1, 5); sRamp = cell(1, 5);
kStep = cell(1, 5); kRamp = cell(1, 5);
for cid = 1:5
    sStep{cid} = simulate_hybrid_loop(cfg.G1, cfg.G2, cfg.H, cfg.T, cfg.t_end, cid, 'step', cfg.N_sub);
    sRamp{cid} = simulate_hybrid_loop(cfg.G1, cfg.G2, cfg.H, cfg.T, cfg.t_end, cid, 'ramp', cfg.N_sub);
    kStep{cid} = compute_metrics(sStep{cid}, mStep.cfg(cid));
    kRamp{cid} = compute_metrics(sRamp{cid}, mRamp.cfg(cid));
end

%% 2. Display Quantitative Comparison Tables
fprintf('--- UNIT STEP COMPARISON (K = %.2f, T = %.2f s) ---\n', cfg.K, cfg.T);
fprintf('%-17s | %-6s | %-7s | %-8s | %-8s | %-7s | %-8s | %-10s\n', ...
    'Config', 'HasTF', 'max|z|', 'Mp_disc', 'Mp_true', 'ISRI', 'e_ss', 'MaxAnaErr');
fprintf('%s\n', repmat('-', 1, 90));
for cid = 1:5
    m = kStep{cid};
    fprintf('%-17s | %-6s | %7.4f | %7.2f%% | %7.2f%% | %7.4f | %8.5f | %10.2e\n', ...
        m.short_name, ternaryStr(m.has_tf, 'Yes', 'No'), m.spectral_radius, ...
        m.Mp_disc_pct, m.Mp_true_pct, m.ISRI, m.ess, m.max_analytical_err);
end

fprintf('\n--- UNIT RAMP COMPARISON (K = %.2f, T = %.2f s) ---\n', cfg.K, cfg.T);
fprintf('%-17s | %-6s | %-7s | %-7s | %-8s | %-10s\n', ...
    'Config', 'HasTF', 'max|z|', 'ISRI', 'e_ss', 'MaxAnaErr');
fprintf('%s\n', repmat('-', 1, 70));
for cid = 1:5
    m = kRamp{cid};
    fprintf('%-17s | %-6s | %7.4f | %7.4f | %8.5f | %10.2e\n', ...
        m.short_name, ternaryStr(m.has_tf, 'Yes', 'No'), m.spectral_radius, ...
        m.ISRI, m.ess, m.max_analytical_err);
end

%% 3. First-5-Samples Analytical vs. Hybrid Proof (Unit Step)
fprintf('\n--- FIRST 5 SAMPLES PROOF (UNIT STEP, k = 0..4) ---\n');
for cid = 1:5
    m = kStep{cid};
    fprintf('%s:\n  Analytical: [%.6f, %.6f, %.6f, %.6f, %.6f]\n  Hybrid exp: [%.6f, %.6f, %.6f, %.6f, %.6f]\n', ...
        m.short_name, m.first5_analytical, m.first5_hybrid);
end

%% 4. Stability Limits
lim = compute_stability_limits(cfg.G1_unit, cfg.G2, cfg.H, cfg.K, cfg.T);
fprintf('\n--- EXACT STABILITY LIMITS ---\n');
fprintf('  Group {C1, C3, C4}: T_max(K=%.1f) = %.4f s | K_max(T=%.2f s) = %.4f\n', ...
    cfg.K, lim.T_max.g134, cfg.T, lim.K_max.g134);
fprintf('  Config 2 (Dual)   : T_max(K=%.1f) = %.4f s | K_max(T=%.2f s) = %.4f\n', ...
    cfg.K, lim.T_max.g2, cfg.T, lim.K_max.g2);
fprintf('  Config 5 (Casc.)  : T_max(K=%.1f) = %.4f s | K_max(T=%.2f s) = %.4f\n', ...
    cfg.K, lim.T_max.g5, cfg.T, lim.K_max.g5);

%% 5. Hidden Inter-Sample Oscillations
al = simulate_hidden_oscillations('aliasing');
db = simulate_hidden_oscillations('ringing');
fprintf('\n--- HIDDEN INTER-SAMPLE OSCILLATIONS ---\n');
fprintf('  Mode 1 (Aliasing)        : Mp_disc = %.2f%% vs. Mp_true = %.2f%% | ISRI = %.4f\n', ...
    al.Mp_disc_pct, al.Mp_true_pct, al.ISRI);
fprintf('  Mode 2 (1-Step Deadbeat) : Mp_disc = %.2e%% vs. Mp_true = %.2f%% | ISRI = %.4f\n', ...
    db.ringing.Mp_disc_pct, db.ringing.Mp_true_pct, db.ringing.ISRI);
fprintf('  Mode 2 (2-Step Fix)      : Post-2T Ripple = %.2e\n', ...
    db.ripple_free.post_settling_ripple);

%% 6. Generate Publication Figures
plot_overlay_comparison(sStep, 1:5, 'step', cfg.K, cfg.T, fullfile(figDir, 'fig1_step_5configs_overlay_matlab.png'));
plot_overlay_comparison(sRamp, 1:5, 'ramp', cfg.K, cfg.T, fullfile(figDir, 'fig2_ramp_5configs_overlay_matlab.png'));
plot_illusion_showcase(al, fullfile(figDir, 'fig4_illusion_aliasing_matlab.png'));
plot_illusion_showcase(db, fullfile(figDir, 'fig5_illusion_ringing_matlab.png'));
plot_pz_and_sensitivity(mStep, lim, fullfile(figDir, 'fig6_pz_and_stability_limits_matlab.png'));

fprintf('\nDone! Launch interactive UI with:  app = SamplerSimulatorApp();\n');
fprintf('Run unit tests with:               run_verification_tests();\n');
fprintf('Build & verify Simulink with:      build_and_verify_simulink();\n');

function out = ternaryStr(cond, a, b)
if cond, out = a; else, out = b; end
end
