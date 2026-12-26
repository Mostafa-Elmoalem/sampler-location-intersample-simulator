function report = build_and_verify_simulink(K, T, t_end, inputType)
%BUILD_AND_VERIFY_SIMULINK Programmatically builds five_configs_verify.slx
%   and cross-validates all 5 discrete closed-loop configurations against
%   the exact hybrid expm() solver (simulate_hybrid_loop.m).
%
%   Requires Simulink license. If Simulink is unavailable, exits gracefully
%   with a clear diagnostic message.

if nargin < 1 || isempty(K), K = 1.0; end
if nargin < 2 || isempty(T), T = 0.5; end
if nargin < 3 || isempty(t_end), t_end = 20.0; end
if nargin < 4 || isempty(inputType), inputType = 'step'; end

thisDir = fileparts(mfilename('fullpath'));
rootDir = fileparts(thisDir);
addpath(fullfile(rootDir, 'config'), fullfile(rootDir, 'core'));

if ~license('test', 'Simulink') || isempty(which('new_system'))
    warning('build_and_verify_simulink:NoSimulink', ...
        'Simulink is not installed/licensed in this environment. Skipping .slx generation.');
    report = struct('ran', false, 'max_errors', NaN(1, 5));
    return;
end

modelName = 'five_configs_verify';
slxPath = fullfile(thisDir, [modelName, '.slx']);

if bdIsLoaded(modelName)
    close_system(modelName, 0);
end
new_system(modelName);
open_system(modelName);

dt = T / 100;
set_param(modelName, ...
    'SolverType', 'Fixed-step', ...
    'Solver', 'ode4', ...
    'FixedStep', num2str(dt, '%.12g'), ...
    'StopTime', num2str(t_end, '%.12g'));

