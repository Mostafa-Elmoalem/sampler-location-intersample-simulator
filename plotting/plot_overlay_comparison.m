function fig = plot_overlay_comparison(sims, selectedIds, inputType, K, T, savePath)
%PLOT_OVERLAY_COMPARISON Overlay continuous y(t), discrete y[k], and ZOH u(t).

if nargin < 2 || isempty(selectedIds), selectedIds = 1:5; end
if nargin < 6, savePath = ''; end

st = apply_pub_style();
fig = figure('Color', 'w', 'Position', [100, 80, 1080, 640], 'Name', ...
    sprintf('5-Config %s Overlay (K=%.2f, T=%.2fs)', upper(inputType), K, T));

tl = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

% Top: Continuous output y(t) + discrete samples y[k]
ax1 = nexttile(tl, 1);
hold(ax1, 'on'); grid(ax1, 'on'); box(ax1, 'off');

if strcmpi(inputType, 'step')
    yline(ax1, 1.0, '--', 'Color', [0.3 0.3 0.3], 'LineWidth', 1.0, ...
        'DisplayName', 'Unit Step r(t) = 1');
    titleStr = sprintf('Unit Step Response — 5 Discrete Closed-Loop Configurations (K = %.2f, T = %.2f s)', K, T);
else
    plot(ax1, sims{1}.t_fine, sims{1}.r_cont, '--', 'Color', [0.2 0.2 0.2], ...
        'LineWidth', 1.2, 'DisplayName', 'Unit Ramp r(t) = t');
    titleStr = sprintf('Unit Ramp Response — 5 Discrete Closed-Loop Configurations (K = %.2f, T = %.2f s)', K, T);
end

for idx = 1:numel(selectedIds)
    cid = selectedIds(idx);
    s = sims{cid};
    c = st.colors(cid, :);
    plot(ax1, s.t_fine, s.y_cont, st.lineStyles{cid}, 'Color', c, ...
        'LineWidth', st.lineWidths(cid), 'DisplayName', st.labels{cid});
    scatter(ax1, s.t_k, s.y_disc, 30, c, st.markers{cid}, 'filled', ...
        'MarkerEdgeColor', 'w', 'LineWidth', 0.5, 'HandleVisibility', 'off');
end
ylabel(ax1, 'Output y(t) & Samples y[k]');
title(ax1, titleStr, 'FontWeight', 'bold');
legend(ax1, 'Location', 'best', 'NumColumns', 2);

% Bottom: ZOH control staircases (Step) or continuous tracking error (Ramp)
ax2 = nexttile(tl, 2);
hold(ax2, 'on'); grid(ax2, 'on'); box(ax2, 'off');

for idx = 1:numel(selectedIds)
    cid = selectedIds(idx);
    s = sims{cid};
    c = st.colors(cid, :);
    if strcmpi(inputType, 'step')
        stairs(ax2, s.t_k, s.u_k, st.lineStyles{cid}, 'Color', c, ...
            'LineWidth', 1.65, 'DisplayName', st.shortLabels{cid});
    else
        plot(ax2, s.t_fine, s.e_cont, st.lineStyles{cid}, 'Color', c, ...
            'LineWidth', 1.75, 'DisplayName', st.shortLabels{cid});
    end
end
yline(ax2, 0.0, '-', 'Color', [0.4 0.4 0.4], 'LineWidth', 0.7, 'HandleVisibility', 'off');
xlabel(ax2, 'Time t (s)');
if strcmpi(inputType, 'step')
    ylabel(ax2, 'Actuation / ZOH Signal u(t)');
    title(ax2, 'Forward-Path Actuation (ZOH Staircases for C1, C2, C4, C5 vs. Continuous Error for C3)', 'FontWeight', 'bold');
else
    ylabel(ax2, 'Tracking Error e(t) = r(t) - y(t)');
    yline(ax2, 1.0 / K, ':', 'Color', [0.35 0.35 0.35], 'LineWidth', 1.2, ...
        'DisplayName', sprintf('Continuous e_{ss} = 1/K = %.3f', 1.0 / K));
    title(ax2, 'Continuous Tracking Error — Config 3 Eliminates Reference Sampling Lag', 'FontWeight', 'bold');
end
legend(ax2, 'Location', 'best', 'NumColumns', 3);
linkaxes([ax1, ax2], 'x');
xlim(ax1, [0, sims{1}.t_fine(end)]);

if ~isempty(savePath)
    exportgraphics(fig, savePath, 'Resolution', 200);
end

end
