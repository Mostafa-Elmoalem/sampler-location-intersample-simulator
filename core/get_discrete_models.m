function models = get_discrete_models(G1, G2, H, T, inputType, N_samples)
%GET_DISCRETE_MODELS Computes exact Z-domain models for all 5 standard loops.
%
%   Digital Control — Project #5:
%   Sampler Location & Inter-Sample Behavior Simulator
%
%   CRITICAL RULE (Avoiding the MATLAB c2d() Trap):
%       Z{G(s)*H(s)} = GH(z)  ~=  G(z)*H(z)
%       Always multiply continuous-time blocks in the s-domain FIRST
%       (e.g., c2d(G*H, T, 'zoh')) whenever no sampler separates them.
%
%   Inputs:
%       G1        - Continuous TF (first forward-path block, strictly proper)
%       G2        - Continuous TF (second forward-path block, strictly proper)
%       H         - Continuous TF (dynamic feedback sensor, strictly proper)
%       T         - Sampling period [s]
%       inputType - 'step' or 'ramp'
%       N_samples - Number of discrete samples y[0..N_samples-1]
%
%   Outputs:
%       models - Struct with fields:
%                  .blocks   (G1_h, G2_h, G_h, H_h, GH_h, G2H_h, trap_diff)
%                  .cfg(1:5) (id, name, short_name, has_tf, T_z, Y_z,
%                             char_poly, poles, is_stable, spectral_radius,
%                             y_analytical, first5_samples, formula_str)

if nargin < 5 || isempty(inputType)
    inputType = 'step';
end
if nargin < 6 || isempty(N_samples)
    N_samples = 25;
end

inputType = lower(strtrim(inputType));
Gp = minreal(G1 * G2);
s  = tf('s');
z  = tf('z', T);

% Exact ZOH-equivalent discrete blocks
G1_h  = c2d(G1, T, 'zoh');
G2_h  = c2d(G2, T, 'zoh');
G_h   = c2d(Gp, T, 'zoh');
H_h   = c2d(H,  T, 'zoh');
GH_h  = c2d(Gp * H, T, 'zoh');     % G_h H(z)  = (1 - z^-1) Z{G_p(s)H(s)/s}
G2H_h = c2d(G2 * H, T, 'zoh');     % G_{2h}H(z)= (1 - z^-1) Z{G_2(s)H(s)/s}

% Demonstrate the c2d() trap: GH(z) ~= G(z)*H(z)
z_probe = 0.5 + 0.3i;
val_combined = evalfr(GH_h, z_probe);
val_separate = evalfr(G_h * H_h, z_probe);
trap_diff = abs(val_combined - val_separate);

models.blocks = struct( ...
    'G1_h', G1_h, 'G2_h', G2_h, 'G_h', G_h, 'H_h', H_h, ...
    'GH_h', GH_h, 'G2H_h', G2H_h, 'trap_diff', trap_diff);

% Input Z-transform R(z) and coupled input-plant transforms RG(z)
switch inputType
    case 'step'
        R_z = z / (z - 1);
        RGp_z = (z / (z - 1)) * G_h;
        RG1_z = (z / (z - 1)) * G1_h;
    case 'ramp'
        R_z = (T * z) / (z - 1)^2;
        % Z{G(s)/s^2} = (z/(z-1)) * Z{(1 - e^-sT)/s * G(s)/s} = (z/(z-1)) * c2d(G/s, T, 'zoh')
        RGp_z = (z / (z - 1)) * c2d(Gp / s, T, 'zoh');
        RG1_z = (z / (z - 1)) * c2d(G1 / s, T, 'zoh');
    otherwise
        error('get_discrete_models:UnknownInput', ...
            'inputType must be ''step'' or ''ramp'', got ''%s''.', inputType);
end

% Extract loop transfer function polynomials for exact closed-loop poles
[num_GH, den_GH]   = tfdata(GH_h, 'v');
[num_L2, den_L2]   = tfdata(G_h * H_h, 'v');
[num_L5, den_L5]   = tfdata(G1_h * G2H_h, 'v');

char_134 = poly_add_desc(den_GH, num_GH);
char_2   = poly_add_desc(den_L2, num_L2);
char_5   = poly_add_desc(den_L5, num_L5);

poles_134 = roots(char_134);
poles_2   = roots(char_2);
poles_5   = roots(char_5);

% --- Config 1: Error-Sampled (Standard Loop) ---
T1_z = minreal(G_h / (1 + GH_h));
Y1_z = T1_z * R_z;

