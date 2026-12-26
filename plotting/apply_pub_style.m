function style = apply_pub_style()
%APPLY_PUB_STYLE Shared color palette, line styles, and plot styling helper.

style.colors = [ ...
    0.122, 0.467, 0.706;   % Config 1: Deep Blue
    0.839, 0.153, 0.157;   % Config 2: Crimson Red
    0.173, 0.627, 0.173;   % Config 3: Emerald Green
    0.580, 0.404, 0.741;   % Config 4: Royal Purple
    1.000, 0.498, 0.055];  % Config 5: Vivid Orange

style.lineStyles = {'-', '--', '-.', ':', '-'};
style.lineWidths = [2.0, 1.9, 2.0, 2.1, 1.8];
style.markers    = {'o', 's', '^', 'd', 'v'};
style.labels     = { ...
    'Config 1: Error-Sampled', ...
    'Config 2: Dual Synchronized', ...
    'Config 3: Feedback-Sampled Only', ...
    'Config 4: Inter-Stage Only', ...
    'Config 5: Cascaded (Error + Inter-Stage)'};
style.shortLabels = {'C1 (Error)', 'C2 (Dual)', 'C3 (FB-Only)', 'C4 (Inter-Stage)', 'C5 (Cascaded)'};

end
