# הוספת מקומות חדשים

יש שתי דרכים. הפרומפטים באנגלית, כי כך רוב המודלים מדייקים יותר. מחליפים רק את מה שבסוגריים מרובעים.

| | מה מקבלים | למי שולחים |
|---|---|---|
| **דרך א** | מקום אמיתי בעולם, באותו סגנון כמו 50 המפות המקוריות | מודל שיכול לעבוד בתיקייה `Farpoint`, כמו Claude Code |
| **דרך ב** | אזור שלם ממבט גבוה, כמו יער הררי, עיר גדולה או ארכיפלג | קודם מודל שמייצר תמונות, ואז מודל שעובד בתיקייה |

לדוגמאות של מסע בן כמה שעות ולכלי ההכנה של מפות התבליט ראו [המפות המאוירות](ATLAS.md). הרשימה `Place.original` משמשת לשחזור שמירות ישנות. מוסיפים מזהים רק בסוף `Place.order`.

### טבע ועולמות דמיוניים

ב־`Tools/MapMaker/WildPlaces.swift` בוחרים צורת שטח, זרע אקראי קבוע, גוני צמחייה, שמיים ומיקום מצלמה. ב־`Wilderness.swift` מחושבים הגבהים של אותו נוף בכל התאורות, בלי להוריד אריחי גובה. בטיפוס מגדירים ב־`start` נקודת התחלה רצויה בתמונה ביחידות שבין 0 ל־1. הכלי מחפש נקודה יבשה שהדרך ממנה לפסגה גלויה. בהפלגה מגדירים איים ופניות ב־`Seascape` ומשאירים את מספר הבתים והסירות אפס.

לטיוטת יום ולילה מריצים `build/mapmaker build/elevation build/drafts 960 fernmist reefgarden --proof`. בודקים שהמסלול לא חוצה את עצמו. בטיפוס מחפשים ביומן `0 m behind ridges` ובהפלגה `0 blocked samples, 0 m from harbour`. מריצים שוב ברוחב 2560 בלי `--proof`, בוחנים את כל התאורות ומוסיפים את המזהים בסוף `Place.order`. [גלריית דוגמאות](images/wilderness.jpg).

### מפות בהשראת תמונות

ב־`Tools/MapMaker/Plate.swift` נמצאות ההגדרות של [16 המפות](images/inspirations.jpg). שלושת הטיפוסים וההפלגה משתמשים ב־`Wilderness.swift`. ב־`ShoreScene.swift` מוגדרים קווי החוף, המבנים והצמחייה של 12 מסלולי ההליכה. קו הרחוב ב־`road` משמש גם להנחת הגשרים וגם לחישוב מיקום המטייל. בבדיקת המסלולים מחפשים ביומן `obstructions 0` ובוחנים בתמונה את החיבור בין הגשר לגדה ואת הכניסה ליעד.

### מסלולים עירוניים

ב־`Tools/MapMaker/Cities.swift` מגדירים את גוני העיר ואת מרכז הרחוב במטרים. ציר X פונה ימינה וציר Y מתרחק מהמצלמה. ב־`CityMap.swift` בונים את התבליט, הרחובות והבניינים. נקודת הסיום היא הכניסה למבנה. בהכנה יש לוודא שרחוב שחוצה מים הופך לגשר ושהמבנים משאירים את המסלול גלוי. לבדיקת התוואי בלבד מריצים `build/mapmaker build/elevation build/drafts 2560 bellwater --trails-only`. בודקים את חמש התאורות אחרי ההפקה המלאה. [דוגמאות ביום ובלילה](images/cities.jpg).

### מסלולים בין אתרים

[20 הדוגמאות בגלריה](images/world.jpg) מבוססות על דגמים מאוירים. ב־`WorldCities.swift` מגדירים לכל מסלול תוואי, תחנות, צבעים וזווית מצלמה. ב־`World.swift` מגדירים גבהים, גדות, גידולים ובתים. ב־`Monuments.swift` בונים את היעד ומוסיפים פרטים כמו קורות פתוחות במגדל. מרחק שלילי מהגדה מסמן מים. מציבים את נקודת הסיום בכניסה למבנה, 46 מטרים בדגם מדרום למרכזו.

מריצים למשל `build/mapmaker build/elevation build/drafts 960 machu sunpylons`. בודקים שאין חסימות או חציות עצמיות ושהשביל עובר בגשר בכל חציית מים. בוחנים את כל התאורות עם השביל, מפיקים שוב ברוחב 2560 לתיקיית המשאבים ומוסיפים את המזהה בסוף `Place.order`.

