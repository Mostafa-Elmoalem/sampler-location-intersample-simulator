function fig = plot_illusion_showcase(res, savePath)
%PLOT_ILLUSION_SHOWCASE Renders side-by-side "The Illusion Plot" figures.

if nargin < 2, savePath = ''; end

if strcmpi(res.mode, 'aliasing')
    fig = figure('Color', 'w', 'Position', [80, 90, 1140, 620], ...
        'Name', 'The Illusion Plot — Mode 1: Stroboscopic Aliasing');
    tl = tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    % Left Top: Computer View
    ax1 = nexttile(tl, 1); hold(ax1, 'on'); grid(ax1, 'on'); box(ax1, 'off');
    yline(ax1, res.y_ss, '--', 'Color', [0.35 0.35 0.35], 'DisplayName', sprintf('y_{ss} = %.3f', res.y_ss));
    plot(ax1, res.t_k, res.y_disc, '--', 'Color', [0.84 0.15 0.16], 'LineWidth', 1.5, 'DisplayName', 'Linear Connect');
    stem(ax1, res.t_k, res.y_disc, 'filled', 'Color', [0.84 0.15 0.16], 'MarkerSize', 6, 'DisplayName', 'Samples y[k]');
    title(ax1, sprintf('What the Computer Sees (M_{p,disc} = %.1f%%)', res.Mp_disc_pct), 'FontWeight', 'bold');
    ylabel(ax1, 'Output y'); legend(ax1, 'Location', 'southeast'); ylim(ax1, [-0.08, 1.65]);

    % Right Top: Physical Plant View
    ax2 = nexttile(tl, 2); hold(ax2, 'on'); grid(ax2, 'on'); box(ax2, 'off');
    yline(ax2, res.y_ss, '--', 'Color', [0.35 0.35 0.35], 'DisplayName', sprintf('y_{ss} = %.3f', res.y_ss));
    plot(ax2, res.t_fine, res.y_cont, '-', 'Color', [0.12 0.47 0.71], 'LineWidth', 2.0, 'DisplayName', 'True Continuous y(t)');
    scatter(ax2, res.t_k, res.y_disc, 42, [0.84 0.15 0.16], 'filled', 'MarkerEdgeColor', 'w', 'DisplayName', 'Samples y[k]');
    title(ax2, sprintf('What the Plant Actually Does (M_{p,true} = %.1f%%, ISRI = %.3f)', res.Mp_true_pct, res.ISRI), 'FontWeight', 'bold');
    legend(ax2, 'Location', 'northeast'); ylim(ax2, [-0.08, 1.65]);

    % Bottom ZOH control
    for p = 3:4
        axb = nexttile(tl, p); hold(axb, 'on'); grid(axb, 'on'); box(axb, 'off');
        stairs(axb, res.t_k, res.u_k, '-', 'Color', [1.0 0.50 0.05], 'LineWidth', 1.9, 'DisplayName', 'ZOH u(t) = u[k]');
        yline(axb, 0, '-', 'Color', [0.4 0.4 0.4], 'HandleVisibility', 'off');
        xlabel(axb, 'Time t (s)'); xlim(axb, [0, res.t_k(end)]);
        if p == 3
            ylabel(axb, 'ZOH Control u(t)');
            title(axb, 'Sampled Error Entering ZOH', 'FontWeight', 'bold');
        else
            title(axb, sprintf('ZOH Held Across T = 2\\pi/\\omega_d = %.3f s', res.cfg.T), 'FontWeight', 'bold');
        end
    end
    title(tl, sprintf('The Illusion Plot — Mode 1: Stroboscopic Aliasing (\\zeta = %.2f, K = %.2f, T = %.4f s)', ...
        res.cfg.zeta, res.cfg.K, res.cfg.T), 'FontWeight', 'bold');

