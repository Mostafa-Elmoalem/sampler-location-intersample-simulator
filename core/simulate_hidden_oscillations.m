function res = simulate_hidden_oscillations(mode)
%SIMULATE_HIDDEN_OSCILLATIONS Exposes hidden inter-sample oscillations.
%
%   Modes:
%     'aliasing' - Mode 1: Stroboscopic aliasing on a lightly damped
%                  2nd-order plant sampled at T = 2*pi/omega_d.
%     'ringing'  - Mode 2: Sampling-zero cancellation 1-step deadbeat
%                  controller vs. 2-step ripple-free deadbeat controller.

if nargin < 1 || isempty(mode)
    mode = 'aliasing';
end

switch lower(strtrim(mode))
    case {'aliasing', 'mode1'}
        cfg = default_plants('aliasing_illusion');
        wn = cfg.wn; zeta = cfg.zeta; K = cfg.K; T = cfg.T;
        N_sub = cfg.N_sub;
        N_int = round(cfg.t_end / T);
        N_fine = N_int * N_sub + 1;

        M = [0, 1, 0, 0;
            -wn^2, -2*zeta*wn, 0, K*wn^2;
             0, 0, 0, 0;
             0, 0, 0, 0];
        Phi = expm(M * (T / N_sub));

        t_fine = linspace(0, N_int * T, N_fine).';
        y_cont = zeros(N_fine, 1);
        u_zoh  = zeros(N_fine, 1);
        t_k    = (0:N_int).' * T;
        y_disc = zeros(N_int + 1, 1);
        u_k    = zeros(N_int + 1, 1);

        xi = [0; 0; 1; 0];
        idx = 1;
        for k = 1:N_int
            xi(4) = xi(3) - xi(1);
            y_disc(k) = xi(1);
            u_k(k)    = xi(4);
            y_cont(idx) = xi(1);
            u_zoh(idx)  = xi(4);
            for m = 1:N_sub
                xi = Phi * xi;
                idx = idx + 1;
                y_cont(idx) = xi(1);
                u_zoh(idx)  = xi(4);
            end
        end
        xi(4) = xi(3) - xi(1);
        y_disc(end) = xi(1);
        u_k(end)    = xi(4);

        y_ss = K / (1 + K);
        y_lin = interp1(t_k, y_disc, t_fine, 'linear');

        res = struct( ...
            'mode', 'aliasing', 'cfg', cfg, 'y_ss', y_ss, ...
            't_fine', t_fine, 'y_cont', y_cont, 'u_zoh', u_zoh, ...
            't_k', t_k, 'y_disc', y_disc, 'u_k', u_k, ...
            'Mp_disc_pct', max(0, (max(y_disc) - y_ss) / y_ss * 100), ...
            'Mp_true_pct', max(0, (max(y_cont) - y_ss) / y_ss * 100), ...
            'ISRI', max(abs(y_cont - y_lin)));

    case {'ringing', 'deadbeat', 'mode2'}
        cfg = default_plants('deadbeat_ringing');
        ring = sim_deadbeat_internal(cfg, 'ringing');
        free = sim_deadbeat_internal(cfg, 'ripple_free');
        res = struct('mode', 'ringing', 'cfg', cfg, 'ringing', ring, 'ripple_free', free);

    otherwise
        error('simulate_hidden_oscillations:UnknownMode', ...
            'mode must be ''aliasing'' or ''ringing'', got ''%s''.', mode);
end

end

% -------------------------------------------------------------------------
function out = sim_deadbeat_internal(cfg, ctrlType)
T = cfg.T; a = cfg.a; b1 = cfg.b1; b0 = cfg.b0;
N_sub = cfg.N_sub;
N_int = round(cfg.t_end / T);
N_fine = N_int * N_sub + 1;

if strcmp(ctrlType, 'ringing')
    d_scale = b1;
    ctrl_pole = -b0 / b1;
    post_idx = N_sub + 1;
    settle_k = 2;
else
    d_scale = b1 + b0;
    ctrl_pole = -b0 / (b1 + b0);
    post_idx = 2 * N_sub + 1;
    settle_k = 3;
end

M = [0, 1, 0; 0, -1, 1; 0, 0, 0];
Phi = expm(M * (T / N_sub));

t_fine = linspace(0, N_int * T, N_fine).';
y_cont = zeros(N_fine, 1);
u_zoh  = zeros(N_fine, 1);
t_k    = (0:N_int).' * T;
y_disc = zeros(N_int + 1, 1);
u_k    = zeros(N_int + 1, 1);

xi = [0; 0; 0];
u_prev = 0; e_prev = 0;
idx = 1;
for k = 1:N_int
    y_curr = xi(1);
    e_curr = 1.0 - y_curr;
    u_curr = (-b0 * u_prev + e_curr - a * e_prev) / d_scale;
    u_prev = u_curr;
    e_prev = e_curr;
    xi(3)  = u_curr;

    y_disc(k)   = y_curr;
    u_k(k)      = u_curr;
    y_cont(idx) = y_curr;
    u_zoh(idx)  = u_curr;
    for m = 1:N_sub
        xi = Phi * xi;
        idx = idx + 1;
        y_cont(idx) = xi(1);
        u_zoh(idx)  = u_curr;
    end
end
y_curr = xi(1);
e_curr = 1.0 - y_curr;
u_k(end)    = (-b0 * u_prev + e_curr - a * e_prev) / d_scale;
y_disc(end) = y_curr;

y_lin = interp1(t_k, y_disc, t_fine, 'linear');
out = struct( ...
    'controller_type', ctrlType, 'controller_pole', ctrl_pole, ...
    't_fine', t_fine, 'y_cont', y_cont, 'u_zoh', u_zoh, ...
    't_k', t_k, 'y_disc', y_disc, 'u_k', u_k, ...
    'Mp_disc_pct', max(0, (max(y_disc) - 1.0) * 100), ...
    'Mp_true_pct', max(0, (max(y_cont) - 1.0) * 100), ...
    'ISRI', max(abs(y_cont - y_lin)), ...
    'post_settling_ripple', max(abs(y_cont(post_idx:end) - 1.0)), ...
    'sample_err_after_settle', max(abs(y_disc(settle_k:end) - 1.0)));
end
