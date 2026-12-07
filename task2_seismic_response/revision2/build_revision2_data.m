function out = build_revision2_data(output_dir)
%BUILD_REVISION2_DATA Rebuild Task 2 inputs for independent reviewer runs.
% This writes only to output_dir; it does not replace production data.
addpath(fileparts(fileparts(mfilename('fullpath'))));
root = setup_task2();
cfg = task2_config(root);
if nargin < 1 || isempty(output_dir)
    output_dir = fullfile('E:', 'University', 'My Thesis', 'Flac model', ...
        'Data', 'Task2_Revision2_20261205');
end
if ~isfolder(output_dir), mkdir(output_dir); end
source_file = fullfile('E:', 'University', 'My Thesis', 'Flac model', ...
    'Data', 'Task2Data.mat');
pga_file = fullfile('E:', 'University', 'My Thesis', 'Flac model', ...
    'Data', 'IAAPGA20sec.mat');
assert(isfile(source_file) && isfile(pga_file), ...
    'The historical Task2Data.mat and IAAPGA20sec.mat are required.');
paths = struct('task2_data_file', source_file, 'pga_file', pga_file, ...
    'inputs_file', '');
out = struct();
out.dataset_file = fullfile(output_dir, 'task2_consolidated_dataset.mat');
out.failure_file = fullfile(output_dir, 'task2_failure_database.mat');
out.split_file = fullfile(output_dir, 'task2_realization_split.mat');
if ~isfile(out.dataset_file)
    src = load(source_file, 'Task2');
    [X,Y,preparation] = build_dataset_from_task2(src.Task2, paths, cfg);
    clear src;
    dataset = assemble_consolidated_dataset(X,Y,cfg);
    dataset.preparation = preparation;
    save(out.dataset_file, 'dataset', '-v7.3');
    clear dataset X Y;
end
if ~isfile(out.failure_file)
    saved = load(out.dataset_file, 'dataset');
    failure_data = build_failure_database(saved.dataset,cfg);
    save(out.failure_file, 'failure_data', '-v7.3');
    clear saved failure_data;
end
if ~isfile(out.split_file)
    split = create_realization_split(cfg);
    save(out.split_file, 'split');
end
fprintf('Revision 2 data ready in %s\n', output_dir);
end
