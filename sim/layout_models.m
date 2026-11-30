%LAYOUT_MODELS Place the blocks of both models like Fig. 1 of the assignment
%   (source left, switch on top, transformer in the middle, reset winding
%   below, output filter right, logging blocks in a separate bottom row),
%   re-route all lines and export the diagrams as PNG.

here = fileparts(mfilename('fullpath'));
cd(here);

% name, [left top right bottom], orientation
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

sps = {
    'powergui', [ 10 -60  90 -20], 'right'
    'Clock',    [ 10  40  30  60], 'right'
    'PWM',      [ 60  35 110  65], 'right'
    'iT_m',     [160  60 200  90], 'right'
    'T',        [230  50 290 100], 'right'
    'vT_m',     [240 -40 280  -5], 'right'
    'Vg',       [ 80 160 120 210], 'up'
    'G1',       [ 85 330 115 355], 'right'
    'TR',       [400 100 470 260], 'right'
    'G2',       [560 300 590 325], 'right'
    'DM',       [520 400 560 440], 'left'
    'iDM_m',    [400 400 440 430], 'left'
    'DT',       [560 100 600 140], 'right'
    'D',        [660 160 700 210], 'up'
    'Lo',       [730 105 780 135], 'right'
    'iL_m',     [810 105 850 135], 'right'
    'Co',       [900 160 930 210], 'down'
    'Ro',       [980 160 1010 210], 'down'
    'vo_m',     [1060 160 1100 210], 'down'
    'G3',       [980 290 1010 315], 'right'
    'G4',       [1200 600 1220 620], 'right'
    'TW_iT',    [180 560 240 590], 'right'
    'TW_vT',    [300 560 360 590], 'right'
    'TW_iDM',   [420 560 480 590], 'right'
    'TW_iL',    [800 560 860 590], 'right'
    'TW_vo',    [1060 560 1120 590], 'right'
    };

place('forward_converter', sscLayout);
place('forward_sps', sps);

function place(mdl, P)
load_system(mdl);
for k = 1:size(P, 1)
    b = [mdl '/' P{k, 1}];
    if getSimulinkBlockHandle(b) == -1, continue, end
    set_param(b, 'Orientation', P{k, 3});
    set_param(b, 'Position', P{k, 2});
end
unused = find_system(mdl, 'SearchDepth', 1, 'Name', 'G4');   % unused ground in SPS model
if ~isempty(unused), delete_block(unused); end
lines = find_system(mdl, 'FindAll', 'on', 'Type', 'line');
Simulink.BlockDiagram.routeLine(lines);
% (saving is done separately; PreSaveFcn of Simscape blocks fails in this session)
print(['-s' mdl], '-dpng', '-r200', [mdl '_diagram.png']);
fprintf('%s: %d lines routed\n', mdl, numel(lines));
end
