# The six mountain maps: prompts and lighting

These six painted maps replaced earlier side-view pictures in version 0.7.0. Each kept its ID, order, name and heights.

[All 30 frames with trails](images/mountain-lights.jpg) follow the row order below, night to morning.

| Place | Goal | Daylight arguments after the output folder |
|---|---|---|
| North Star (`northstar`) | Sunlit pyramid | `480 70 0 110,285,1.5` |
| Juniper (`juniper`) | Fire lookout above the gorge | `505 80 0 298,325,1.6` |
| Cinder Peak (`cinder`) | Smoking crater rim | `405 60 0 570,301,1.4` |
| Blue Horn (`bluehorn`) | Pointed granite horn | `500 54 0 273,322,1.2 355,286,1.2 385,232,1.3 548,203,1.3` |
| Amber Ridge (`amber`) | Central limestone tower | `390 60 0 462,262,1.6 394,190,1.8 303,265,1.1 218,215,1.1 82,320,1.1 207,331,1.2` |
| Boreal (`boreal`) | Ice spire on the eastern shore | `525 50 0 39,316,1.6` |

Boreal starts on the east shore because the port is across the fjord. The routes and heights are illustrative.

## Notes

The generator returned 1672×941 pixels for each morning picture, although the prompt asks for 2560×1440. `Tools/Daylight` made the other four hours from the same picture, and `Tools/AddPlace` saved all five at 1664×936. Generating a picture again may change the terrain, so measure the trail again too.

## Exact morning prompts

Decode the JSON strings and join the shared string and each place string with two LF characters. No reference images were passed.

```json
{
  "shared": "Use case: stylized-concept. An exquisite hand-painted panoramic relief MAP, as seen in a vintage alpine panorama atlas. Very wide 16:9 full-bleed, render at maximum native resolution, 2560 x 1440 pixels. Look steeply DOWN FROM A GREAT ALTITUDE across an entire vast region, axonometric geography, a 20 to 40 kilometre multi-hour expedition all visible at once. NO SKY. NO HORIZON. Edge-to-edge map terrain. Zoomed WAY OUT. Tiny hundreds of trees per forest, villages like grains of rice, any building smaller than 0.6% picture width. Almost orthographic, no foreground objects or large subjects. Make a magnificent sense of VAST DISTANCE and dizzying elevation. \nArt direction: painterly 3D topographic relief, sophisticated matte hand-painted gouache, broad confident facets of light and shadow on ridges, finely textured land, expressive but restrained palette, velvety indigo shadows, clear grazing morning light. Designed for an expedition timer. Quiet simple area upper left third, important landforms toward center and right. Place fascinatingly different geographic landmarks separated by many kilometres across the entire width and height; the eye should be able to wander between them. Leave terrain natural. NO textual or graphic elements of any kind, no labels, letters, symbols, lines, dotted trails, route, glowing path, UI, compass, signs, borders, close-up roads or people. No cut-away or raised edges. Not satellite photography, not toy-like. No illustration of a physical paper map. No drawn paths. Strong three-dimensional relief. Keep the highest peak at least 15 percent below the top with visible terrain behind it.",
  "northstar": "Himalaya, towering solitary snow pyramid at x74 y20 above a curving glacier and vast stepped lateral moraine. Violet strata, lemon sun grazing the summit, silver birches, tiny stone village in a russet basin lower left. Continuous land with no rivers or lakes.",
  "juniper": "Cascades USA, great blue-green juniper forests punctuated with luminous chartreuse meadows and grey basalt outcrops. Giant dark lake in the top left. A fire lookout on the high rocky top at x78% y25%. Tiny timber hamlet bottom middle. Broad curving ridges wrap around a deep gorge. No rivers.",
  "cinder": "Chile Atacama aerial, long salt flat at left, copper red canyons folding toward one great dark stratovolcano with smoking crater centered at x63% y23%, sunlit rim. Lower right small mining settlement. Dramatic diagonal ribs, vast rust and lilac scree, dry landscape, no rivers.",
  "bluehorn": "Swiss Alps. The summit of a single tall extremely sharp triangular blue-grey granite horn at x76 y24. Teal glacial lakes at lower left, larch forests, miniature red-roofed chalet hamlets, steep green pasture high ridges, serrated white snow arêtes. No rivers.",
  "amber": "Honey gold Pyrenees. Large broad grassy horseshoe ridge rising from bottom right sweeping left and up to a pink limestone castellated summit at x58% y20%, long shadows. Tiny medieval villages, dark oak woods, terraced fields, warm harvest. No rivers.",
  "boreal": "Alaska, looking down over miles of silver frozen fjord on left half and huge fir forest and gleaming snow ridges rising along right shore. A single supreme ice spire at x81% y22%. Tiny port with red warehouses in bottom left. Steel teal and luminous blush. Continuous curving land, no rivers."
}
```
