# Runtime atlas coordinates

All coordinates are source pixels `(x, y, width, height)`. Use nearest filtering and integer screen scaling. Default ground tile size is 16 px. Images remain unmodified originals.

| File | Dimensions | Useful regions |
| --- | --- | --- |
| Characters/Farmer.png | 192 × 192 | 48 × 48 cells. Direction rows: down 0, up 1, left 2, right 3. Idle column 0; walk columns 1, 2, 3. Character itself occupies roughly 16 × 16 around each frame center. |
| Characters/Basic Charakter Actions.png | 96 × 576 | 48 × 48 cells, two columns per animation. Hoe rows 0/1/2/3, axe rows 4/5/6/7, water rows 8/9/10/11. Each group directions down/up/left/right. |
| Characters/Free Chicken Sprites.png | 64 × 32 | 16 × 16 cells. Idle `(0,0)` and `(16,0)`, walk `(0,16)`, `(16,16)`, `(32,16)`, `(48,16)`. |
| Characters/Free Cow Sprites.png | 96 × 64 | 32 × 32 cells, three columns and two rows. |
| Characters/Egg_And_Nest.png | 64 × 16 | 16 × 16 cells. |
| Characters/Tools.png | 96 × 96 | Action tool sprites. |
| Tilesets/Grass.png | 160 × 128 | Solid center `(32,64,16,16)`. Rectangular patch uses x=16/32/48, y=48/64/80 for edge/center positions. |
| Tilesets/Tilled Dirt.png | 128 × 128 | Small soil dot `(0,96,16,16)`, not suitable for a full farm plot. Runtime connected soil center `(16,16,16,16)`; rectangular boundary uses x=0/16/32 and y=0/16/32 with adjacency checks. |
| Tilesets/Water.png | 64 × 16 | Four 16 × 16 animation frames across. |
| Tilesets/Fences.png | 64 × 64 | Horizontal left/middle/right `(16,48)`, `(32,48)`, `(48,48)`. Vertical top/middle/bottom `(0,0)`, `(0,16)`, `(0,32)`. All 16 × 16. |
| Tilesets/Wooden House.png | 112 × 80 | Right-hand columns 4/5/6 form roof shingles. Runtime roof repeats columns `[4,5,5,5,6]` over source rows `[0,1,4]`. The wooden facade, door and windows are drawn below this roof. `(0,64,16,16)` is a gray doorstep, not a door. |
| Tilesets/Hills.png | 96 × 96 | 16 px terrain tiles. |
| Objects/Basic Grass Biom things 1.png | 144 × 80 | Small tree `(0,0,16,32)`; round tree `(16,0,32,32)`; fruit tree `(48,0,32,32)`; bush `(0,64,32,16)`; broad bush `(32,64,48,16)`; rock `(128,16,16,16)`; rock pile `(80,64,16,16)`; sunflower `(128,32,16,32)`. |
| Objects/Basic Plants.png | 112 × 32 | Crop growth sequence x=16/32/48/64, each 16 × 16. Wheat row y=0; leafy crop row y=16. Seed bag x=0 in each row. |
| Objects/Free_Chicken_House.png | 48 × 48 | Whole image. |
| Objects/Paths.png | 64 × 64 | 16 px paving tiles. |
| Objects/Basic Furniture.png | 144 × 96 | Furniture tiles. |
| Objects/Basic tools and meterials.png | 48 × 32 | 16 px item sprites. |
| Objects/Chest.png | 240 × 96 | Chest animations. |
| Objects/Egg item.png | 16 × 16 | Whole image. |
| Objects/Simple Milk and grass item.png | 64 × 16 | 16 px item sprites. |
| Objects/Wood Bridge.png | 80 × 48 | 16 px bridge tiles. |

The terrain and prop regions above were checked against the included Godot TileSet definitions and original PNG dimensions. Player direction/action mapping was cross-checked against the distributed example animations.
