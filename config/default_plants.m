function cfg = default_plants(scenarioName)
%DEFAULT_PLANTS Returns standardized continuous-time benchmark plants.
%
%   Digital Control — Project #5:
%   Sampler Location & Inter-Sample Behavior Simulator
%
%   Team:
%     - Mustafa El-Sayed El-Hassanein El-Moalem (403066)
%     - Abdullah Hassan Mohamed Salama          (403030)
%     - Islam Magdy Hosny Fotouh Khorshid       (403009)
%     - Youssef Hussein Morsi Khattab           (--)
%     - Abdullah Khaled Mosallam Mohamed Ali    (403031)
%
%   Usage:
%       cfg = default_plants()                    % Default Type-1 benchmark
%       cfg = default_plants('type1_benchmark')
%       cfg = default_plants('aliasing_illusion')
%       cfg = default_plants('deadbeat_ringing')
%
%   Outputs:
%       cfg - Struct containing continuous transfer functions, gain K,
%             sampling period T, simulation horizon t_end, sub-step count
%             N_sub, and descriptive metadata.

if nargin < 1 || isempty(scenarioName)
    scenarioName = 'type1_benchmark';
end

switch lower(strtrim(scenarioName))
    case {'type1_benchmark', 'default', 'benchmark'}
        cfg.K = 1.0;
        cfg.T = 0.5;
        cfg.t_end = 20.0;
        cfg.name = 'Type-1 Benchmark Plant with Dynamic Sensor';
        cfg.description = [ ...
            'G1(s) = K/s, G2(s) = 1/(s+1), H(s) = 2/(s+2) (H(0)=1). ' ...
            'Non-unity dynamic sensor guarantees G_h*H(z) ~= G_h(z)*H_h(z). ' ...
            'Type-1 forward path yields zero Step ess and finite Ramp ess.'];
        K = cfg.K;
        T = cfg.T;
        cfg.N_sub = 100;
        cfg.G1_unit = tf(1, [1, 0]);        % 1 / s
        cfg.G1 = tf(K, [1, 0]);             % K / s
        cfg.G2 = tf(1, [1, 1]);             % 1 / (s + 1)
        cfg.Gp = tf(K, [1, 1, 0]);          % K / (s(s + 1))
        cfg.H  = tf(2, [1, 2]);             % 2 / (s + 2), DC gain = 1

    case {'aliasing_illusion', 'aliasing', 'mode1'}
        wn = 2 * pi;
        zeta = 0.04;
        wd = wn * sqrt(1 - zeta^2);
        T = 2 * pi / wd;                    % Nearly one full oscillation period
        K = 0.8;
        cfg.name = 'Mode 1: Stroboscopic Aliasing (Underdamped Resonance)';
        cfg.description = [ ...
            'Lightly damped 2nd-order plant sampled at T = 2*pi/omega_d. ' ...
            'Samples alias near the same phase every cycle so y[k] looks ' ...
            'calm while continuous y(t) oscillates violently between samples.'];
        cfg.wn = wn;
        cfg.zeta = zeta;
        cfg.wd = wd;
        cfg.K = K;
        cfg.T = T;
        cfg.t_end = 10 * T;
        cfg.N_sub = 200;
        cfg.Gp = tf(K * wn^2, [1, 2 * zeta * wn, wn^2]);
        cfg.H  = tf(1, 1);

    case {'deadbeat_ringing', 'ringing', 'deadbeat', 'mode2'}
        T = 1.0;
        a = exp(-T);
        b1 = T - 1 + a;
        b0 = 1 - a - T * a;
        cfg.name = 'Mode 2: Sampling-Zero Cancellation Deadbeat Ringing';
        cfg.description = [ ...
            '1-step deadbeat cancels the ZOH sampling zero z0 = -b0/b1 (~ -0.718), ' ...
            'forcing y[k] = 1 identically for k >= 1 while u[k] rings violently. ' ...
            '2-step ripple-free deadbeat avoids canceling z0 and eliminates ripple.'];
        cfg.K = 1.0;
        cfg.T = T;
        cfg.a = a;
        cfg.b1 = b1;
        cfg.b0 = b0;
        cfg.sampling_zero = -b0 / b1;
        cfg.t_end = 8.0 * T;
        cfg.N_sub = 200;
        cfg.Gp = tf(1, [1, 1, 0]);
        cfg.H  = tf(1, 1);
        cfg.D_ring = tf([1, -a], [b1, b0], T);            % 1-step (ringing)
        cfg.D_free = tf([1, -a], [b1 + b0, b0], T);       % 2-step (ripple-free)

    otherwise
        error('default_plants:UnknownScenario', ...
            'Unknown scenario "%s". Choose type1_benchmark, aliasing_illusion, or deadbeat_ringing.', ...
            scenarioName);
end

end
