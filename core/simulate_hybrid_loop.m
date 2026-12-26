function sim = simulate_hybrid_loop(G1, G2, H, T, t_end, configId, inputType, N_sub)
%SIMULATE_HYBRID_LOOP Exact continuous-time hybrid simulation via expm().
%
%   Solves the TRUE continuous-time output y(t) between sampling instants
%   for all 5 discrete closed-loop sampler configurations — including
%   Configurations 3 and 4 which possess NO isolated pulse transfer
%   function Y(z)/R(z).
%
%   Method:
%       Constructs the exact augmented continuous-time state-space matrix M
%       for state vector xi = [x1; x2; xH; r; r_dot; u_a; u_b], computes
%       Phi = expm(M * dt) ONCE (dt = T / N_sub), and propagates xi across
%       each sample interval [kT, (k+1)T) while updating ZOH registers at
%       every sampling instant t = kT.
%
%   Accuracy:
%       Exact to machine precision (~1e-13) — zero ODE discretization drift!
%
%   Inputs:
%       G1, G2, H - Strictly proper continuous-time transfer functions (D=0)
%       T         - Sampling period [s]
%       t_end     - Total simulation time [s]
%       configId  - Integer in {1, 2, 3, 4, 5}
%       inputType - 'step' or 'ramp'
%       N_sub     - Sub-steps per sampling period (default: 100)
%
%   Outputs:
%       sim - Struct containing t_fine, y_cont, r_cont, b_cont, e_cont,
%             u_zoh, u_zoh_aux, t_k, y_disc, r_disc, e_disc, u_k, metadata.

if nargin < 7 || isempty(inputType)
    inputType = 'step';
end
if nargin < 8 || isempty(N_sub)
    N_sub = 100;
end

inputType = lower(strtrim(inputType));
validateattributes(configId, {'numeric'}, {'scalar', 'integer', '>=', 1, '<=', 5});
validateattributes(T, {'numeric'}, {'scalar', 'positive'});
validateattributes(N_sub, {'numeric'}, {'scalar', 'integer', '>=', 10});

% Convert each block to strictly proper state space (A, B, C, D)
sys1 = ss(G1);
sys2 = ss(G2);
sysH = ss(H);

if abs(sys1.D) > 1e-12 || abs(sys2.D) > 1e-12 || abs(sysH.D) > 1e-12
    error('simulate_hybrid_loop:NonProperSystem', ...
        'All continuous blocks G1, G2, H must be strictly proper (D == 0).');
end

A1 = sys1.A; B1 = sys1.B; C1 = sys1.C;
A2 = sys2.A; B2 = sys2.B; C2 = sys2.C;
AH = sysH.A; BH = sysH.B; CH = sysH.C;

n1 = size(A1, 1);
n2 = size(A2, 1);
nH = size(AH, 1);

% Partition indices of augmented state xi = [x1; x2; xH; r; r_dot; u_a; u_b]
i1  = 1:n1;
i2  = (n1 + 1):(n1 + n2);
iH  = (n1 + n2 + 1):(n1 + n2 + nH);
ir  = n1 + n2 + nH + 1;
ird = ir + 1;
iua = ir + 2;
iub = ir + 3;
ntot = iub;

M = zeros(ntot, ntot);
M(ir, ird) = 1.0;  % dr/dt = r_dot, d(r_dot)/dt = 0

switch configId
    case 1  % Error-Sampled: u_a = ZOH(r - b)
        M(i1, i1)  = A1;       M(i1, iua) = B1;
        M(i2, i2)  = A2;       M(i2, i1)  = B2 * C1;
        M(iH, iH)  = AH;       M(iH, i2)  = BH * C2;

    case 2  % Dual Synchronized: u_a = ZOH(r - b), u_b = ZOH(y)
        M(i1, i1)  = A1;       M(i1, iua) = B1;
        M(i2, i2)  = A2;       M(i2, i1)  = B2 * C1;
        M(iH, iH)  = AH;       M(iH, iub) = BH;

    case 3  % Feedback-Sampled Only: u_b = ZOH(y), forward path continuous
        M(i1, i1)  = A1;       M(i1, ir)  = B1;       M(i1, iH) = -B1 * CH;
        M(i2, i2)  = A2;       M(i2, i1)  = B2 * C1;
        M(iH, iH)  = AH;       M(iH, iub) = BH;

    case 4  % Inter-Stage Only: u_a = ZOH(y1), error & feedback continuous
        M(i1, i1)  = A1;       M(i1, ir)  = B1;       M(i1, iH) = -B1 * CH;
        M(i2, i2)  = A2;       M(i2, iua) = B2;
        M(iH, iH)  = AH;       M(iH, i2)  = BH * C2;

    case 5  % Cascaded: u_a = ZOH(r - b), u_b = ZOH(y1)
        M(i1, i1)  = A1;       M(i1, iua) = B1;
        M(i2, i2)  = A2;       M(i2, iub) = B2;
        M(iH, iH)  = AH;       M(iH, i2)  = BH * C2;
