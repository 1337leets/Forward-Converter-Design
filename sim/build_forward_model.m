function mdl = build_forward_model(folder)
%BUILD_FORWARD_MODEL Simscape model of the single-switch forward converter.
%   Transformer = equivalent circuit of Bodur Fig. 5.3c: magnetizing
%   inductance Lm on the primary, ideal Np:Ns transformer for the power
%   secondary and an ideal Np:Nm transformer (reversed dots) for the reset
%   winding with diode DM back to the source. Leakage is neglected.
%   Parameters are read from the base workspace: Vg, lam, fs, n, nres, Lm,
%   Lo, Co, Ro.

mdl = 'forward_converter';
if bdIsLoaded(mdl), close_system(mdl, 0); end
new_system(mdl);
load_system('fl_lib');

ee  = 'fl_lib/Electrical/Electrical Elements/';
src = 'fl_lib/Electrical/Electrical Sources/';
sen = 'fl_lib/Electrical/Electrical Sensors/';
ut  = 'nesl_utility/';

blk = @(lib, name, pos) add_block(lib, [mdl '/' name], 'Position', pos);

% --- sources, reference, solver ---------------------------------------
blk([src 'DC Voltage Source'], 'Vg',   [40 150 80 190]);
set_param([mdl '/Vg'], 'v0', 'Vg');
blk([ee 'Electrical Reference'], 'GND', [40 330 80 360]);
blk([ee 'Electrical Reference'], 'GND2', [560 330 600 360]);   % isolated secondary
blk([ut 'Solver Configuration'], 'Solver', [-120 300 -60 340]);
set_param([mdl '/Solver'], 'UseLocalSolver', 'off');

% --- switch T and its PWM drive --------------------------------------
blk('simulink/Sources/Pulse Generator', 'PWM', [-160 40 -120 70]);
set_param([mdl '/PWM'], 'PulseType', 'Time based', 'Amplitude', '1', ...
    'Period', '1/fs', 'PulseWidth', 'lam*100', 'PhaseDelay', '0');
blk([ut 'Simulink-PS Converter'], 'S2PS', [-90 45 -70 65]);
blk([ee 'Switch'], 'T', [150 40 190 80]);
set_param([mdl '/T'], 'R_closed', '1e-3', 'G_open', '1e-9', 'Threshold', '0.5');

% --- magnetizing inductance and ideal transformers -------------------
blk([ee 'Inductor'], 'Lm', [240 150 270 210]);
set_param([mdl '/Lm'], 'l', 'Lm', 'r', '0');
blk([ee 'Ideal Transformer'], 'TRs', [320 150 370 210]);   % Np:Ns
set_param([mdl '/TRs'], 'n', 'n');
blk([ee 'Ideal Transformer'], 'TRm', [320 260 370 320]);   % Np:Nm (reset)
set_param([mdl '/TRm'], 'n', 'nres');

% --- diodes ----------------------------------------------------------
dpar = {'Ron', '1e-3', 'Goff', '1e-9', 'Vf', '1e-3'};
blk([ee 'Diode'], 'DM', [420 280 460 310]);
blk([ee 'Diode'], 'DT', [420 120 460 150]);
blk([ee 'Diode'], 'D',  [500 170 530 210]);
for b = {'DM', 'DT', 'D'}
    try
        set_param([mdl '/' b{1}], dpar{:});
    catch
        % parameter names differ between releases; defaults are close to ideal
    end
end

% --- output filter and load -----------------------------------------
blk([ee 'Inductor'],  'Lo', [560 110 600 140]);
set_param([mdl '/Lo'], 'l', 'Lo', 'r', '0');
blk([ee 'Capacitor'], 'Co', [660 170 690 210]);
set_param([mdl '/Co'], 'c', 'Co', 'r', '0');
blk([ee 'Resistor'],  'Ro', [740 170 770 210]);
set_param([mdl '/Ro'], 'R', 'Ro');

% --- sensors ---------------------------------------------------------
blk([sen 'Voltage Sensor'], 'Vo_s',  [820 170 850 210]);
blk([sen 'Current Sensor'], 'IL_s',  [620 110 650 140]);
blk([sen 'Current Sensor'], 'ILm_s', [240 230 270 260]);
blk([sen 'Voltage Sensor'], 'VT_s',  [150 100 180 130]);

ph = @(name) get_param([mdl '/' name], 'PortHandles');
L  = @(name, k) subsref(ph(name), struct('type', {'.', '()'}, 'subs', {'LConn', {k}}));
R  = @(name, k) subsref(ph(name), struct('type', {'.', '()'}, 'subs', {'RConn', {k}}));
con = @(a, b) add_line(mdl, a, b, 'autorouting', 'on');

% Port facts (R2025a): DC source L1=+, R1=-; Diode L1=anode, R1=cathode;
% Ideal Transformer L1/L2 = primary +/-, R1/R2 = secondary +/-.
% Sensors and the switch have one PS port among their right ports; it is
% found by trying to connect it to a PS-Simulink converter (PS ports only
% accept PS lines, so the attempt fails on an electrical port).

% --- PS outputs of sensors -> To Workspace -----------------------------
sig = {'Vo_s', 'vo'; 'IL_s', 'iL'; 'ILm_s', 'iLm'; 'VT_s', 'vT'};
minusPort = struct();
for k = 1:size(sig, 1)
    s = sig{k, 1}; v = sig{k, 2};
    pos = get_param([mdl '/' s], 'Position') + [0 60 0 60];
    blk([ut 'PS-Simulink Converter'], ['PS_' v], pos);
    blk('simulink/Sinks/To Workspace', ['TW_' v], pos + [60 0 100 0]);
    set_param([mdl '/TW_' v], 'VariableName', v, 'SaveFormat', 'Timeseries');
    hs = ph(s); rp = hs.RConn;
    [outp, other] = find_ps_port(mdl, rp, L(['PS_' v], 1));
    minusPort.(s) = other;
    add_line(mdl, ['PS_' v '/1'], ['TW_' v '/1']);
