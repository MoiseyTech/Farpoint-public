# מפות המסעות

[תצוגת 24 המסעות](images/expeditions.jpg) צולמה מתצוגת הלימוד עם נתוני דמה. כל מפה מציגה מסע שלם. בחירת שלושה סשנים מחלקת את המסע לשתי תחנות ביניים וליעד.

## איך בנויים המסעות

24 מפות נוצרו בכלי המובנה ליצירת תמונות. לכל מפה צויר נוף בוקר אחד. הכלי המקומי `Tools/Daylight` מכין ארבעה מצבי תאורה נוספים מאותה תמונה, כך שקו החוף, העצים והפסגות נשארים במקום כשהאור משתנה. [שש מפות ההרים בחמש תאורות](images/mountain-lights.jpg) מופיעות גם ב[מסמך הפרומפטים של ההרים](MOUNTAIN-PROMPTS.md).

נתוני המסלולים, שמות התחנות והגבהים במפות החדשות נועדו להמחשה. כל קובצי האפליקציה נמצאים ב-`Resources/Places`. הקובץ `<id>.json` מכיל את המסלול, והקבצים `<id>-0.heic` עד `<id>-4.heic` מכילים את חמש התמונות, מלילה לבוקר. האפליקציה פועלת ללא רשת וללא כלי הציור.

| מפה | אזור | התחלה | שליש הדרך | שני שלישים | יעד |
|---|---|---|---|---|---|
| `aether` | Naxos, Greece | West Port | Olive Vale | High Saddle | Mount Zas |
| `larch` | Swiss Alps | Lake Inlet | Lower Tarn | Ice Pass | Silverhorn |
| `cyclades` | Cyclades, Greece | Old Port | The Narrows | Black Reef | Caldera |
| `hinoki` | Japan | Red Bridge | Falls Bend | Maple Pass | Cedar Shrine |
| `harvest` | Vietnam | River Farm | Lower Fields | Bamboo Gap | Cloud Farm |
| `portlight` | Portugal | Atlantic | Riverside | East Bay | Lisbon |
| `frostfjord` | Norway | Outer Sound | Falls Bay | Ice Strait | Frostfjord |
| `atlas` | Atlas, Morocco | Kasbah | Palm Valley | Rust Pass | Red Citadel |
| `lagoonmap` | South Pacific | Sand Point | Blue Cut | Outer Reef | Coral Bay |
| `alder` | Canada | Aspen Vale | The Ravine | Twin Lakes | Golden Spire |
| `hanriver` | Seoul, Korea | South Bank | North Bank | Pine Road | Namsan |
| `aeolis` | Aegean, Greece | White Port | Cape Passage | Island Gate | High Citadel |
| `olympia` | Greece | The Cove | Old Ruins | Pine Ridge | Arcadia |
| `milkyway` | Iceland | Black Sand | Steam Gap | Crater Rim | Black Cone |
| `valletta` | Malta | Outer Sea | Sea Fort | Old Town | Grand Port |
| `rainbelt` | Hawaii | Black Beach | River Fork | Cloud Falls | Rain Crown |
| `bahia` | Brazil | Open Sea | Rocky Isles | Sugarloaf | Guanabara |
| `petals` | Japan | Old Bridge | Sakura Bend | Cedar Gap | Hana Castle |
| `northstar` | Himalaya | Stone Village | Moraine | Icefall | North Star |
| `juniper` | Cascades | Timber Hollow | West Spur | High Meadow | Juniper |
| `cinder` | Andes | Mine Camp | Red Saddle | Ash Fan | Cinder Peak |
| `bluehorn` | Alps | Lake Shore | Larch Vale | East Alp | Blue Horn |
| `amber` | Pyrenees | Oak Village | Gold Pass | West Bend | Amber Ridge |
| `boreal` | Alaska | East Landing | Fir Hollow | Ice Gate | Boreal |

## הכנת מפה חדשה