else
    ring = res.ringing;
    free = res.ripple_free;
    fig = figure('Color', 'w', 'Position', [60, 80, 1280, 620], ...
        'Name', 'The Illusion Plot — Mode 2: Deadbeat Ringing vs Ripple-Free Fix');
    tl = tiledlayout(fig, 2, 3, 'TileSpacing', 'compact', 'Padding', 'compact');

    % Top 1: Computer view
    ax1 = nexttile(tl, 1); hold(ax1, 'on'); grid(ax1, 'on'); box(ax1, 'off');
    yline(ax1, 1.0, '--', 'Color', [0.35 0.35 0.35]);
    plot(ax1, ring.t_k, ring.y_disc, '--', 'Color', [0.17 0.63 0.17], 'LineWidth', 1.6);
    stem(ax1, ring.t_k, ring.y_disc, 'filled', 'Color', [0.17 0.63 0.17], 'MarkerSize', 6);
    title(ax1, sprintf('1-Step Deadbeat: Computer View\n(M_{p,disc} = %.2f%%)', ring.Mp_disc_pct), 'FontWeight', 'bold');
    y_hi = max(ring.y_cont) + 0.08;
    ylabel(ax1, 'Output y'); ylim(ax1, [-0.08, y_hi]);

    % Top 2: Physical plant view
    ax2 = nexttile(tl, 2); hold(ax2, 'on'); grid(ax2, 'on'); box(ax2, 'off');
    yline(ax2, 1.0, '--', 'Color', [0.35 0.35 0.35]);
    plot(ax2, ring.t_fine, ring.y_cont, '-', 'Color', [0.84 0.15 0.16], 'LineWidth', 2.0);
    scatter(ax2, ring.t_k, ring.y_disc, 42, [0.17 0.63 0.17], 'filled', 'MarkerEdgeColor', 'w');
    title(ax2, sprintf('1-Step Deadbeat: Physical Plant\n(M_{p,true} = %.1f%%, ISRI = %.3f)', ring.Mp_true_pct, ring.ISRI), 'FontWeight', 'bold');
    ylim(ax2, [-0.08, y_hi]);

    % Top 3: Ripple-free fix
    ax3 = nexttile(tl, 3); hold(ax3, 'on'); grid(ax3, 'on'); box(ax3, 'off');
    yline(ax3, 1.0, '--', 'Color', [0.35 0.35 0.35]);
    plot(ax3, free.t_fine, free.y_cont, '-', 'Color', [0.12 0.47 0.71], 'LineWidth', 2.0);
    scatter(ax3, free.t_k, free.y_disc, 42, [0.12 0.47 0.71], 'filled', 'MarkerEdgeColor', 'w');
    title(ax3, sprintf('2-Step Ripple-Free Fix\n(Post-2T Ripple = %.1e)', free.post_settling_ripple), 'FontWeight', 'bold');
    ylim(ax3, [-0.08, y_hi]);

    % Bottom row: Control efforts
    u_lo = min([ring.u_k(:); free.u_k(:)]) - 0.3;
    u_hi = max([ring.u_k(:); free.u_k(:)]) + 0.35;
    for p = 1:3
        axu = nexttile(tl, p + 3); hold(axu, 'on'); grid(axu, 'on'); box(axu, 'off');
        if p <= 2
            stairs(axu, ring.t_k, ring.u_k, '-', 'Color', [0.84 0.15 0.16], 'LineWidth', 1.9);
            title(axu, sprintf('Ringing u[k] (pole z_0 = %.3f)', ring.controller_pole), 'FontWeight', 'bold');
        else
            stairs(axu, free.t_k, free.u_k, '-', 'Color', [0.12 0.47 0.71], 'LineWidth', 1.9);
            title(axu, 'Ripple-Free u[k] = 0 for k \geq 2', 'FontWeight', 'bold');
        end
        yline(axu, 0, '-', 'Color', [0.4 0.4 0.4]);
        xlabel(axu, 'Time t (s)'); xlim(axu, [0, ring.t_k(end)]); ylim(axu, [u_lo, u_hi]);
        if p == 1, ylabel(axu, 'Control Effort u(t)'); end
    end
    title(tl, 'The Illusion Plot — Mode 2: Deadbeat Ringing vs. 2-Step Ripple-Free Fix (G = 1/s(s+1), T = 1.0 s)', 'FontWeight', 'bold');
end

if ~isempty(savePath)
    exportgraphics(fig, savePath, 'Resolution', 200);
end

end