end

% --- PWM -> switch control ---------------------------------------------
add_line(mdl, 'PWM/1', 'S2PS/1');
hT = ph('T'); swAll = [hT.LConn, hT.RConn];
[ctrl, swElec] = find_ps_port(mdl, swAll, R('S2PS', 1));   %#ok<ASGLU>
assert(numel(swElec) == 2, 'switch should have two electrical ports');

% --- power circuit ------------------------------------------------------
con(R('Vg', 1), L('GND', 1));               % Vg- -> ground
con(R('Solver', 1), L('GND', 1));
con(L('Vg', 1), swElec(1));                 % switch between Vg+ and node X
con(swElec(2), L('Lm', 1));                 % node X
con(L('Lm', 1), L('TRs', 1));               % TRs primary + at X
con(L('TRs', 1), L('TRm', 2));              % TRm primary reversed (reset winding)
con(R('Lm', 1), L('ILm_s', 1));             % Lm current through sensor to ground
con(minusPort.ILm_s, L('GND', 1));
con(L('TRs', 2), L('GND', 1));
con(L('TRm', 1), L('GND', 1));
con(R('TRm', 1), L('DM', 1));               % reset winding -> DM anode
con(R('DM', 1), L('Vg', 1));                % DM cathode -> Vg+
con(R('TRm', 2), L('GND', 1));
con(R('TRs', 1), L('DT', 1));               % power secondary -> DT
con(R('DT', 1), L('Lo', 1));
con(R('DT', 1), R('D', 1));                 % freewheeling diode cathode
con(L('D', 1), R('TRs', 2));                % secondary return
con(R('TRs', 2), L('GND2', 1));             % reference for the isolated secondary
con(R('Lo', 1), L('IL_s', 1));
con(minusPort.IL_s, L('Co', 1));            % output node +
con(L('Co', 1), L('Ro', 1));
con(L('Co', 1), L('Vo_s', 1));
con(R('Co', 1), R('TRs', 2));
con(R('Ro', 1), R('TRs', 2));
con(minusPort.Vo_s, R('TRs', 2));
con(L('VT_s', 1), L('Vg', 1));              % switch voltage: Vg+ minus node X
con(minusPort.VT_s, L('Lm', 1));

set_param(mdl, 'Solver', 'ode23t', 'StopTime', 'Tstop', 'MaxStep', '20e-9', ...
    'RelTol', '1e-4', 'SimscapeLogType', 'none');
apply_layout(mdl);   % clean layout like Fig. 1 of the assignment, before the first save
save_system(mdl, fullfile(folder, [mdl '.slx']));
end

function apply_layout(mdl)
%APPLY_LAYOUT Place the blocks like Fig. 1 (same table as layout_models.m) and re-route the lines.
sscLayout = {
    'PWM',    [ 20  40  60  70], 'right'
    'S2PS',   [ 95  45 115  65], 'right'
    'VT_s',   [215  -40 255  -5], 'right'
    'T',      [200  60 250 100], 'right'
    'Vg',     [ 80 160 120 200], 'down'
    'Solver', [ 10 250  60 280], 'right'
    'GND',    [ 85 330 115 355], 'right'
    'Lm',     [320 150 350 200], 'down'
    'ILm_s',  [320 230 350 270], 'down'
    'TRs',    [400 120 460 200], 'right'
    'TRm',    [400 330 460 410], 'right'
    'DM',     [300 460 340 490], 'left'
    'DT',     [540 105 580 135], 'right'
    'D',      [640 160 670 210], 'up'
    'Lo',     [700 105 750 135], 'right'
    'IL_s',   [790 105 830 135], 'right'
    'Co',     [880 160 910 210], 'down'
    'Ro',     [960 160 990 210], 'down'
    'Vo_s',   [1040 160 1080 210], 'down'
    'GND2',   [960 290 990 315], 'right'
    'PS_vT',  [150 580 170 600], 'right'
    'TW_vT',  [190 575 250 605], 'right'
    'PS_iLm', [330 580 350 600], 'right'
    'TW_iLm', [370 575 430 605], 'right'
    'PS_iL',  [790 580 810 600], 'right'
    'TW_iL',  [830 575 890 605], 'right'
    'PS_vo',  [1040 580 1060 600], 'right'
    'TW_vo',  [1080 575 1140 605], 'right'
    };
for k = 1:size(sscLayout, 1)
    b = [mdl '/' sscLayout{k, 1}];
    set_param(b, 'Orientation', sscLayout{k, 3});
    set_param(b, 'Position', sscLayout{k, 2});
end
Simulink.BlockDiagram.routeLine(find_system(mdl, 'FindAll', 'on', 'Type', 'line'));
end

function [psPort, others] = find_ps_port(mdl, ports, target)
%FIND_PS_PORT Return the port in PORTS that accepts a PS line to TARGET.
psPort = [];
others = [];
for k = 1:numel(ports)
    if isempty(psPort)
        try
            add_line(mdl, ports(k), target);
            psPort = ports(k);
            continue
        catch
        end
    end
    others(end + 1) = ports(k); %#ok<AGROW>
end
assert(~isempty(psPort), 'no physical-signal port found');
end