% Build all 5 loops stacked vertically
yOffsets = (0:4) * 190;
for cid = 1:5
    y0 = 40 + yOffsets(cid);
    pfx = sprintf('%s/C%d_', modelName, cid);

    if strcmpi(inputType, 'step')
        add_block('simulink/Sources/Step', [pfx 'Ref'], ...
            'Time', '0', 'Before', '0', 'After', '1', ...
            'Position', [40, y0 + 25, 70, y0 + 55]);
    else
        add_block('simulink/Sources/Ramp', [pfx 'Ref'], ...
            'slope', '1', 'start', '0', 'InitialOutput', '0', ...
            'Position', [40, y0 + 25, 70, y0 + 55]);
    end

    add_block('simulink/Math Operations/Sum', [pfx 'Sum'], ...
        'Inputs', '+-', 'Position', [120, y0 + 28, 145, y0 + 53]);
    add_block('simulink/Continuous/Transfer Fcn', [pfx 'G1'], ...
        'Numerator', mat2str(K), 'Denominator', '[1 0]', ...
        'Position', [265, y0 + 20, 330, y0 + 60]);
    add_block('simulink/Continuous/Transfer Fcn', [pfx 'G2'], ...
        'Numerator', '[1]', 'Denominator', '[1 1]', ...
        'Position', [450, y0 + 20, 515, y0 + 60]);
    add_block('simulink/Continuous/Transfer Fcn', [pfx 'H'], ...
        'Numerator', '[2]', 'Denominator', '[1 2]', ...
        'Position', [265, y0 + 105, 330, y0 + 145]);
    add_block('simulink/Sinks/To Workspace', [pfx 'Out'], ...
        'VariableName', sprintf('y_slx_c%d', cid), 'SaveFormat', 'Array', ...
        'Position', [600, y0 + 25, 675, y0 + 55]);

    add_line(modelName, sprintf('C%d_Ref/1', cid), sprintf('C%d_Sum/1', cid));
    add_line(modelName, sprintf('C%d_G2/1', cid), sprintf('C%d_Out/1', cid));

    % Place ZOH samplers according to exact configuration topology
    switch cid
        case 1  % Error-Sampled
            add_block('simulink/Discrete/Zero-Order Hold', [pfx 'ZOH_E'], ...
                'SampleTime', num2str(T), 'Position', [185, y0 + 25, 220, y0 + 55]);
            add_line(modelName, sprintf('C%d_Sum/1', cid),   sprintf('C%d_ZOH_E/1', cid));
            add_line(modelName, sprintf('C%d_ZOH_E/1', cid), sprintf('C%d_G1/1', cid));
            add_line(modelName, sprintf('C%d_G1/1', cid),    sprintf('C%d_G2/1', cid));
            add_line(modelName, sprintf('C%d_G2/1', cid),    sprintf('C%d_H/1', cid));

        case 2  % Dual Synchronized
            add_block('simulink/Discrete/Zero-Order Hold', [pfx 'ZOH_E'], ...
                'SampleTime', num2str(T), 'Position', [185, y0 + 25, 220, y0 + 55]);
            add_block('simulink/Discrete/Zero-Order Hold', [pfx 'ZOH_H'], ...
                'SampleTime', num2str(T), 'Position', [390, y0 + 110, 425, y0 + 140]);
            add_line(modelName, sprintf('C%d_Sum/1', cid),   sprintf('C%d_ZOH_E/1', cid));
            add_line(modelName, sprintf('C%d_ZOH_E/1', cid), sprintf('C%d_G1/1', cid));
            add_line(modelName, sprintf('C%d_G1/1', cid),    sprintf('C%d_G2/1', cid));
            add_line(modelName, sprintf('C%d_G2/1', cid),    sprintf('C%d_ZOH_H/1', cid));
            add_line(modelName, sprintf('C%d_ZOH_H/1', cid), sprintf('C%d_H/1', cid));

        case 3  % Feedback-Sampled Only
            add_block('simulink/Discrete/Zero-Order Hold', [pfx 'ZOH_H'], ...
                'SampleTime', num2str(T), 'Position', [390, y0 + 110, 425, y0 + 140]);
            add_line(modelName, sprintf('C%d_Sum/1', cid),   sprintf('C%d_G1/1', cid));
            add_line(modelName, sprintf('C%d_G1/1', cid),    sprintf('C%d_G2/1', cid));
            add_line(modelName, sprintf('C%d_G2/1', cid),    sprintf('C%d_ZOH_H/1', cid));
            add_line(modelName, sprintf('C%d_ZOH_H/1', cid), sprintf('C%d_H/1', cid));

        case 4  % Inter-Stage Only
            add_block('simulink/Discrete/Zero-Order Hold', [pfx 'ZOH_I'], ...
                'SampleTime', num2str(T), 'Position', [375, y0 + 25, 410, y0 + 55]);
            add_line(modelName, sprintf('C%d_Sum/1', cid),   sprintf('C%d_G1/1', cid));
            add_line(modelName, sprintf('C%d_G1/1', cid),    sprintf('C%d_ZOH_I/1', cid));
            add_line(modelName, sprintf('C%d_ZOH_I/1', cid), sprintf('C%d_G2/1', cid));
            add_line(modelName, sprintf('C%d_G2/1', cid),    sprintf('C%d_H/1', cid));

        case 5  % Cascaded (Error + Inter-Stage)
            add_block('simulink/Discrete/Zero-Order Hold', [pfx 'ZOH_E'], ...
                'SampleTime', num2str(T), 'Position', [185, y0 + 25, 220, y0 + 55]);
            add_block('simulink/Discrete/Zero-Order Hold', [pfx 'ZOH_I'], ...
                'SampleTime', num2str(T), 'Position', [375, y0 + 25, 410, y0 + 55]);
            add_line(modelName, sprintf('C%d_Sum/1', cid),   sprintf('C%d_ZOH_E/1', cid));
            add_line(modelName, sprintf('C%d_ZOH_E/1', cid), sprintf('C%d_G1/1', cid));
            add_line(modelName, sprintf('C%d_G1/1', cid),    sprintf('C%d_ZOH_I/1', cid));
            add_line(modelName, sprintf('C%d_ZOH_I/1', cid), sprintf('C%d_G2/1', cid));
            add_line(modelName, sprintf('C%d_G2/1', cid),    sprintf('C%d_H/1', cid));
    end
    add_line(modelName, sprintf('C%d_H/1', cid), sprintf('C%d_Sum/2', cid));
end

save_system(modelName, slxPath);
simOut = sim(modelName, 'ReturnWorkspaceOutputs', 'on');
t_slx = simOut.tout;

cfg = default_plants('type1_benchmark');
G1 = K * cfg.G1_unit;
maxErr = zeros(1, 5);
fprintf('\n=== Simulink vs. Hybrid expm() Cross-Validation (%s, K=%.2f, T=%.2f s) ===\n', ...
    upper(inputType), K, T);
for cid = 1:5
    y_slx = simOut.get(sprintf('y_slx_c%d', cid));
    s_hyb = simulate_hybrid_loop(G1, cfg.G2, cfg.H, T, t_end, cid, inputType, 100);
    y_ref = interp1(s_hyb.t_fine, s_hyb.y_cont, t_slx, 'linear');
    maxErr(cid) = max(abs(y_slx(:) - y_ref(:)));
    fprintf('  Config %d: max |y_simulink(t) - y_expm(t)| = %.3e\n', cid, maxErr(cid));
end

report = struct('ran', true, 'slxPath', slxPath, 'max_errors', maxErr);
end
