function results = run_verification_tests()
%RUN_VERIFICATION_TESTS Automated mathematical verification suite for Project #5.

thisDir = fileparts(mfilename('fullpath'));
rootDir = fileparts(thisDir);
addpath(fullfile(rootDir, 'config'), fullfile(rootDir, 'core'));

cfg = default_plants('type1_benchmark');
K = cfg.K; T = cfg.T; t_end = cfg.t_end; N_sub = cfg.N_sub;
N_samples = round(t_end / T) + 1;

passed = 0; failed = 0;

fprintf('============================================================\n');
fprintf('  PROJECT #5 AUTOMATED VERIFICATION SUITE\n');
fprintf('============================================================\n');

% Test 1 & 2: Analytical Z-transform vs Hybrid expm() (< 1e-10)
mStep = get_discrete_models(cfg.G1, cfg.G2, cfg.H, T, 'step', N_samples);
mRamp = get_discrete_models(cfg.G1, cfg.G2, cfg.H, T, 'ramp', N_samples);
sStep = cell(1, 5);
sRamp = cell(1, 5);
for cid = 1:5
    sStep{cid} = simulate_hybrid_loop(cfg.G1, cfg.G2, cfg.H, T, t_end, cid, 'step', N_sub);
    sRamp{cid} = simulate_hybrid_loop(cfg.G1, cfg.G2, cfg.H, T, t_end, cid, 'ramp', N_sub);
    errS = max(abs(sStep{cid}.y_disc - mStep.cfg(cid).y_analytical));
    errR = max(abs(sRamp{cid}.y_disc - mRamp.cfg(cid).y_analytical));
    [passed, failed] = checkAssert(errS < 1e-10, sprintf('T1.C%d Step Z vs expm (err=%.2e)', cid, errS), passed, failed);
    [passed, failed] = checkAssert(errR < 1e-10, sprintf('T2.C%d Ramp Z vs expm (err=%.2e)', cid, errR), passed, failed);
end

% Test 3: Config 1 vs Config 3 theorem
d_step_samp = max(abs(sStep{1}.y_disc - sStep{3}.y_disc));
d_step_cont = max(abs(sStep{1}.y_cont - sStep{3}.y_cont));
d_ramp_samp = max(abs(sRamp{1}.y_disc - sRamp{3}.y_disc));
[passed, failed] = checkAssert(d_step_samp < 1e-10, sprintf('T3a C1 vs C3 Step identical at kT (diff=%.2e)', d_step_samp), passed, failed);
[passed, failed] = checkAssert(d_step_cont > 1e-2,  sprintf('T3b C1 vs C3 Step differ inter-sample (diff=%.4f)', d_step_cont), passed, failed);
[passed, failed] = checkAssert(d_ramp_samp > 1e-2,  sprintf('T3c C1 vs C3 Ramp differ at kT (diff=%.4f)', d_ramp_samp), passed, failed);

% Test 4: c2d trap GH(z) ~= G(z)*H(z)
[passed, failed] = checkAssert(mStep.blocks.trap_diff > 1e-3, ...
    sprintf('T4 c2d trap |GH(z) - G(z)H(z)| = %.4f > 1e-3', mStep.blocks.trap_diff), passed, failed);

% Test 5: Stability ordering
lim = compute_stability_limits(cfg.G1_unit, cfg.G2, cfg.H, K, T);
[passed, failed] = checkAssert(lim.T_max.g134 > lim.T_max.g2 && lim.T_max.g134 > lim.T_max.g5, ...
    sprintf('T5 T_max ordering: C134=%.3fs > C2=%.3fs & C5=%.3fs', lim.T_max.g134, lim.T_max.g2, lim.T_max.g5), passed, failed);

% Test 6: Hidden oscillation showcases
al = simulate_hidden_oscillations('aliasing');
db = simulate_hidden_oscillations('ringing');
[passed, failed] = checkAssert((al.Mp_true_pct - al.Mp_disc_pct) > 40.0, ...
    sprintf('T6a Aliasing hidden overshoot = %.1f%% > 40%%', al.Mp_true_pct - al.Mp_disc_pct), passed, failed);
[passed, failed] = checkAssert(db.ringing.sample_err_after_settle < 1e-10 && db.ringing.ISRI > 0.05, ...
    sprintf('T6b Deadbeat ringing sample_err=%.2e, ISRI=%.4f', db.ringing.sample_err_after_settle, db.ringing.ISRI), passed, failed);
[passed, failed] = checkAssert(db.ripple_free.post_settling_ripple < 1e-10, ...
    sprintf('T6c Ripple-free 2-step post-2T ripple=%.2e < 1e-10', db.ripple_free.post_settling_ripple), passed, failed);

fprintf('------------------------------------------------------------\n');
fprintf('  SUMMARY: %d PASSED, %d FAILED\n', passed, failed);
fprintf('============================================================\n');

results = struct('passed', passed, 'failed', failed);
if failed > 0
    error('run_verification_tests:Failure', '%d verification test(s) failed.', failed);
end
end

function [p, f] = checkAssert(cond, label, p, f)
if cond
    fprintf('  [PASS] %s\n', label);
    p = p + 1;
else
    fprintf('  [FAIL] %s\n', label);
    f = f + 1;
end
end