הפקודות הבאות פועלות בתיקיית הבנייה. בשביל הדוגמה מניחים שקובץ בוקר ביחס 16:9 בשם `morning.png` נמצא ב-`build`. את מיקומי התאורה מודדים על תצוגה בגודל 640×360. שני המספרים הראשונים הם מיקום האור האופקי וגובה האופק מלמעלה. השלישי הוא הגבול התחתון של הכוכבים, ובמפת תבליט ללא שמיים הוא אפס. אחריו אפשר לציין אורות נקודתיים לפי מיקום אופקי, מיקום אנכי ורדיוס.

```sh
mkdir -p build/drafts
swiftc -swift-version 5 -O Tools/Daylight/main.swift -o build/daylight
swiftc -swift-version 5 Tools/AddPlace/main.swift -o build/add-place
build/daylight build/morning.png build/light 546 43 0 29,308,1 40,305,1.3 68,292,1.2 124,257,1.1 199,292,1.1 184,241,0.9 238,280,1 163,262,1.4
build/add-place build/drafts aether "Mount Zas" "Naxos, Greece" climb \
  "0.04844,0.85000 0.09219,0.84722 0.10781,0.81389 0.14844,0.80000 0.17188,0.76667 0.20625,0.75278 0.19375,0.71944 0.23594,0.69722 0.24531,0.72778 0.30156,0.73611 0.32344,0.79444 0.37500,0.78056 0.40625,0.74444 0.45000,0.73056 0.47187,0.67500 0.44375,0.62500 0.41719,0.61667 0.39219,0.58056 0.41406,0.56389 0.45469,0.58333 0.49219,0.55000 0.52969,0.51389 0.51406,0.50278 0.54531,0.45833 0.52969,0.43333 0.49219,0.38333 0.48281,0.36111 0.54375,0.34444 0.57813,0.36944 0.62656,0.34167 0.63750,0.29167 0.67500,0.26111 0.68437,0.21944 0.71250,0.24722 0.73438,0.20833 0.75938,0.19444 0.77187,0.16111 0.79688,0.14444 0.82500,0.09167" \
  2 1004 build/light/0.png build/light/1.png build/light/2.png build/light/3.png build/morning.png \
  "West Port" "Olive Vale" "High Saddle"
```

נקודות הדוגמה מתאימות למפת נקסוס המקורית בלבד. בציור חדש מודדים מחדש את המסלול ובודקים אותו גם בחלון הקטן. פרטי הייבוא נמצאים ב[מדריך להוספת מקומות](ADD-PLACES.md).

## הפרומפטים למפות התבליט

לכל אחת מ-18 המפות הראשונות השתמשנו בפתיח המשותף ובפסקה של אותה מפה.

```text
Use case: stylized-concept. An exquisite hand-painted panoramic relief MAP, as seen in a vintage alpine panorama atlas. Very wide 16:9 full-bleed, 2560 x 1440 if possible. Look steeply DOWN FROM A GREAT ALTITUDE across an entire vast region, axonometric geography, a 20 to 40 kilometre multi-hour expedition all visible at once. NO SKY. NO HORIZON. Edge-to-edge map terrain. Zoomed WAY OUT. Tiny hundreds of trees per forest, villages like grains of rice, any building smaller than 0.6% picture width. Almost orthographic, no foreground objects or large subjects. Make a magnificent sense of VAST DISTANCE and dizzying elevation. 
Art direction: painterly 3D topographic relief, sophisticated matte hand-painted gouache, broad confident facets of light and shadow on ridges, finely textured land, expressive but restrained palette, velvety indigo shadows, clear grazing morning light. Designed for an expedition timer. Quiet simple area upper left third, important landforms toward center and right. Place fascinatingly different geographic landmarks separated by many kilometres across the entire width and height; the eye should be able to wander between them. Leave terrain natural. NO textual or graphic elements of any kind, no labels, letters, symbols, lines, dotted trails, route, glowing path, UI, compass, signs, borders, close-up roads or people. No cut-away or raised edges. Not satellite photography, not toy-like. No illustration of a physical paper map.
```

