# Geometry figure sources

The reference files preserve the cross-section and numerical grid used to
document the model lineage. `amin_cross_section_monitoring_grid.jpg` is an
author-review redraw based on the original model DWG used for Task 2, rather
than an image reproduced from the earlier published paper. The older PNG
exports are retained for provenance. The earlier numerical framework is cited
in the manuscript's Methods text; the revised Figure 1 combines the redrawn
model view with a new four-scale comparison.

`generate_task4_geometry_scale_figure.m` removes the draft marker layer,
reconstructs the ten extraction locations from the Task 2 DWG, and crops the
review redraw to the engineering section and grid. It uses labeled magenta
diamonds, rather than the teal circles in Task 3, and adds a separate nested
common-axis comparison of the four modeled geometric scale factors. This
scale-focused composition is distinct from the full monitoring plate used for
Task 3. The outlines compare discrete configurations; they do not add
measurements or imply interpolation between scale factors.
