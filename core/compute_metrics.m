function metrics = compute_metrics(sim, model)
%COMPUTE_METRICS Computes quantitative discrete vs. continuous performance metrics.
%
%   Exposes the gap between naive discrete-sample metrics and true
%   continuous-time plant behavior:
%     - Mp_disc_pct          : Sampled overshoot [%]
%     - Mp_true_pct          : True continuous overshoot [%]
%     - hidden_overshoot_pct : Mp_true - Mp_disc [%]
%     - ISRI                 : Inter-Sample Ripple Index = max |y(t) - y_lin(t)|
%     - ISRI_tail            : Late-window ISRI (last 25% of simulation)
%     - ess                  : Steady-state tracking error at t = t_end
%     - ts_2pct              : True continuous 2% settling time (step only)
%     - max_tracking_err     : max |r(t) - y(t)|
%     - spectral_radius      : max |z_i| of closed-loop poles
%     - is_stable            : True if max |z_i| < 1
%     - max_analytical_err   : max |y_hybrid[k] - y_analytical[k]|

y_cont = sim.y_cont;
r_cont = sim.r_cont;
t_fine = sim.t_fine;
y_disc = sim.y_disc;
t_k    = sim.t_k;

% Linear interpolation through discrete samples (what a naive computer plot draws)
y_lin = interp1(t_k, y_disc, t_fine, 'linear');
isri = max(abs(y_cont - y_lin));
tail_idx = max(1, floor(0.75 * numel(t_fine)));
isri_tail = max(abs(y_cont(tail_idx:end) - y_lin(tail_idx:end)));

% Analytical vs hybrid verification error
N_cmp = min(numel(y_disc), numel(model.y_analytical));
max_ana_err = max(abs(y_disc(1:N_cmp) - model.y_analytical(1:N_cmp)));

is_stable = model.is_stable;

if strcmpi(sim.inputType, 'step')
    mp_disc = max(0, (max(y_disc) - 1.0) * 100);
    mp_true = max(0, (max(y_cont) - 1.0) * 100);
    hidden_mp = mp_true - mp_disc;
    if is_stable
        ess = 1.0 - y_disc(end);
        outside = find(abs(y_cont - 1.0) > 0.02, 1, 'last');
        if isempty(outside)
            ts_2pct = 0.0;
        elseif outside < numel(t_fine)
            ts_2pct = t_fine(outside);
        else
            ts_2pct = NaN;
        end
    else
        ess = NaN;
        ts_2pct = NaN;
    end
else
    mp_disc = NaN;
    mp_true = NaN;
    hidden_mp = NaN;
    ts_2pct = NaN;
    if is_stable
        ess = r_cont(end) - y_cont(end);
    else
        ess = NaN;
    end
end

metrics = struct( ...
    'configId', sim.configId, ...
    'short_name', model.short_name, ...
    'has_tf', model.has_tf, ...
    'is_stable', is_stable, ...
    'spectral_radius', model.spectral_radius, ...
    'Mp_disc_pct', mp_disc, ...
    'Mp_true_pct', mp_true, ...
    'hidden_overshoot_pct', hidden_mp, ...
    'ISRI', isri, ...
    'ISRI_tail', isri_tail, ...
    'ess', ess, ...
    'ts_2pct', ts_2pct, ...
    'max_tracking_err', max(abs(r_cont - y_cont)), ...
    'max_analytical_err', max_ana_err, ...
    'first5_analytical', model.first5_samples(:).', ...
    'first5_hybrid', y_disc(1:min(5, numel(y_disc))).');

end