### Mount Zas (`aether`)

Greek island of Naxos seen from thousands of metres up, detailed enormous relief map of most of the island. The entire top-left quadrant is dark ultramarine Aegean sea, a turquoise scalloped coast running from bottom left up toward the middle top. Start with a very small white Greek fishing town beside sandy coves near bottom left. Then green patchwork fields, winding olive valleys, dark clusters of cypresses, a tiny whitewashed inland hill village near lower center. The land ascends on the right through rocky ridges up to a formidable craggy pointed marble mountain summit in the upper right quadrant, near x79% y19%. The summit catches strong golden side light. Deep ravines, long shadows. Give the sense of an immense day's trek from sea level across the island to the peak.

### Silverhorn (`larch`)

Epic alpine expedition map, aerial isometric painted relief of entire immense region. The upper left third is a great deep blue LAKE stretching off the edge, with a winding fjord-like shoreline. A tiny river enters it at x20% y53%. Below, rolling alpine meadows with countless minute dark conifers and bands of silver-blue glacial stream cascading from a small turquoise tarn near the lower center. The entire right half rises dramatically in sweeping forested slopes, sheer sunlit fractured granite faces and hanging ice fields into one extremely high ivory snow-capped pyramidal summit at x81%, y17%. Faceted spurs, glacial cirques, strong height contrast, late spring. An expedition through many valleys to the summit, traversable ridges all the way.

### Caldera (`cyclades`)

Greek Cyclades archipelago nautical landscape map, aerial oblique bird's eye from 8 km altitude. Ocean fills over 70% of the map, clear deep ultramarine with flat painterly texture. A sea expedition across an entire island chain. Small arid island with a tiny port left bottom, several staggered groups of small rocky islets with luminous turquoise edges interrupting the sea across the center and lower right so a sea voyage winds around them. One majestic large ancient crescent-shaped volcanic island at upper right surrounding crystalline blue caldera with steep red cliffs, pinpricks of a tiny white Greek cliffside city on top, and a small harbour nestled in its inner bay. Upper left must be calm, uninterrupted deep water. No large ships, no foam lines.

### Cedar Shrine (`hinoki`)

Japanese mountains, colossal expanses of deep emerald cedar forest. Mist drifting between wooded spurs. Start in the lowlands at a miniature town and its rice fields and a little red bridge in bottom left; weave up into a gorge with an incredibly long thin pale jade river flowing laterally in huge S-bends across the lower half of the entire image. A tall waterfall and a mountain lake in the center, then a long steep climb through many hills with patches of fiery autumn maples to a tiny vermilion pagoda surrounded by trees on the crest of the high, sunlit volcanic ridge at upper right. Pagoda extremely small, the whole range is the subject. Upper left filled with soft shadowy forested ridges obscured by a layer of low cloud.

### Cloud Farm (`harvest`)

Northern Vietnam map. Magnificent aerial of a whole rice-growing mountain including dozens of terraced paddy fields climbing toward a high tree-covered crown in the upper right. Complex flowing bands of green and pale gold terraces following the contours of a mountain like elegant ribbons, with pockets of dark green woodland. A river and minuscule farming village deep below in the bottom left. A steep rock escarpment with an incredibly slender waterfall at center left. The summit has a minuscule red roof atop the upper terraces around x81% y17%. Soft grey cloud blankets the distant upper left. Earthy green, rich pine, light gold, celadon. Hundreds of nested parallel stripes across multiple hills, a vast agricultural valley. Zero bright paths.

### Lisbon (`portlight`)

