function fig = plot_pz_and_sensitivity(models, limits, savePath)
%PLOT_PZ_AND_SENSITIVITY Unit Circle pole map, rho(T), and K_max(T) curves.

if nargin < 3, savePath = ''; end

st = apply_pub_style();
fig = figure('Color', 'w', 'Position', [80, 100, 1340, 440], ...
    'Name', 'Z-Plane Poles & Stability Boundaries');
tl = tiledlayout(fig, 1, 3, 'TileSpacing', 'compact', 'Padding', 'compact');

% (a) Z-plane Unit Circle
ax1 = nexttile(tl, 1); hold(ax1, 'on'); grid(ax1, 'on'); box(ax1, 'off');
theta = linspace(0, 2 * pi, 240);
plot(ax1, cos(theta), sin(theta), '--', 'Color', [0.2 0.2 0.2], 'LineWidth', 1.3, 'DisplayName', '|z| = 1');
yline(ax1, 0, '-', 'Color', [0.55 0.55 0.55], 'HandleVisibility', 'off');
xline(ax1, 0, '-', 'Color', [0.55 0.55 0.55], 'HandleVisibility', 'off');
for cid = 1:5
    p = models.cfg(cid).poles;
    sz = 95; if ismember(cid, [3, 4]), sz = 46; end
    scatter(ax1, real(p), imag(p), sz, st.colors(cid, :), st.markers{cid}, 'filled', ...
        'MarkerEdgeColor', 'w', 'LineWidth', 0.6, ...
        'DisplayName', sprintf('C%d (\\rho=%.3f)', cid, models.cfg(cid).spectral_radius));
end
axis(ax1, 'equal'); xlim(ax1, [-1.25, 1.25]); ylim(ax1, [-1.25, 1.25]);
xlabel(ax1, 'Real(z)'); ylabel(ax1, 'Imag(z)');
title(ax1, sprintf('(a) z-Plane Poles (K=%.2f, T=%.2f s)', limits.K_nom, limits.T_nom), 'FontWeight', 'bold');
legend(ax1, 'Location', 'southwest', 'FontSize', 7.5);

% (b) Spectral radius vs T
ax2 = nexttile(tl, 2); hold(ax2, 'on'); grid(ax2, 'on'); box(ax2, 'off');
yline(ax2, 1.0, '--', 'Color', [0.15 0.15 0.15], 'LineWidth', 1.2, 'DisplayName', 'Boundary |z|=1');
plot(ax2, limits.T_vec, limits.rho_134, '-',  'Color', st.colors(1, :), 'LineWidth', 2.0, ...
    'DisplayName', sprintf('C1/C3/C4 (T_{max}=%.3f s)', limits.T_max.g134));
plot(ax2, limits.T_vec, limits.rho_2,   '--', 'Color', st.colors(2, :), 'LineWidth', 2.0, ...
    'DisplayName', sprintf('C2 Dual (T_{max}=%.3f s)', limits.T_max.g2));
plot(ax2, limits.T_vec, limits.rho_5,   '-.', 'Color', st.colors(5, :), 'LineWidth', 2.0, ...
    'DisplayName', sprintf('C5 Cascaded (T_{max}=%.3f s)', limits.T_max.g5));
xline(ax2, limits.T_nom, ':', 'Color', [0.35 0.35 0.35], 'DisplayName', sprintf('Nominal T=%.2f s', limits.T_nom));
xlabel(ax2, 'Sampling Period T (s)'); ylabel(ax2, 'Spectral Radius max |z_i|');
title(ax2, sprintf('(b) Destabilizing Effect of T (K=%.2f)', limits.K_nom), 'FontWeight', 'bold');
ylim(ax2, [0.3, 1.5]); legend(ax2, 'Location', 'northwest', 'FontSize', 7.8);

% (c) K_max(T)
ax3 = nexttile(tl, 3); hold(ax3, 'on'); grid(ax3, 'on'); box(ax3, 'off');
plot(ax3, limits.T_kvec, limits.Kmax_134, '-',  'Color', st.colors(1, :), 'LineWidth', 2.0, ...
    'DisplayName', sprintf('C1/C3/C4 (K_{max}=%.2f)', limits.K_max.g134));
plot(ax3, limits.T_kvec, limits.Kmax_2,   '--', 'Color', st.colors(2, :), 'LineWidth', 2.0, ...
    'DisplayName', sprintf('C2 Dual (K_{max}=%.2f)', limits.K_max.g2));
plot(ax3, limits.T_kvec, limits.Kmax_5,   '-.', 'Color', st.colors(5, :), 'LineWidth', 2.0, ...
    'DisplayName', sprintf('C5 Cascaded (K_{max}=%.2f)', limits.K_max.g5));
scatter(ax3, limits.T_nom, limits.K_nom, 75, 'k', 'p', 'filled', ...
    'DisplayName', sprintf('Operating Point (%.2f, %.2f)', limits.T_nom, limits.K_nom));
xlabel(ax3, 'Sampling Period T (s)'); ylabel(ax3, 'Maximum Stable Gain K_{max}');
title(ax3, '(c) Stability Boundary Map: K_{max}(T)', 'FontWeight', 'bold');
ylim(ax3, [0, 3.6]); legend(ax3, 'Location', 'northeast', 'FontSize', 7.8);

title(tl, 'Stability Analysis: Sampler Placement Shrinks the Allowable (K, T) Envelope', 'FontWeight', 'bold');

if ~isempty(savePath)
    exportgraphics(fig, savePath, 'Resolution', 200);
end

end