% --- Config 2: Dual Synchronized (Error + Feedback) ---
T2_z = minreal(feedback(G_h, H_h));
Y2_z = T2_z * R_z;

% --- Config 3: Feedback-Sampled Only (NO isolated Y(z)/R(z)) ---
% Note: G_p H_h(z) == G_h H(z) because both represent a ZOH before H feeding G_p.
Y3_z = RGp_z / (1 + GH_h);

% --- Config 4: Inter-Stage Sampler Only (NO isolated Y(z)/R(z)) ---
% Note: G_1 G_{2h} H(z) == G_h H(z) for the same pulse-response invariance.
Y4_z = (G2_h * RG1_z) / (1 + GH_h);

% --- Config 5: Cascaded Samplers (Error + Inter-Stage) ---
T5_z = minreal((G1_h * G2_h) / (1 + G1_h * G2H_h));
Y5_z = T5_z * R_z;

names = { ...
    'Config 1: Error-Sampled (Standard Loop)', ...
    'Config 2: Dual Synchronized (Error + Feedback)', ...
    'Config 3: Feedback-Sampled Only', ...
    'Config 4: Inter-Stage Sampler Only', ...
    'Config 5: Cascaded (Error + Inter-Stage)'};

short_names = {'C1 (Error)', 'C2 (Dual)', 'C3 (FB-Only)', 'C4 (Inter-Stage)', 'C5 (Cascaded)'};
has_tf_list = [true, true, false, false, true];
T_list = {T1_z, T2_z, [], [], T5_z};
Y_list = {Y1_z, Y2_z, Y3_z, Y4_z, Y5_z};
char_list = {char_134, char_2, char_134, char_134, char_5};
pole_list = {poles_134, poles_2, poles_134, poles_134, poles_5};
formulas = { ...
    'Y(z) = [G_h(z) / (1 + G_hH(z))] R(z)', ...
    'Y(z) = [G_h(z) / (1 + G_h(z)H_h(z))] R(z)', ...
    'Y(z) = RG_p(z) / (1 + G_pH_h(z))   [No Y(z)/R(z)]', ...
    'Y(z) = [G_{2h}(z) RG_1(z)] / (1 + G_1G_{2h}H(z))   [No Y(z)/R(z)]', ...
    'Y(z) = [G_{1h}(z)G_{2h}(z) / (1 + G_{1h}(z)G_{2h}H(z))] R(z)'};

cfgArr = repmat(struct(), 1, 5);
for i = 1:5
    y_ana = long_division_z(Y_list{i}, N_samples);
    rho = max(abs(pole_list{i}));
    cfgArr(i).id = i;
    cfgArr(i).name = names{i};
    cfgArr(i).short_name = short_names{i};
    cfgArr(i).has_tf = has_tf_list(i);
    cfgArr(i).T_z = T_list{i};
    cfgArr(i).Y_z = Y_list{i};
    cfgArr(i).char_poly = char_list{i};
    cfgArr(i).poles = pole_list{i};
    cfgArr(i).spectral_radius = rho;
    cfgArr(i).is_stable = (rho < 1.0);
    cfgArr(i).y_analytical = y_ana;
    cfgArr(i).first5_samples = y_ana(1:min(5, N_samples));
    cfgArr(i).formula_str = formulas{i};
end

models.cfg = cfgArr;
models.T = T;
models.inputType = inputType;
models.N_samples = N_samples;

end

% -------------------------------------------------------------------------
function p = poly_add_desc(a, b)
% Add two descending-power polynomial vectors of possibly different lengths.
a = a(:).';
b = b(:).';
n = max(numel(a), numel(b));
ap = [zeros(1, n - numel(a)), a];
bp = [zeros(1, n - numel(b)), b];
p = ap + bp;
idx = find(abs(p) > 1e-13, 1, 'first');
if isempty(idx)
    p = 0;
else
    p = p(idx:end);
end
end

% -------------------------------------------------------------------------
function y = long_division_z(Y_z, N)
% Inverse Z-transform via exact power-series long division using filter().
% NOTE: Avoids MATLAB impulse(Y_z) 1/T scaling pitfall!
[num, den] = tfdata(Y_z, 'v');
num = num(:).';
den = den(:).';
m = max(numel(num), numel(den));
num = [zeros(1, m - numel(num)), num];
den = [zeros(1, m - numel(den)), den];
while numel(den) > 1 && abs(den(1)) < 1e-15
    den(1) = [];
    num(1) = [];
end
num = num / den(1);
den = den / den(1);
imp = [1, zeros(1, N - 1)];
y = filter(num, den, imp).';
end