A sweeping bird's eye map over the sprawling hilly maritime city of Lisbon, steeply down, as if from 5000 meters. Explore the city by sea. A wide, deep sapphire estuary goes from lower left through the middle, past a tiny suspension bridge, and bows toward the upper RIGHT around a long headland with a distant sheltered historic harbor. There must be a clear waterway from the left to the upper-right harbour. On the right and bottom, thousands of tiny red-tiled roofs and pastel blocks, towers catching sunlight, green parks and hills, miniature piers and pastel blocks around a large riverside plaza. Upper left is pure deep water. Rich warmth of apricot and rose terracotta against inky marine blues. No close landmarks or people.

### Frostfjord (`frostfjord`)

Arctic Norway fjords from extremely high above, vertical stone walls with snow streaks, icy blue channels cutting through a vast continent of frosted mountains. Open ocean in the upper left. A deep, wide, navigable dark blue fjord curves dramatically from the lower left between a series of very steep craggy snowy peninsulas, past a thin waterfall and tiny mid-channel rocky island, then turns and winds up toward a small group of tiny red houses huddled in a far sunny bay in upper right. Water goes unbroken all this distance. Turquoise shallows catch fire with pale glacial light. Pale blue and ivory peaks. Poetic, wintry, high contrast.

### Red Citadel (`atlas`)

An immense Moroccan Atlas Mountains region. Large warm ochre and terracotta massif dominates right side with a massive solitary angular high peak in the upper right. Dramatic shadowed gorges in deep violet, a high saddle and many sharp rust-coloured ridges. A sinuous blue-green oasis river far below winding among palm groves in the valley across lower third with a tiny ancient sandcastle-like walled city near bottom left. Climb from this city along the river valley then over the high pass through many tiers up the main ridge. Layer upon layer of distant dusty mesas recede into muted lavender sand haze upper left, long shadows and wonderful shapes.

### Coral Bay (`lagoonmap`)

A seaplane view looking very steeply down over a vast South Pacific archipelago from 8000 feet above a ring of coral reefs. Deep open blue water in the left top quarter. Paint an entire day of sailing between reef islands. Luminous turquoise lagoons, little channels winding between many completely separate dark green volcanic islands, one tiny dock at lower left. A tall twin-spired mountainous island on the upper right with a natural bay and beaches. Arrange a few small islets in the middle so a long route can zigzag around them in a deep channel crossing the whole picture. Painterly blue depth variations, breakers only at reefs, lots of open water. Tiny palms in masses, overwhelming vastness.

### Golden Spire (`alder`)

The Canadian Rockies in peak fall, looking down on a huge wilderness. Copper and lemon yellow aspen groves scattered among dark green conifers cover endless hills. A long serpentine dark blue lake runs across the upper left. Jagged mountain range with a dramatic cliff-like massif on the right, the bright craggy highest peak standing tall at x77%, y19%. A tiny hamlet in a clearing in lower left. Between the two, a fast mountain stream flowing through maze-like gorges and long parallel wooded spurs, a glacial bowl with twin tarns, high above that a barren ochre ridge to summit. Deep purple and gold. A profound sense of a very long climb.

### Namsan (`hanriver`)

Sweeping panoramic relief map of Seoul from very high up. An immense metropolis of thousands of tiny apartment blocks, modern towers and parks wrapping around rolling dramatic pine-clad mountains. A massive very wide winding blue river with multiple thin suspension bridges horizontally across lower third. Several distinct neighbourhoods. In upper right, steep densely forested mountain with tiny modern landmark red and white broadcast needle on top, summit at x77% y20%. Start on the southern shore near lower left. One bridge crosses around lower center. North of it a magnificent traditional palace complex and gardens then the vast wooded mountain. Quiet blue atmospheric haze across the far upper left district. Delicate pre-sunrise pink in glass windows.

### High Citadel (`aeolis`)

Deep blue Aegean Sea surrounds a string of steep Greek islands with steep bare ochre cliffs and little mosaic bands of olive fields. An enormously high bird's eye perspective. View covers 30 km. Sail from a minute fishing village on an island in lower right through a tangled archipelago of irregular rocky headlands and cream beaches in center, into a vast sheltered bay beside a tiny white hilltop city and an ancient stone citadel near upper center-right. Turquoise coves, golden side lighting, open expansive ultramarine gulf across top left. Rich layers of cobalt, shallow turquoise and subtle lavender. Lay out open sea winding in a big S between islands across the whole picture.

