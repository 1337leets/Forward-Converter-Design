%RUN_FORWARD_SPS Forward converter verification with Simscape Electrical
%   Specialized Power Systems (SPS). Three-winding Linear Transformer in SI
%   units (Np:Ns:Nm = 48:48:48, Lm = 6.91 mH referred to the primary),
%   ideal switch on the high side as in Fig. 1, reset winding with reversed
%   polarity and diode DM back to Vg+. Open loop, three operating points.

here = fileparts(mfilename('fullpath'));
cd(here);
fs = 100e3;  Lm = 6.91e-3;  Lo = 2.8e-3;  Co = 0.33e-6;  Ro = 120^2/330;
Tstop = 6e-3;  Tss = 1e-3;

mdl = 'forward_sps';
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);  load_system('sps_lib');
L = 'sps_lib/';
add = @(lib, name, pos) add_block([L lib], [mdl '/' name], 'Position', pos);

add('powergui', 'powergui', [20 20 90 60]);
set_param([mdl '/powergui'], 'SimulationMode', 'Discrete', 'SampleTime', '10e-9');
add('Sources/DC Voltage Source', 'Vg', [40 160 80 200]);
set_param([mdl '/Vg'], 'Amplitude', 'Vg');
add('Power Electronics/Ideal Switch', 'T', [160 60 200 100]);
set_param([mdl '/T'], 'Ron', '1e-3', 'Rs', '1e6', 'Cs', 'inf');   % resistive snubber (SPS needs one in series with L)
% PWM: gate = 1 while rem(t, T) < lam*T (works at any duty with the 10 ns fixed step)
add_block('simulink/Sources/Clock', [mdl '/Clock'], 'Position', [0 80 20 100]);
add_block('simulink/User-Defined Functions/Fcn', [mdl '/PWM'], 'Position', [60 80 100 110]);
set_param([mdl '/PWM'], 'Expr', 'rem(u(1) + 1e-12, 1/fs) < lam/fs - 5e-9');
add_line(mdl, 'Clock/1', 'PWM/1');
add('Power Grid Elements/Linear Transformer', 'TR', [300 140 360 240]);
set_param([mdl '/TR'], 'UNITS', 'SI', 'NominalPower', '[330 100e3]', ...
    'winding1', '[48 1e-3 0]', 'winding2', '[48 1e-3 0]', 'ThreeWindings', 'on', ...
    'winding3', '[48 1e-3 0]', 'RmLm', '[1e6 Lm]');
dpar = {'Ron', '1e-3', 'Lon', '0', 'Vf', '0', 'UseSnubber', '1', 'Rs', '1e6', 'Cs', 'inf'};
add('Power Electronics/Diode', 'DM', [420 300 460 330]);  set_param([mdl '/DM'], dpar{:});
add('Power Electronics/Diode', 'DT', [420 100 460 130]);  set_param([mdl '/DT'], dpar{:});
add('Power Electronics/Diode', 'D',  [500 170 530 210]);  set_param([mdl '/D'],  dpar{:});
add('Passives/Series RLC Branch', 'Lo', [560 100 600 130]);
set_param([mdl '/Lo'], 'BranchType', 'L', 'Inductance', 'Lo');
add('Passives/Series RLC Branch', 'Co', [680 170 710 210]);
set_param([mdl '/Co'], 'BranchType', 'C', 'Capacitance', 'Co');
add('Passives/Series RLC Branch', 'Ro', [760 170 790 210]);
set_param([mdl '/Ro'], 'BranchType', 'R', 'Resistance', 'Ro');
add('Sensors and Measurements/Current Measurement', 'iT_m',  [220 60 250 90]);
add('Sensors and Measurements/Current Measurement', 'iDM_m', [480 300 510 330]);
add('Sensors and Measurements/Current Measurement', 'iL_m',  [620 100 650 130]);
add('Sensors and Measurements/Voltage Measurement', 'vT_m',  [170 0 200 30]);
add('Sensors and Measurements/Voltage Measurement', 'vo_m',  [840 170 870 210]);
for gname = {'G1', 'G2', 'G3', 'G4'}
    add('Utilities/Ground', gname{1}, [0 0 20 20]);
end

ph = @(n) get_param([mdl '/' n], 'PortHandles');
Lc = @(n, k) subsref(ph(n), struct('type', {'.', '()'}, 'subs', {'LConn', {k}}));
Rc = @(n, k) subsref(ph(n), struct('type', {'.', '()'}, 'subs', {'RConn', {k}}));
con = @(a, b) add_line(mdl, a, b, 'autorouting', 'on');

