function styleAxes(ax, heading, fontSize)
%STYLEAXES The app's look for an axes: palette colours, font sizes and a title on the left.
p = trussui.palette();
ax.Color = p.ground;
ax.XColor = p.soft;
ax.YColor = p.soft;
ax.FontSize = fontSize - 1;
ax.XLabel.FontSize = fontSize;
ax.YLabel.FontSize = fontSize;
title(ax, heading, 'Color', p.ink, 'FontSize', fontSize + 1, 'FontWeight', 'normal', 'Interpreter', 'none');
ax.TitleHorizontalAlignment = 'left';
end
