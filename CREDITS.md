# Credits

This file goes with every copy of the app. `build.sh` puts it inside the app, in `Contents/Resources`.

## Elevation data (78 places)

48 of the 50 places in `Place.original` (Shiprock and Le Morne were taken out in version 0.17.0), ten more real destinations and 20 fantasy journeys in `Place.order` are painted by `Tools/MapMaker` from [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/), a data set by Mapzen on the AWS Open Data registry. The data itself is not in this repository.

The ten real destinations added in version 0.8 are Devils Tower, Huayna Picchu, Stob Dearg, Batian, Vesuvius, Cradle Mountain, Mutrah, La Digue, Miyajima and Ushuaia. Their five lighting stages use one terrain view per place. The [comparison gallery](docs/images/new-places.jpg) shows MapMaker renders with the trails overlaid.

The [20 fantasy journeys](docs/images/realms.jpg) use the same terrain data for 12 climbs and eight voyages. MapMaker adds original towers, shrines, trees, archways, moons and auroras in code. The names, landmarks, ports and routes are fictional. The 12 climbs use routes computed on the relief. Elevations follow the ground profile, anchored at the named summit. Where a ridge obscures a trail, the map traces its visible edge. The coordinates in `Tools/MapMaker/Realms.swift` select terrain for the pictures.

The pictures are changed from the data: heights are stretched, rock detail is added, and trees, clouds and trails are drawn on top. The columns of Devils Tower are drawn, and a hill in front of Stob Dearg is lowered. The routes and stop names are illustrative. The voyages add imagined islands, shallows, houses and boats to the real coastlines. None of the data providers endorses this project.

The [attribution required by the data set](https://github.com/tilezen/joerd/blob/master/docs/attribution.md):

- ArcticDEM terrain data DEM(s) were created from DigitalGlobe, Inc., imagery and funded under National Science Foundation awards 1043681, 1559691, and 1542736;
- Australia terrain data © Commonwealth of Australia (Geoscience Australia) 2017;
- Austria terrain data © offene Daten Österreichs – Digitales Geländemodell (DGM) Österreich;
- Canada terrain data contains information licensed under the Open Government Licence – Canada;
- Europe terrain data produced using Copernicus data and information funded by the European Union - EU-DEM layers;
- Global ETOPO1 terrain data U.S. National Oceanic and Atmospheric Administration
- Mexico terrain data source: INEGI, Continental relief, 2016;
- New Zealand terrain data Copyright 2011 Crown copyright (c) Land Information New Zealand and the New Zealand Government (All rights reserved);
- Norway terrain data © Kartverket;
- United Kingdom terrain data © Environment Agency copyright and/or database right 2015. All rights reserved;
- United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey.

## Urban walks (5 places)

The [five city walks](docs/images/cities.jpg) are original fictional street plans. `Tools/MapMaker/Cities.swift` defines the districts, landmarks and colours. `CityMap.swift` builds streets, bridges, buildings and terrain in code and renders each view in five lights. The walks use the projected street centreline and the elevations of the model.

## Landmark walks (20 places)

The [landmark walks](docs/images/world.jpg) are original miniature landscapes inspired by real places and imagined destinations. MapMaker builds them from the plans in `WorldCities.swift`, relief and vegetation rules in `World.swift`, and architecture in `Monuments.swift`. These routes and elevations are illustrative. No external imagery or surveyed terrain was used for these 20 places.

## Wilderness journeys (18 places)

MapMaker renders the [13 wilderness climbs and five voyages](docs/images/wilderness.jpg) from original height fields, weather and sky models in `Tools/MapMaker/Wilderness.swift` and `WildPlaces.swift`. The terrain, coastlines, elevations and names are fictional. The renderer uses no external images or elevation tiles for these places.

## From mountain passes to Central Park (16 places)

The [16 scenes](docs/images/inspirations.jpg) are original MapMaker illustrations based on visual references supplied by the user. `Plate.swift` defines the journeys, `Wilderness.swift` shapes three climbs and one voyage, and `ShoreScene.swift` and `CityMap.swift` model the twelve walks. The routes and buildings are stylised. No reference photo or external elevation data is bundled for these maps.

## Names of real places

Names of mountains, cities and buildings only say what a picture was inspired by. The project has no connection to the owners of those places, and none of them endorses it. The buildings are simplified models, not photographs or plans.

## AI-generated pictures (107 places)

24 places were made with the image generator in OpenAI's Codex. 83 more, 53 added in version 0.16.0 and 30 in version 0.21.0, were supplied by the project's owner as finished pictures; the files' own metadata says they were made with OpenAI's image generator. All 107 are imagined scenes. They are not hand-painted and not photographs, although some of them look like photographs. `Tools/Daylight` made the other hours of the day from each picture. In version 0.17.0 the ground far from the trail was softened in five of them: Blue Horn, Silverhorn, Namsan, Hana Castle and Juniper. The prompts for the first 24 are in [docs/ATLAS.md](docs/ATLAS.md) and [docs/MOUNTAIN-PROMPTS.md](docs/MOUNTAIN-PROMPTS.md). The law on copyright in AI-generated pictures differs between countries, so the MIT licence covers them only as far as there are rights to give.

## Sounds (3)

`Tools/Chimes` makes the three sounds in `Resources/Sounds` from plain tones. No recordings were used.

## Code

Written with the help of the AI assistants Claude and Codex.

The idea of a forgiving streak, and of keeping the timer apart from the windows, was inspired by [Breaks](https://github.com/GjinPrelvukaj/Breaks) (MIT licence). No code was copied from it.

## From macOS

The sounds, the font and the small symbols are parts of macOS that the app asks the system for. Their files are not in this repository, though the symbols can be seen in the screenshots under `docs/images`. Apple allows some symbols only for its own products, so the phone is drawn in `Sources/App/Overlay.swift`. The app icon is drawn by `Tools/Icon`, and the mountain in the menu bar by `Sources/App/AppDelegate.swift`.
