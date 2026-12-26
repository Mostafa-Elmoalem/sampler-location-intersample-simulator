classdef SamplerSimulatorApp < handle
%SAMPLERSIMULATORAPP Interactive MATLAB UI for Digital Control Project #5.
%
%   Sampler Location & Inter-Sample Behavior Simulator
%   Works in MATLAB R2019b+ without binary .mlapp compatibility issues.
%
%   Launch:
%       app = SamplerSimulatorApp();
%
%   Features:
%     - Live sliders for Loop Gain K and Sampling Period T
%     - Dropdown for Unit Step / Unit Ramp reference inputs
%     - Checkboxes to toggle any subset of the 5 Configurations
%     - Real-time stability badges (Unit Circle status)
%     - 4 tabs:
%         1. 5-Config Overlay (y(t) + y[k] + ZOH u(t) staircase)
%         2. The Illusion Plot (Mode 1 Aliasing & Mode 2 Deadbeat Ringing)
%         3. Z-Plane & Stability Boundaries (T_max & K_max)
%         4. Metrics & First-5-Samples Analytical Proof

    properties (Access = public)
        UIFigure        matlab.ui.Figure
        TabGroup        matlab.ui.container.TabGroup

        % Controls
        KSlider         matlab.ui.control.Slider
        KLabel          matlab.ui.control.Label
        TSlider         matlab.ui.control.Slider
        TLabel          matlab.ui.control.Label
        InputDropdown   matlab.ui.control.DropDown
        CfgCheckboxes   matlab.ui.control.CheckBox
        StatusBadges    matlab.ui.control.Label
        IllusionDrop    matlab.ui.control.DropDown

        % Axes
        AxOverlayTop    matlab.ui.control.UIAxes
        AxOverlayBot    matlab.ui.control.UIAxes
        AxIllus1        matlab.ui.control.UIAxes
        AxIllus2        matlab.ui.control.UIAxes
        AxIllusBot1     matlab.ui.control.UIAxes
        AxIllusBot2     matlab.ui.control.UIAxes
        AxZPlane        matlab.ui.control.UIAxes
        AxRhoT          matlab.ui.control.UIAxes
        AxKMax          matlab.ui.control.UIAxes

        % Tables
        MetricsTable    matlab.ui.control.Table
        SamplesTable    matlab.ui.control.Table
    end

    properties (Access = private)
        BaseCfg
        Style
    end

    methods (Access = public)
        function app = SamplerSimulatorApp()
            % Ensure project folders are on MATLAB path
            thisDir = fileparts(mfilename('fullpath'));
            rootDir = fileparts(thisDir);
            addpath(fullfile(rootDir, 'config'), fullfile(rootDir, 'core'), ...
                fullfile(rootDir, 'plotting'), fullfile(rootDir, 'app'));

            app.BaseCfg = default_plants('type1_benchmark');
            app.Style = apply_pub_style();

            buildUI(app);
            updateSimulation(app);
            updateIllusionTab(app);
        end
    end

    methods (Access = private)
        function buildUI(app)
            app.UIFigure = uifigure('Name', ...
                'Project #5: Sampler Location & Inter-Sample Behavior Simulator', ...
                'Position', [70, 50, 1280, 740], 'Color', 'w');

            mainGrid = uigridlayout(app.UIFigure, [1, 2]);
            mainGrid.ColumnWidth = {265, '1x'};

            % ---------------- Left Control Panel ----------------
            ctrlPanel = uipanel(mainGrid, 'Title', 'Simulation Controls', ...
                'FontWeight', 'bold', 'BackgroundColor', [0.97, 0.98, 0.99]);
            cg = uigridlayout(ctrlPanel, [16, 1]);
            cg.RowHeight = {20, 42, 20, 42, 22, 28, 22, 118, 22, 86, 22, 28, 34, 34, '1x', 54};
            cg.Padding = [12, 10, 12, 10];
            cg.RowSpacing = 5;

            app.KLabel = uilabel(cg, 'Text', sprintf('Loop Gain K = %.2f', app.BaseCfg.K), 'FontWeight', 'bold');
            app.KSlider = uislider(cg, 'Limits', [0.2, 3.5], 'Value', app.BaseCfg.K, ...
                'MajorTicks', [0.2, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5], ...
                'ValueChangedFcn', @(~,~) app.updateSimulation());

            app.TLabel = uilabel(cg, 'Text', sprintf('Sampling Period T = %.2f s', app.BaseCfg.T), 'FontWeight', 'bold');
            app.TSlider = uislider(cg, 'Limits', [0.1, 2.0], 'Value', app.BaseCfg.T, ...
                'MajorTicks', [0.1, 0.5, 1.0, 1.5, 2.0], ...
                'ValueChangedFcn', @(~,~) app.updateSimulation());

            uilabel(cg, 'Text', 'Reference Input', 'FontWeight', 'bold');
            app.InputDropdown = uidropdown(cg, ...
                'Items', {'Unit Step r(t) = 1', 'Unit Ramp r(t) = t'}, ...
                'ItemsData', {'step', 'ramp'}, 'Value', 'step', ...
                'ValueChangedFcn', @(~,~) app.updateSimulation());

            uilabel(cg, 'Text', 'Configurations to Overlay', 'FontWeight', 'bold');
            chkPanel = uigridlayout(cg, [5, 1]);
            chkPanel.Padding = [0, 0, 0, 0];
            chkPanel.RowSpacing = 2;
            app.CfgCheckboxes = gobjects(1, 5);
            for cid = 1:5
                app.CfgCheckboxes(cid) = uicheckbox(chkPanel, ...
                    'Text', app.Style.shortLabels{cid}, 'Value', true, ...
                    'FontColor', app.Style.colors(cid, :) * 0.82, ...
                    'ValueChangedFcn', @(~,~) app.updateSimulation());
            end

            uilabel(cg, 'Text', 'Live Stability Status', 'FontWeight', 'bold');
            badgePanel = uigridlayout(cg, [3, 1]);
            badgePanel.Padding = [2, 2, 2, 2];
            badgePanel.RowSpacing = 3;
            app.StatusBadges = gobjects(1, 3);
            badgeLabels = {'C1 / C3 / C4:', 'C2 (Dual):', 'C5 (Cascaded):'};
            for b = 1:3
                app.StatusBadges(b) = uilabel(badgePanel, 'Text', badgeLabels{b}, ...
                    'FontWeight', 'bold', 'BackgroundColor', [0.9 0.96 0.9], ...
                    'HorizontalAlignment', 'center');
            end

            uilabel(cg, 'Text', 'Illusion Plot Mode', 'FontWeight', 'bold');
            app.IllusionDrop = uidropdown(cg, ...
                'Items', {'Mode 1: Stroboscopic Aliasing', 'Mode 2: Deadbeat Ringing'}, ...
                'ItemsData', {'aliasing', 'ringing'}, 'Value', 'aliasing', ...
                'ValueChangedFcn', @(~,~) app.updateIllusionTab());

            uibutton(cg, 'Text', 'Reset Defaults (K=1, T=0.5s)', ...
                'ButtonPushedFcn', @(~,~) app.resetDefaults());
            uibutton(cg, 'Text', 'Export Current Tab (PNG)', ...
                'ButtonPushedFcn', @(~,~) app.exportCurrentTab());

            uilabel(cg, 'Text', '');
            uilabel(cg, 'Text', sprintf('Plant: G1=K/s, G2=1/(s+1)\nSensor: H(s)=2/(s+2)  [H(0)=1]\nExact expm() Hybrid Engine'), ...
                'FontSize', 9.5, 'FontColor', [0.35 0.35 0.4]);

            % ---------------- Right Tab Group ----------------
            app.TabGroup = uitabgroup(mainGrid);

            % Tab 1: 5-Config Overlay
            tab1 = uitab(app.TabGroup, 'Title', '5-Config Overlay');
            g1 = uigridlayout(tab1, [2, 1]);
            g1.RowHeight = {'1.55x', '1x'};
            app.AxOverlayTop = uiaxes(g1);
            app.AxOverlayBot = uiaxes(g1);

            % Tab 2: The Illusion Plot
            tab2 = uitab(app.TabGroup, 'Title', 'The Illusion Plot');
            g2 = uigridlayout(tab2, [2, 2]);
            g2.RowHeight = {'1.5x', '1x'};
            app.AxIllus1    = uiaxes(g2);
            app.AxIllus2    = uiaxes(g2);
            app.AxIllusBot1 = uiaxes(g2);
            app.AxIllusBot2 = uiaxes(g2);

            % Tab 3: Z-Plane & Stability
            tab3 = uitab(app.TabGroup, 'Title', 'Z-Plane & Stability');
            g3 = uigridlayout(tab3, [1, 3]);
            app.AxZPlane = uiaxes(g3);
            app.AxRhoT   = uiaxes(g3);
            app.AxKMax   = uiaxes(g3);

            % Tab 4: Metrics & Analytical Proof
            tab4 = uitab(app.TabGroup, 'Title', 'Metrics & Analytical Proof');
            g4 = uigridlayout(tab4, [4, 1]);
            g4.RowHeight = {24, '1x', 24, '1x'};
            uilabel(g4, 'Text', 'Quantitative Metrics — Discrete Samples vs. True Continuous Output', ...
                'FontWeight', 'bold', 'FontSize', 12);
            app.MetricsTable = uitable(g4, 'ColumnName', ...
                {'Config', 'Has Y/R?', 'max|z|', 'Stable', 'Mp_disc (%)', 'Mp_true (%)', ...
                 'Hidden dMp (%)', 'ISRI', 'e_ss', 'Max Ana Err'});
            uilabel(g4, 'Text', 'First-5-Samples Proof (k = 0..4): Exact Z-Transform Long Division vs. Hybrid expm() Engine', ...
                'FontWeight', 'bold', 'FontSize', 12);
            app.SamplesTable = uitable(g4, 'ColumnName', ...
                {'Config', 'Source', 'k = 0', 'k = 1', 'k = 2', 'k = 3', 'k = 4'});
        end

        function updateSimulation(app)
            K = app.KSlider.Value;
            T = app.TSlider.Value;
            inputType = app.InputDropdown.Value;
            t_end = app.BaseCfg.t_end;
            N_sub = 80;
            N_samples = round(t_end / T) + 1;

            app.KLabel.Text = sprintf('Loop Gain K = %.2f', K);
            app.TLabel.Text = sprintf('Sampling Period T = %.2f s', T);

            G1 = K * app.BaseCfg.G1_unit;
            G2 = app.BaseCfg.G2;
            H  = app.BaseCfg.H;

            models = get_discrete_models(G1, G2, H, T, inputType, N_samples);
            sims = cell(1, 5);
            metrics = cell(1, 5);
            for cid = 1:5
                sims{cid} = simulate_hybrid_loop(G1, G2, H, T, t_end, cid, inputType, N_sub);
                metrics{cid} = compute_metrics(sims{cid}, models.cfg(cid));
            end

            % Update live stability badges
            grpMap = [1, 2, 5];
            grpNames = {'C1/C3/C4', 'C2 Dual', 'C5 Cascaded'};
            for b = 1:3
                m = models.cfg(grpMap(b));
                if m.is_stable
                    app.StatusBadges(b).Text = sprintf('%s: STABLE (|z|=%.3f)', grpNames{b}, m.spectral_radius);
                    app.StatusBadges(b).BackgroundColor = [0.82, 0.95, 0.84];
                    app.StatusBadges(b).FontColor = [0.06, 0.35, 0.12];
                else
                    app.StatusBadges(b).Text = sprintf('%s: UNSTABLE (|z|=%.3f)', grpNames{b}, m.spectral_radius);
                    app.StatusBadges(b).BackgroundColor = [0.99, 0.84, 0.84];
                    app.StatusBadges(b).FontColor = [0.55, 0.05, 0.05];
                end
            end

            % Update Tab 1: Overlay
            cla(app.AxOverlayTop); cla(app.AxOverlayBot);
            hold(app.AxOverlayTop, 'on'); grid(app.AxOverlayTop, 'on');
            hold(app.AxOverlayBot, 'on'); grid(app.AxOverlayBot, 'on');

            if strcmp(inputType, 'step')
                yline(app.AxOverlayTop, 1.0, '--', 'Color', [0.35 0.35 0.35], 'DisplayName', 'Unit Step');
            else
                plot(app.AxOverlayTop, sims{1}.t_fine, sims{1}.r_cont, '--', 'Color', [0.25 0.25 0.25], 'DisplayName', 'Unit Ramp');
            end

            for cid = 1:5
                if ~app.CfgCheckboxes(cid).Value, continue; end
                s = sims{cid};
                c = app.Style.colors(cid, :);
                plot(app.AxOverlayTop, s.t_fine, s.y_cont, app.Style.lineStyles{cid}, ...
                    'Color', c, 'LineWidth', 1.9, 'DisplayName', app.Style.shortLabels{cid});
                scatter(app.AxOverlayTop, s.t_k, s.y_disc, 26, c, app.Style.markers{cid}, 'filled', ...
                    'MarkerEdgeColor', 'w', 'HandleVisibility', 'off');
                if strcmp(inputType, 'step')
                    stairs(app.AxOverlayBot, s.t_k, s.u_k, app.Style.lineStyles{cid}, ...
                        'Color', c, 'LineWidth', 1.6, 'DisplayName', app.Style.shortLabels{cid});
                else
                    plot(app.AxOverlayBot, s.t_fine, s.e_cont, app.Style.lineStyles{cid}, ...
                        'Color', c, 'LineWidth', 1.6, 'DisplayName', app.Style.shortLabels{cid});
                end
            end
            title(app.AxOverlayTop, sprintf('Continuous y(t) Overlay on Discrete Samples y[k]  (K=%.2f, T=%.2f s)', K, T));
            ylabel(app.AxOverlayTop, 'Output y'); legend(app.AxOverlayTop, 'Location', 'best');
            xlabel(app.AxOverlayBot, 'Time t (s)');
            if strcmp(inputType, 'step')
                ylabel(app.AxOverlayBot, 'Actuation u(t)');
                title(app.AxOverlayBot, 'Forward-Path ZOH Staircases u(t) vs. Continuous Error (C3)');
            else
                ylabel(app.AxOverlayBot, 'Tracking Error e(t)');
                title(app.AxOverlayBot, 'Tracking Error e(t) = r(t) - y(t)');
            end
            xlim(app.AxOverlayTop, [0, t_end]); xlim(app.AxOverlayBot, [0, t_end]);

            % Update Tab 3: Z-Plane & Stability
            limits = compute_stability_limits(app.BaseCfg.G1_unit, G2, H, K, T);
            cla(app.AxZPlane); cla(app.AxRhoT); cla(app.AxKMax);
            hold(app.AxZPlane, 'on'); grid(app.AxZPlane, 'on');
            th = linspace(0, 2 * pi, 200);
            plot(app.AxZPlane, cos(th), sin(th), '--k', 'LineWidth', 1.2, 'DisplayName', '|z|=1');
            for cid = 1:5
                p = models.cfg(cid).poles;
                scatter(app.AxZPlane, real(p), imag(p), 70, app.Style.colors(cid, :), ...
                    app.Style.markers{cid}, 'filled', 'DisplayName', sprintf('C%d', cid));
            end
            axis(app.AxZPlane, 'equal'); xlim(app.AxZPlane, [-1.3, 1.3]); ylim(app.AxZPlane, [-1.3, 1.3]);
            xlabel(app.AxZPlane, 'Re(z)'); ylabel(app.AxZPlane, 'Im(z)');
            title(app.AxZPlane, 'Unit Circle Pole Map'); legend(app.AxZPlane, 'Location', 'southwest');

            hold(app.AxRhoT, 'on'); grid(app.AxRhoT, 'on');
            yline(app.AxRhoT, 1.0, '--k');
            plot(app.AxRhoT, limits.T_vec, limits.rho_134, '-',  'Color', app.Style.colors(1,:), 'LineWidth', 1.9, 'DisplayName', 'C1/C3/C4');
            plot(app.AxRhoT, limits.T_vec, limits.rho_2,   '--', 'Color', app.Style.colors(2,:), 'LineWidth', 1.9, 'DisplayName', 'C2 Dual');
            plot(app.AxRhoT, limits.T_vec, limits.rho_5,   '-.', 'Color', app.Style.colors(5,:), 'LineWidth', 1.9, 'DisplayName', 'C5 Cascaded');
            xline(app.AxRhoT, T, ':k');
            xlabel(app.AxRhoT, 'Sampling Period T (s)'); ylabel(app.AxRhoT, 'max |z_i|');
            title(app.AxRhoT, sprintf('Spectral Radius vs T (T_{max}=%.2f/%.2f/%.2f s)', ...
                limits.T_max.g134, limits.T_max.g2, limits.T_max.g5));
            legend(app.AxRhoT, 'Location', 'northwest');

            hold(app.AxKMax, 'on'); grid(app.AxKMax, 'on');
            plot(app.AxKMax, limits.T_kvec, limits.Kmax_134, '-',  'Color', app.Style.colors(1,:), 'LineWidth', 1.9, 'DisplayName', 'C1/C3/C4');
            plot(app.AxKMax, limits.T_kvec, limits.Kmax_2,   '--', 'Color', app.Style.colors(2,:), 'LineWidth', 1.9, 'DisplayName', 'C2 Dual');
            plot(app.AxKMax, limits.T_kvec, limits.Kmax_5,   '-.', 'Color', app.Style.colors(5,:), 'LineWidth', 1.9, 'DisplayName', 'C5 Cascaded');
            scatter(app.AxKMax, T, K, 70, 'k', 'p', 'filled', 'DisplayName', 'Current (T,K)');
            ylim(app.AxKMax, [0, 3.6]);
            xlabel(app.AxKMax, 'Sampling Period T (s)'); ylabel(app.AxKMax, 'K_{max}');
            title(app.AxKMax, 'Stability Boundary Map K_{max}(T)'); legend(app.AxKMax, 'Location', 'northeast');

            % Update Tab 4: Tables
            mData = cell(5, 10);
            sData = cell(10, 7);
            for cid = 1:5
                mt = metrics{cid};
                mData{cid, 1} = mt.short_name;
                mData{cid, 2} = ternary(mt.has_tf, 'Yes', 'No');
                mData{cid, 3} = sprintf('%.4f', mt.spectral_radius);
                mData{cid, 4} = ternary(mt.is_stable, 'STABLE', 'UNSTABLE');
                mData{cid, 5} = fmtNum(mt.Mp_disc_pct, '%.2f');
                mData{cid, 6} = fmtNum(mt.Mp_true_pct, '%.2f');
                mData{cid, 7} = fmtNum(mt.hidden_overshoot_pct, '%.2f');
                mData{cid, 8} = sprintf('%.4f', mt.ISRI);
                mData{cid, 9} = fmtNum(mt.ess, '%.4f');
                mData{cid, 10} = sprintf('%.2e', mt.max_analytical_err);

                rA = 2 * cid - 1;
                rH = 2 * cid;
                sData{rA, 1} = mt.short_name; sData{rA, 2} = 'Analytical Z';
                sData{rH, 1} = mt.short_name; sData{rH, 2} = 'Hybrid expm()';
                for k = 1:min(5, numel(mt.first5_analytical))
                    sData{rA, 2 + k} = sprintf('%.6f', mt.first5_analytical(k));
                    sData{rH, 2 + k} = sprintf('%.6f', mt.first5_hybrid(k));
                end
            end
            app.MetricsTable.Data = mData;
            app.SamplesTable.Data = sData;
        end

        function updateIllusionTab(app)
            mode = app.IllusionDrop.Value;
            res = simulate_hidden_oscillations(mode);
            cla(app.AxIllus1); cla(app.AxIllus2);
            cla(app.AxIllusBot1); cla(app.AxIllusBot2);
            hold(app.AxIllus1, 'on'); grid(app.AxIllus1, 'on');
            hold(app.AxIllus2, 'on'); grid(app.AxIllus2, 'on');
            hold(app.AxIllusBot1, 'on'); grid(app.AxIllusBot1, 'on');
            hold(app.AxIllusBot2, 'on'); grid(app.AxIllusBot2, 'on');

            if strcmp(mode, 'aliasing')
                yline(app.AxIllus1, res.y_ss, '--k');
                plot(app.AxIllus1, res.t_k, res.y_disc, '--', 'Color', [0.84 0.15 0.16], 'LineWidth', 1.4);
                stem(app.AxIllus1, res.t_k, res.y_disc, 'filled', 'Color', [0.84 0.15 0.16]);
                title(app.AxIllus1, sprintf('Computer View (M_{p,disc}=%.1f%%)', res.Mp_disc_pct));
                ylabel(app.AxIllus1, 'Output y');

                yline(app.AxIllus2, res.y_ss, '--k');
                plot(app.AxIllus2, res.t_fine, res.y_cont, '-', 'Color', [0.12 0.47 0.71], 'LineWidth', 2.0);
                scatter(app.AxIllus2, res.t_k, res.y_disc, 36, [0.84 0.15 0.16], 'filled');
                title(app.AxIllus2, sprintf('Physical Plant (M_{p,true}=%.1f%%, ISRI=%.3f)', res.Mp_true_pct, res.ISRI));

                stairs(app.AxIllusBot1, res.t_k, res.u_k, 'Color', [1.0 0.5 0.05], 'LineWidth', 1.8);
                title(app.AxIllusBot1, 'ZOH Control Effort u(t)');
                xlabel(app.AxIllusBot1, 'Time t (s)'); ylabel(app.AxIllusBot1, 'u(t)');
                stairs(app.AxIllusBot2, res.t_k, res.u_k, 'Color', [1.0 0.5 0.05], 'LineWidth', 1.8);
                title(app.AxIllusBot2, sprintf('Sampled at T = 2\\pi/\\omega_d = %.3f s', res.cfg.T));
                xlabel(app.AxIllusBot2, 'Time t (s)');
            else
                ring = res.ringing;
                free = res.ripple_free;
                yline(app.AxIllus1, 1.0, '--k');
                plot(app.AxIllus1, ring.t_fine, ring.y_cont, '-', 'Color', [0.84 0.15 0.16], 'LineWidth', 2.0);
                scatter(app.AxIllus1, ring.t_k, ring.y_disc, 38, [0.17 0.63 0.17], 'filled');
                title(app.AxIllus1, sprintf('1-Step Deadbeat Ringing (ISRI=%.3f)', ring.ISRI));
                ylabel(app.AxIllus1, 'Output y');

                yline(app.AxIllus2, 1.0, '--k');
                plot(app.AxIllus2, free.t_fine, free.y_cont, '-', 'Color', [0.12 0.47 0.71], 'LineWidth', 2.0);
                scatter(app.AxIllus2, free.t_k, free.y_disc, 38, [0.12 0.47 0.71], 'filled');
                title(app.AxIllus2, sprintf('2-Step Ripple-Free Fix (Ripple=%.1e)', free.post_settling_ripple));

                stairs(app.AxIllusBot1, ring.t_k, ring.u_k, 'Color', [0.84 0.15 0.16], 'LineWidth', 1.8);
                title(app.AxIllusBot1, sprintf('Ringing u[k] (pole=%.3f)', ring.controller_pole));
                xlabel(app.AxIllusBot1, 'Time t (s)'); ylabel(app.AxIllusBot1, 'u(t)');
                stairs(app.AxIllusBot2, free.t_k, free.u_k, 'Color', [0.12 0.47 0.71], 'LineWidth', 1.8);
                title(app.AxIllusBot2, 'Ripple-Free u[k] = 0 for k \geq 2');
                xlabel(app.AxIllusBot2, 'Time t (s)');
            end
        end

        function resetDefaults(app)
            app.KSlider.Value = app.BaseCfg.K;
            app.TSlider.Value = app.BaseCfg.T;
            app.InputDropdown.Value = 'step';
            for cid = 1:5
                app.CfgCheckboxes(cid).Value = true;
            end
            app.updateSimulation();
        end

        function exportCurrentTab(app)
            ts = datestr(now, 'yyyymmdd_HHMMSS');
            outFile = fullfile(pwd, sprintf('project5_view_%s.png', ts));
            exportgraphics(app.TabGroup.SelectedTab, outFile, 'Resolution', 180);
            uialert(app.UIFigure, sprintf('Exported view to:\n%s', outFile), 'Export Complete', 'Icon', 'success');
        end
    end
end

% -------------------------------------------------------------------------
function s = ternary(cond, a, b)
if cond, s = a; else, s = b; end
end

function s = fmtNum(val, fmt)
if isnan(val), s = '--'; else, s = sprintf(fmt, val); end
end
