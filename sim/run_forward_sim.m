%RUN_FORWARD_SIM Simulink/Simscape verification of the forward converter design.
%   Builds the model, simulates the three operating points (Vg,min, Vg,
%   Vg,max) open loop with the calculated duty cycles and compares the
%   steady-state results with the hand calculations.

here = fileparts(mfilename('fullpath'));
cd(here);

% design values (Assignment Report, Table 2)
fs = 100e3;  n = 1;  nres = 1;
Lm = 6.91e-3;  Lo = 2.8e-3;  Co = 0.33e-6;  Ro = 120^2/330;
Tstop = 6e-3;                         % L-C filter settles within ~3 ms
Tss = 1e-3;                           % last 1 ms (100 periods) evaluated

assignin('base', 'fs', fs);  assignin('base', 'n', n);  assignin('base', 'nres', nres);
assignin('base', 'Lm', Lm);  assignin('base', 'Lo', Lo);  assignin('base', 'Co', Co);
assignin('base', 'Ro', Ro);  assignin('base', 'Tstop', Tstop);

mdl = build_forward_model(here);

cases = [285 120/285; 300 0.40; 315 120/315];
labels = {'Vg,min', 'Vg', 'Vg,max'};
res = struct([]);
for k = 1:3
    assignin('base', 'Vg', cases(k, 1));
    assignin('base', 'lam', cases(k, 2));
    out = sim(mdl, 'ReturnWorkspaceOutputs', 'on');
    [t, vo]  = ss(out.get('vo'),  Tstop - Tss);
    [~, iL]  = ss(out.get('iL'),  Tstop - Tss);
    [~, iLm] = ss(out.get('iLm'), Tstop - Tss);
    [~, vT]  = ss(out.get('vT'),  Tstop - Tss);
    % magnetizing current at the end of each period must be zero (reset)
    T = 1/fs;  tEnd = (Tstop - Tss + T):T:(Tstop - 1e-9);
    iLmEnd = interp1(t, iLm, tEnd - 0.02*T);
    res(k).label = labels{k};
    res(k).Vg = cases(k, 1);   res(k).lam = cases(k, 2);
    res(k).Vo = mean(vo);      res(k).dVo = max(vo) - min(vo);
    res(k).IL = mean(iL);      res(k).dIL = max(iL) - min(iL);
    res(k).ILmpk = max(iLm);   res(k).ILmEnd = max(abs(iLmEnd));
    res(k).VTmax = max(vT);
    fprintf(['%-7s Vg=%3d lam=%.4f | Vo=%.2f V dVo=%.3f V | IL=%.3f A dIL=%.4f A | ' ...
        'ILm,pk=%.4f A ILm(end of T)=%.2e A | VT,max=%.1f V\n'], res(k).label, res(k).Vg, ...
        res(k).lam, res(k).Vo, res(k).dVo, res(k).IL, res(k).dIL, res(k).ILmpk, ...
        res(k).ILmEnd, res(k).VTmax);

    % last 4 periods of the waveforms for the Simulink/PSIM comparison plots
    tags = {'Vgmin', 'Vgnom', 'Vgmax'};
    w4 = t >= Tstop - 4/fs;
    writematrix([t(w4) - (Tstop - 4/fs), vT(w4), iLm(w4), iL(w4), vo(w4)], ...
        fullfile(here, ['simulink_wave_' tags{k} '.csv']));

    if k == 3   % waveform figure for the worst ripple case (Vg,max)
        fig = figure('Visible', 'off', 'Position', [100 100 900 720]);
        theme(fig, 'light');
        tw = t >= Tstop - 4/fs;  tt = (t(tw) - t(find(tw, 1))) * 1e6;
        subplot(4, 1, 1); plot(tt, vT(tw), 'LineWidth', 1); grid on;
        ylabel('v_T (V)'); title(sprintf('Simulink: V_g = %d V, \\lambda = %.3f', cases(k, 1), cases(k, 2)));
        subplot(4, 1, 2); plot(tt, iLm(tw), 'LineWidth', 1); grid on; ylabel('i_{Lm} (A)');
        subplot(4, 1, 3); plot(tt, iL(tw), 'LineWidth', 1); grid on; ylabel('i_{Lo} (A)');
        subplot(4, 1, 4); plot(tt, vo(tw), 'LineWidth', 1); grid on; ylabel('v_o (V)');
        xlabel('t (\mus)');
        exportgraphics(fig, fullfile(here, 'simulink_waveforms.png'), 'Resolution', 200);
        close(fig);
    end
end
save(fullfile(here, 'simulink_results.mat'), 'res');
writetable(struct2table(res), fullfile(here, 'simulink_results.csv'));

function [t, x] = ss(ts, t0)
%SS Steady-state window of a timeseries.
t = ts.Time;  x = squeeze(ts.Data);
w = t >= t0;  t = t(w);  x = x(w);
end