### Arcadia (`olympia`)

A great adventure across the Greek Peloponnese from a tiny seaside town by a sandy bay low on the left across winding green valleys and ravines full of olive groves, a picturesque hilltop ring of tiny ancient ruins at the lower centre, then a long ridge of limestone rising to a massive mountain summit in the upper right at x76%, y22%. Pine ridges darkly wooded on one side and warm golden sunlit on the other. A very dramatic, island-studded dark Aegean coastline along the upper left to upper center. The place should feel uniquely Greek and incredibly vast, no one large building.

### Black Cone (`milkyway`)

Southwest Iceland. A sprawling delta of many shallow braided silver glacial streams winding through a broad plain of deep-black volcanic sand across the lower left. Dark, moss-green volcanic ridges in the upper left. The entire right half ascends into vivid ochre and cinnamon rhyolite peaks, steaming geothermal valley, intense blue crater lake in the middle and a dominant gleaming conical black volcano at x77%,y21% crowned with a thin ribbon of snow. Strong painterly shapes like a hand-coloured relief atlas. Epic ascent across a whole beautiful island, distinctive burnt orange, brilliant moss and black sand. No large details.

### Grand Port (`valletta`)

Malta. Above a sweeping sea of navy, sapphire, cerulean, the tiny golden limestone blocks and ramparts of a walled medieval Mediterranean city, a multi-fingered peninsula surrounded on all sides by the sea, in the middle of the map. Two large natural harbours. A very long voyage, from open sea at bottom left around the peninsulas and rocky fortified islets into a sheltered port at upper right. Several tiny berths, miniature stone towers, domes, thousands of tiny orange tile roofs, cream cliffs glowing honey against the water. Keep upper left a wide and empty stretch of dark open blue sea.

### Rain Crown (`rainbelt`)

Tropical Hawaii seen from an aircraft. A vast entire ancient shield volcano with immense vivid emerald fluted cliffs and dense rainforest. A tiny black sand cove and turquoise surf in bottom left lead to an incredibly deep winding jungle valley, a huge cathedral of steep green ridges and silver waterfalls. A very high craggy sunlit sharp mountain peak at x75% y20% on the upper right crowned with tiny cloud wisps. Soft mist above the receding forest mountain ridges in the top left. Focus on the extraordinary interlocking shapes and patterns of the island ridges. Beautiful lime, teal, dark viridian greens.

### Guanabara (`bahia`)

A panoramic nautical relief map of Guanabara Bay Brazil. The deep ocean at lower left leads past a cluster of tiny tropical islands, between the giant green granite sugarloaf monoliths through a long blue winding bay toward a faraway harbour on the right in the upper right quadrant. Over half the frame is unbroken blue water. White crescent beaches and finely gridded city neighborhoods hug the bottom right coastline and distant capital. Tropical dark green mountainous coves at the sides. Upper left is calm blue atmospheric haze. Very high altitude and stunning sense of distance. No obstructions between lower left and upper right across the water.

### Hana Castle (`petals`)

A journey across a whole mountainous Japanese region in the season of cherry blossom. An extraordinarily rich hand-painted relief map of the 25 km region. Start with a tiny ancient grey-tiled Japanese village with a red bridge in bottom left. Cross wide patchwork fields and climb through cedar ridges following a long slender mountain stream winding across lower half of the landscape. Clusters of pale pink wild cherry tree canopies blooming along the river and through the mountains in drifts like pink confetti against petrol-blue dark pines. Tiny white traditional castle with a black tiled roof on a very steep forested hill in upper right at x77%,y20%. Layers of misty blue ridges across upper left, early warm sunlight. Towering sense of relief.