### יעדי פנטזיה ב־MapMaker

אפשר להשתמש בדרך א גם למסע דמיוני. בוחרים תבליט אמיתי ומוסיפים רשומה ב־`Tools/MapMaker/Realms.swift`. הקובץ `Realm.swift` מצייר את המבנה או העץ בנקודת הסיום ואת השמיים בכל תאורה. בטיפוס מגדירים ב־`start` כיוון במעלות ומרחק במטרים מהפסגה. משאירים את `bends` ריק. הכלי `Climb.swift` מחפש דרך רציפה על התבליט ומתחשב בשיפוע השטח, בתלילות השביל ובמה שרואים מזווית המצלמה. אפשר להגדיר `gentleApproach: true` כדי להעדיף עלייה מתונה יותר גם במחיר של דרך ארוכה יותר. הגבהים לאורך הדרך נלקחים מהתבליט לפני מתיחת הגובה ומותאמים לגובה הפסגה.

להכנת קובצי מסלול בלבד מריצים למשל `build/mapmaker build/elevation build/drafts 2560 frostkeep redthrone --trails-only`. בודקים ביומן כמה מטרים מוסתרים מאחורי רכסים ובוחנים את השביל על התמונה. בקטעים מוסתרים הכלי מצייר את הקו לאורך שפת הרכס הנראה. אם רוב הדרך מוסתרת במפה חדשה, כדאי לחפש נקודת התחלה אחרת או לשנות את זווית המצלמה לפני שמציירים את חמש התאורות.

בהפלגה מגדירים את האיים ואת נתיב השיט ב־`Seascape`. הכלי מוסיף רצועת סלעים מאחורי נקודת העגינה. בודקים בתמונה המלאה שהמבנה יושב על החוף ושהיומן מציג `0 blocked samples, 0 m from harbour`.

לדוגמה, אחרי הקומפילציה אפשר להריץ `build/mapmaker build/elevation build/drafts 960 frostkeep willowtide` ולהשוות ל[גלריית מסעות הפנטזיה](images/realms.jpg).

## דרך א: מקומות אמיתיים

```text
You are working on "Farpoint", a personal study timer for the Mac menu bar, written in Swift. The project folder is ~/Desktop/Farpoint. Read README.md and docs/GUIDE.md first.

How the app uses places: every study journey leads to one place, either a climb to a summit or a voyage by ship to a harbour. While the person studies, a glowing trail grows over the picture and the light moves from night to morning. Each place is 5 pictures of the same view (0 = night, 4 = morning) plus a JSON file with the trail. The tool in Tools/MapMaker makes all six files from real elevation data.

Task: add [10] new places. Wishes: [for example: more tropical islands and volcanoes, no more snow mountains].

Steps:
1. Read Tools/MapMaker/Mountains.swift and Tools/MapMaker/Sea.swift. Each new entry needs three distinct landmarks (start and two stops) and a projected route longer than 70% of the picture width. For a tower or a crater that the data draws badly, see `tower`, `rounding`, `stride` and `clearing` in Mountains.swift. For climbs, optional bends use a 400 × 225 preview with the origin at top left. The summit is appended automatically. For voyages, add a Seascape and check the log for zero blocked samples and zero metres from the harbour. Pick real places that are not in the list and look different from each other. Add an entry for each one, copying the style of a similar entry. Keep the arguments in the order of the struct's fields. For a voyage, use the harbour's coordinates, height 0, isVoyage: true and hasSea: true.
2. Build the tool: swiftc -swift-version 5 -Ounchecked Tools/MapMaker/*.swift -o build/mapmaker
3. Draw small drafts outside the project's pictures: mkdir -p build/drafts && build/mapmaker build/elevation build/drafts 960 <ids>
4. Look at every draft yourself. The goal must be clearly visible, nothing may block the view, and the trail must stay inside the picture. Change the camera (from, distance, above) or the start and draw again. Replace a place that still looks weak.
5. Draw the final pictures: build/mapmaker build/elevation Resources/Places 2560 <ids>
6. Add the new ids to the END of Place.order in Sources/Core/Journey.swift. Do not reorder the existing ones, because saved progress counts along that list.
7. Run ./build.sh. It runs the tests and builds the app. Fix anything that fails.
8. Update the number of places in README.md (English), README.he.md and docs/GUIDE.md (simple Hebrew). Say in CREDITS.md where the pictures came from. Add an entry to CHANGELOG.md in simple Hebrew: what it was like before and what it is like now.

Rules: do not touch ~/Library/Application Support/Farpoint (the person's real statistics). Do not change other features. Do not close the running app during a study session. At the end, show me a picture of every new place and say what you did not check.
```