end

dt = T / N_sub;
Phi = expm(M * dt);

N_intervals = round(t_end / T);
N_samples = N_intervals + 1;
N_fine = N_intervals * N_sub + 1;

t_fine    = linspace(0, N_intervals * T, N_fine).';
y_cont    = zeros(N_fine, 1);
r_cont    = zeros(N_fine, 1);
b_cont    = zeros(N_fine, 1);
e_cont    = zeros(N_fine, 1);
u_zoh     = zeros(N_fine, 1);
u_zoh_aux = zeros(N_fine, 1);

t_k    = (0:N_intervals).' * T;
y_disc = zeros(N_samples, 1);
r_disc = zeros(N_samples, 1);
e_disc = zeros(N_samples, 1);
u_k    = zeros(N_samples, 1);

xi = zeros(ntot, 1);
switch inputType
    case 'step'
        xi(ir)  = 1.0;
        xi(ird) = 0.0;
    case 'ramp'
        xi(ir)  = 0.0;
        xi(ird) = 1.0;
    otherwise
        error('simulate_hybrid_loop:UnknownInput', ...
            'inputType must be ''step'' or ''ramp'', got ''%s''.', inputType);
end

idx = 1;
for k = 1:N_intervals
    % Sample & Hold update at t = (k-1)*T
    xi = update_samplers(xi, configId, C1, C2, CH, i1, i2, iH, ir, iua, iub);

    y_now = C2 * xi(i2);
    b_now = CH * xi(iH);
    r_now = xi(ir);
    [u_main, u_aux] = read_actuations(xi, configId, CH, iH, ir, iua, iub);

    y_disc(k) = y_now;
    r_disc(k) = r_now;
    e_disc(k) = r_now - y_now;
    u_k(k)    = u_main;

    y_cont(idx)    = y_now;
    r_cont(idx)    = r_now;
    b_cont(idx)    = b_now;
    e_cont(idx)    = r_now - y_now;
    u_zoh(idx)     = u_main;
    u_zoh_aux(idx) = u_aux;

    % Exact continuous propagation across [kT, (k+1)T)
    for m = 1:N_sub
        xi = Phi * xi;
        idx = idx + 1;
        y_now = C2 * xi(i2);
        b_now = CH * xi(iH);
        r_now = xi(ir);
        [u_main, u_aux] = read_actuations(xi, configId, CH, iH, ir, iua, iub);

        y_cont(idx)    = y_now;
        r_cont(idx)    = r_now;
        b_cont(idx)    = b_now;
        e_cont(idx)    = r_now - y_now;
        u_zoh(idx)     = u_main;
        u_zoh_aux(idx) = u_aux;
    end
end

% Final sampling instant t = N_intervals * T
xi = update_samplers(xi, configId, C1, C2, CH, i1, i2, iH, ir, iua, iub);
y_disc(end) = C2 * xi(i2);
r_disc(end) = xi(ir);
e_disc(end) = xi(ir) - C2 * xi(i2);
u_k(end)    = read_actuations(xi, configId, CH, iH, ir, iua, iub);

sim = struct( ...
    't_fine', t_fine, 'y_cont', y_cont, 'r_cont', r_cont, ...
    'b_cont', b_cont, 'e_cont', e_cont, 'u_zoh', u_zoh, 'u_zoh_aux', u_zoh_aux, ...
    't_k', t_k, 'y_disc', y_disc, 'r_disc', r_disc, 'e_disc', e_disc, 'u_k', u_k, ...
    'configId', configId, 'inputType', inputType, 'T', T, 't_end', N_intervals * T, ...
    'N_sub', N_sub);

end

% -------------------------------------------------------------------------
function xi = update_samplers(xi, configId, C1, C2, CH, i1, i2, iH, ir, iua, iub)
y1 = C1 * xi(i1);
y2 = C2 * xi(i2);
b  = CH * xi(iH);
r  = xi(ir);
switch configId
    case 1
        xi(iua) = r - b;
    case 2
        xi(iua) = r - b;
        xi(iub) = y2;
    case 3
        xi(iub) = y2;
    case 4
        xi(iua) = y1;
    case 5
        xi(iua) = r - b;
        xi(iub) = y1;
end
end

% -------------------------------------------------------------------------
function [u_main, u_aux] = read_actuations(xi, configId, CH, iH, ir, iua, iub)
switch configId
    case 1
        u_main = xi(iua);
        u_aux  = 0;
    case 2
        u_main = xi(iua);
        u_aux  = xi(iub);
    case 3
        u_main = xi(ir) - CH * xi(iH);  % Continuous error entering G1
        u_aux  = xi(iub);               % ZOH feedback entering H
    case 4
        u_main = xi(iua);               % ZOH inter-stage signal entering G2
        u_aux  = 0;
    case 5
        u_main = xi(iua);               % ZOH error entering G1
        u_aux  = xi(iub);               % ZOH inter-stage signal entering G2
end
end
