# Share a Bowtie layout

In Layout Builder, choose a design and select a column to change its width or window count. **Export** writes one JSON file. You can also choose **Export layout** in the browser playground and open that file in Layout Builder.

A layout describes the column geometry. It carries no window titles, app identifiers, display identifiers or commands. Keep **General → Export** backups private, since they include saved workspaces.

## Example

```json
{
  "name": "Writing desk",
  "columns": [
    { "count": 1, "percent": 65, "tabs": false },
    { "count": 2, "percent": 35, "tabs": true }
  ]
}
```

Bowtie puts the first tiled window on the left. The next two share the right column as tabs. Any other windows remain on the strip. Percentages can add up to more than 100 to create a scrolling layout.

## Contribute a design

1. Export a layout and give it a unique name of 1–80 characters.
2. Add its object to [gallery.json](gallery.json). Use 1–12 columns, 1–8 windows per column, integer widths from 10–100, and a Boolean `tabs` field.
3. Run `Scripts/test.sh` and try the layout with the required number of windows. Include a short description of what it helps you do in your pull request.

The app includes the gallery at build time. **Refresh from GitHub** downloads the reviewed list from this repository. It sends no local layouts. You can share JSON files directly without an account or internet access.