% SPS DC Voltage Source: RConn1 is the + terminal, LConn1 the - terminal
% (checked with a test circuit: V(LConn1) - V(RConn1) = -Vdc).
% primary side: Vg+ -> iT_m -> T -> node X -> W1 dot ; W1 other -> ground
con(Lc('Vg', 1), Lc('G1', 1));               % Vg- to ground
con(Rc('Vg', 1), Lc('iT_m', 1));
con(Rc('iT_m', 1), Lc('T', 1));
con(Rc('T', 1), Lc('TR', 1));                % node X = W1 dotted terminal
con(Lc('TR', 2), Lc('G1', 1));
add_line(mdl, 'PWM/1', 'T/1');
% reset winding W3 with reversed polarity: dot -> ground, other -> DM -> Vg+
con(Rc('TR', 3), Lc('G2', 1));               % W3 dotted terminal to ground
con(Rc('TR', 4), Lc('DM', 1));               % W3 other terminal -> DM anode
con(Rc('DM', 1), Lc('iDM_m', 1));
con(Rc('iDM_m', 1), Rc('Vg', 1));            % DM cathode -> Vg+
% secondary W2: dot -> DT -> K ; K -> Lo -> iL_m -> O ; D from return to K
con(Rc('TR', 1), Lc('DT', 1));
con(Rc('DT', 1), Lc('Lo', 1));
con(Rc('DT', 1), Rc('D', 1));
con(Lc('D', 1), Rc('TR', 2));
con(Rc('TR', 2), Lc('G3', 1));               % reference of the isolated secondary
con(Rc('Lo', 1), Lc('iL_m', 1));
con(Rc('iL_m', 1), Lc('Co', 1));
con(Lc('Co', 1), Lc('Ro', 1));
con(Rc('Co', 1), Rc('TR', 2));
con(Rc('Ro', 1), Rc('TR', 2));
con(Lc('vo_m', 1), Lc('Co', 1));
con(Lc('vo_m', 2), Rc('TR', 2));
con(Lc('vT_m', 1), Lc('T', 1));              % switch voltage: Vg+ side minus node X
con(Lc('vT_m', 2), Rc('T', 1));

sig = {'iT_m', 'iT'; 'iDM_m', 'iDM'; 'iL_m', 'iL'; 'vT_m', 'vT'; 'vo_m', 'vo'};
for k = 1:size(sig, 1)
    tw = [mdl '/TW_' sig{k, 2}];
    add_block('simulink/Sinks/To Workspace', tw, 'Position', [900 40*k 960 40*k+20]);
    set_param(tw, 'VariableName', sig{k, 2}, 'SaveFormat', 'Timeseries');
    add_line(mdl, [sig{k, 1} '/1'], ['TW_' sig{k, 2} '/1'], 'autorouting', 'on');
end
set_param(mdl, 'SolverType', 'Fixed-step', 'Solver', 'FixedStepDiscrete', 'FixedStep', '10e-9', ...
    'StopTime', num2str(Tstop));
save_system(mdl, fullfile(here, [mdl '.slx']));

assignin('base', 'fs', fs);  assignin('base', 'Lm', Lm);  assignin('base', 'Lo', Lo);
assignin('base', 'Co', Co);  assignin('base', 'Ro', Ro);
cases = [285 120/285; 300 0.40; 315 120/315];
tags = {'Vgmin', 'Vgnom', 'Vgmax'};
res = struct([]);
for k = 1:3
    assignin('base', 'Vg', cases(k, 1));  assignin('base', 'lam', cases(k, 2));
    out = sim(mdl, 'ReturnWorkspaceOutputs', 'on');
    g = @(n) squeeze(out.get(n).Data);
    t = out.get('vo').Time;
    iT = g('iT'); iDM = g('iDM'); iL = g('iL'); vT = g('vT'); vo = g('vo');
    on = iT > 1e-3;
    iLm = iDM;  iLm(on) = iT(on) - iL(on);           % n = 1, Nm = Np
    w = t >= Tstop - Tss;
    T = 1/fs;  tEnd = (Tstop - Tss + T):T:(Tstop - 1e-9);
    res(k).Vg = cases(k, 1);  res(k).lam = cases(k, 2);
    res(k).Vo = mean(vo(w));  res(k).dVo = max(vo(w)) - min(vo(w));
    res(k).IL = mean(iL(w));  res(k).dIL = max(iL(w)) - min(iL(w));
    res(k).ILmpk = max(iLm(w));
    res(k).iDMend = max(abs(interp1(t, iDM, tEnd - 0.02*T)));
    res(k).VTmax = max(vT(w));
    fprintf(['SPS %-6s Vg=%3d lam=%.4f | Vo=%.2f dVo=%.3f | IL=%.3f dIL=%.4f | ' ...
        'ILm,pk=%.4f iDM(end)=%.2e | VT,max=%.1f\n'], tags{k}, res(k).Vg, res(k).lam, ...
        res(k).Vo, res(k).dVo, res(k).IL, res(k).dIL, res(k).ILmpk, res(k).iDMend, res(k).VTmax);
    w4 = t >= Tstop - 4/fs;
    writematrix([t(w4) - (Tstop - 4/fs), vT(w4), iLm(w4), iL(w4), vo(w4)], ...
        fullfile(here, ['sps_wave_' tags{k} '.csv']));
end
writetable(struct2table(res), fullfile(here, 'sps_results.csv'));
