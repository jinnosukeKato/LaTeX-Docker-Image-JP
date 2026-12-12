# The svg package (\includesvg) runs Inkscape during compilation, which needs
# unrestricted shell escape. It is off by default in the image; enable it only
# for manuscripts that use SVG figures.
push @extra_lualatex_options, '-shell-escape';
