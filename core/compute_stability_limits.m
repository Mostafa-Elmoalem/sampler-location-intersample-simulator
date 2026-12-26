function limits = compute_stability_limits(G1_unit, G2, H, K_nom, T_nom)
%COMPUTE_STABILITY_LIMITS Exact T_max and K_max stability boundaries.
%
%   Computes the exact critical sampling period T_max (at K = K_nom) and
%   exact maximum stable gain K_max (at T = T_nom) via bisection on the
%   Unit Circle condition max |z_i| < 1 for the 3 distinct characteristic
%   equations shared by the 5 configurations:
%     - Group {1, 3, 4}: 1 + G_h H(z) = 0
%     - Config 2       : 1 + G_h(z) H_h(z) = 0
%     - Config 5       : 1 + G_{1h}(z) G_{2h}H(z) = 0

groups = {'134', '2', '5'};
T_max = struct();
K_max = struct();

for g = 1:numel(groups)
    grp = groups{g};
    T_max.(['g' grp]) = bisect_Tmax(G1_unit, G2, H, grp, K_nom, 0.02, 5.0);
    K_max.(['g' grp]) = bisect_Kmax(G1_unit, G2, H, grp, T_nom, 0.01, 80.0);
end

% Curves for plotting
T_vec = linspace(0.05, 2.1, 120);
rho_134 = zeros(size(T_vec));
rho_2   = zeros(size(T_vec));
rho_5   = zeros(size(T_vec));
for i = 1:numel(T_vec)
    rho_134(i) = eval_rho(G1_unit, G2, H, '134', K_nom, T_vec(i));
    rho_2(i)   = eval_rho(G1_unit, G2, H, '2',   K_nom, T_vec(i));
    rho_5(i)   = eval_rho(G1_unit, G2, H, '5',   K_nom, T_vec(i));
end

T_kvec = linspace(0.05, 2.1, 70);
Kmax_134 = zeros(size(T_kvec));
Kmax_2   = zeros(size(T_kvec));
Kmax_5   = zeros(size(T_kvec));
for i = 1:numel(T_kvec)
    Kmax_134(i) = bisect_Kmax(G1_unit, G2, H, '134', T_kvec(i), 0.01, 80.0);
    Kmax_2(i)   = bisect_Kmax(G1_unit, G2, H, '2',   T_kvec(i), 0.01, 80.0);
    Kmax_5(i)   = bisect_Kmax(G1_unit, G2, H, '5',   T_kvec(i), 0.01, 80.0);
end

limits = struct( ...
    'T_max', T_max, 'K_max', K_max, ...
    'T_vec', T_vec, 'rho_134', rho_134, 'rho_2', rho_2, 'rho_5', rho_5, ...
    'T_kvec', T_kvec, 'Kmax_134', Kmax_134, 'Kmax_2', Kmax_2, 'Kmax_5', Kmax_5, ...
    'K_nom', K_nom, 'T_nom', T_nom);

end

% -------------------------------------------------------------------------
function rho = eval_rho(G1_unit, G2, H, grp, K, T)
G1 = K * G1_unit;
Gp = minreal(G1 * G2);
switch grp
    case '134'
        L = c2d(Gp * H, T, 'zoh');
    case '2'
        L = c2d(Gp, T, 'zoh') * c2d(H, T, 'zoh');
    case '5'
        L = c2d(G1, T, 'zoh') * c2d(G2 * H, T, 'zoh');
end
[num, den] = tfdata(L, 'v');
n = max(numel(num), numel(den));
cp = [zeros(1, n - numel(den)), den(:).'] + [zeros(1, n - numel(num)), num(:).'];
idx = find(abs(cp) > 1e-13, 1, 'first');
p = roots(cp(idx:end));
rho = max(abs(p));
end

% -------------------------------------------------------------------------
function Tcrit = bisect_Tmax(G1_unit, G2, H, grp, K, T_lo, T_hi)
Ts = linspace(T_lo, T_hi, 250);
r_prev = eval_rho(G1_unit, G2, H, grp, K, Ts(1));
a = NaN; b = NaN;
for i = 2:numel(Ts)
    r_curr = eval_rho(G1_unit, G2, H, grp, K, Ts(i));
    if r_prev < 1.0 && r_curr >= 1.0
        a = Ts(i - 1);
        b = Ts(i);
        break;
    end
    r_prev = r_curr;
end
if isnan(a)
    Tcrit = Inf;
    return;
end
for iter = 1:50
    mid = 0.5 * (a + b);
    if eval_rho(G1_unit, G2, H, grp, K, mid) < 1.0
        a = mid;
    else
        b = mid;
    end
end
Tcrit = 0.5 * (a + b);
end

% -------------------------------------------------------------------------
function Kcrit = bisect_Kmax(G1_unit, G2, H, grp, T, K_lo, K_hi)
if eval_rho(G1_unit, G2, H, grp, K_lo, T) >= 1.0
    Kcrit = 0.0;
    return;
end
Ks = logspace(log10(K_lo), log10(K_hi), 180);
r_prev = eval_rho(G1_unit, G2, H, grp, Ks(1), T);
a = NaN; b = NaN;
for i = 2:numel(Ks)
    r_curr = eval_rho(G1_unit, G2, H, grp, Ks(i), T);
    if r_prev < 1.0 && r_curr >= 1.0
        a = Ks(i - 1);
        b = Ks(i);
        break;
    end
    r_prev = r_curr;
end
if isnan(a)
    Kcrit = Inf;
    return;
end
for iter = 1:50
    mid = 0.5 * (a + b);
    if eval_rho(G1_unit, G2, H, grp, mid, T) < 1.0
        a = mid;
    else
        b = mid;
    end
end
Kcrit = 0.5 * (a + b);
end