## דרך ב: כל סביבה שתרצה

### שלב 1: פרומפט למודל שמייצר תמונות

```text
Create a wide 16:9 landscape illustration, 2560 x 1440 pixels or the largest size you can make. It is a calm background for a study timer.

Scene: [for example: an entire mountain range with a river village, forested valley, waterfall, high lake and distant summit].

Composition: a very high oblique relief map showing a whole region. The expedition should take hours. Tiny landmarks and entire forests, no close foreground. The journey begins at lower left, winds through two widely separated geographic landmarks and reaches a summit or port near upper right. Keep the upper left corner quiet for the timer.

Style: painterly 3D landscape, broad brush strokes, soft shapes, rich but calm colours, serious and beautiful, not cartoonish.

Do not include: text, letters, logos, borders, people, or a drawn or glowing line along the way. The app draws the line itself.

Light: clear morning, soft sun, no visible horizon.
```

אחרי שהתמונה טובה, מבקשים **באותה שיחה** עוד ארבע, אחת בכל פעם:

```text
Edit this exact picture. Keep the camera, composition and every object in exactly the same place. Change only the light and the sky to: [LIGHT]
```

במקום `[LIGHT]` כותבים בכל פעם אחד מאלה:

1. `deep night, dark blue, a few stars` ושומרים בשם `0.png`
2. `late night, dark violet, first faint light on the horizon` ושומרים בשם `1.png`
3. `dawn, pink and purple sky` ושומרים בשם `2.png`
4. `sunrise, warm golden light` ושומרים בשם `3.png`

את תמונת הבוקר המקורית שומרים בשם `4.png`. אם משהו זז בין התמונות, מבקשים שוב, כי באפליקציה הן מתחלפות זו בזו לאט וכל תזוזה בולטת.

### שלב 2: פרומפט למודל שעובד בתיקייה

```text
You are working on "Farpoint", a personal study timer for the Mac menu bar, written in Swift. The project folder is ~/Desktop/Farpoint. Read README.md and docs/GUIDE.md first.

I made five pictures of one view in different light: [folder]/0.png (night), 1.png, 2.png, 3.png, 4.png (morning). Add them to the app as a new place called "[name]", region "[region]".

Steps:
1. Look at all five pictures. Check that nothing moves between them, and tell me if something does.
2. Choose 5 to 10 points along the natural way in the picture, from the start at the bottom to the goal. x and y go from 0 to 1, y goes down, and every value stays between 0.02 and 0.98. If the picture is not 16:9, its edges will be cropped, so measure on the cropped picture.
3. Build the tool: swiftc -swift-version 5 Tools/AddPlace/main.swift -o build/add-place
4. Run: build/add-place Resources/Places <id> "[name]" "[region]" climb "<x,y x,y ...>" <start metres> <end metres> [folder]/0.png [folder]/1.png [folder]/2.png [folder]/3.png [folder]/4.png
   Put `|` after a point to mark a stop. With two of them, the stops fall exactly at one third and two thirds of the way.
   Use "voyage" and kilometres instead for a way over water, or "walk" and kilometres for a walk that does not lead up. Put `^` after the point at the shore when a voyage goes on by foot, or a walk goes on by ship. The id is short, in small English letters.
5. Add the id to the END of Place.order in Sources/Core/Journey.swift. Do not reorder the existing ones, because saved progress counts along that list.
6. Run ./build.sh. It runs the tests and builds the app.
7. Draw the trail over the picture and look at it. It must follow the way and end exactly at the goal. To change the points, delete only the six files you just added and run step 4 again.
8. Update the number of places in README.md (English), README.he.md and docs/GUIDE.md (simple Hebrew). Say in CREDITS.md where the pictures came from. Add an entry to CHANGELOG.md in simple Hebrew: what it was like before and what it is like now.

Rules: do not touch ~/Library/Application Support/Farpoint (the person's real statistics). Do not change other features. Do not close the running app during a study session.
```

## טוב לדעת

- המטרים או הקילומטרים במקום דמיוני הם מספרים שבוחרים. מתחילים במספר נמוך ומסיימים בגבוה.
- כל מקום מוסיף בערך 1.9 מ"ב לאפליקציה.
- סביבה בלי דרך, למשל חדר לימוד, תעבוד רק אם יש בה מסלול שהעין יכולה לעקוב אחריו עד ליעד.
