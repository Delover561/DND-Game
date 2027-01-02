extends RefCounted
const Rest = preload("res://core/session/rest_model.gd")
const Inventory = preload("res://core/characters/character_inventory.gd")
const Items = preload("res://core/characters/inventory_actions.gd")
const DamageDice = preload("res://core/session/dice_rules.gd")
const Advancement = preload("res://core/characters/level_advancement.gd")
const Progress = preload("res://core/characters/character_progress.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
const NPC = preload("res://core/session/npc_dialogue.gd")
const Chest = preload("res://core/session/chest_data.gd")
## Pure world-state model. Only the server changes it during a session.
const WIDTH := 24 # Legacy/default canvas dimensions for old saves.
const HEIGHT := 16
const NEW_WIDTH := 40
const NEW_HEIGHT := 30
const MIN_MAP := 12
const MAX_MAP := 100
const MAX_FOOTPRINT := 8
const MAX_ENTITIES := 400
# Base ground size in cells, not sprite height. Can be overridden by the master.
const LARGE_FOOTPRINTS := {
	"house":Vector2i(3,3),"house_rich":Vector2i(3,3),"tavern":Vector2i(4,3),
	"forge":Vector2i(3,3),"cabin":Vector2i(3,2),"windmill":Vector2i(3,3),
	"chapel":Vector2i(3,3),"ruined_house":Vector2i(3,3),"tent":Vector2i(2,2),
	"banquet_table":Vector2i(3,2),"table":Vector2i(2,1),"round_table":Vector2i(2,2),
	"bed":Vector2i(2,1),"bench":Vector2i(2,1),"stone_bench":Vector2i(2,1),
	"bar_counter":Vector2i(2,1),"workbench":Vector2i(2,1),"fountain":Vector2i(2,2),
	"wagon":Vector2i(3,2),"market_stall":Vector2i(2,2),"bridge":Vector2i(3,2),
	"well":Vector2i(2,2),"trough":Vector2i(2,1),"stone_wall":Vector2i(2,1),
	"palisade":Vector2i(2,1),"fence":Vector2i(2,1),"stone_gate":Vector2i(2,1),
	"wood_gate":Vector2i(2,1),"watchtower":Vector2i(2,2),"barricade":Vector2i(2,1),
	"sandbags":Vector2i(2,1),"spikes":Vector2i(2,1),"battlement":Vector2i(2,1),
	"cage":Vector2i(2,2),"sarcophagus":Vector2i(2,1),"dungeon_stairs":Vector2i(2,2),
	"cliff":Vector2i(3,2),"pond":Vector2i(3,3),"stream":Vector2i(3,2),
	"marsh":Vector2i(2,2),"portal":Vector2i(2,1),"rune_circle":Vector2i(2,2),
	"fallen_log":Vector2i(2,1),"boulder":Vector2i(2,1),"enchanted_altar":Vector2i(2,1),
	"bear":Vector2i(2,2),
	"giant_spider":Vector2i(2,2),
	"troll":Vector2i(2,2),
	"boss_dark_knight":Vector2i(2,2),
	"boss_ogre":Vector2i(2,2),
	"boss_lich":Vector2i(2,2),
	"boss_minotaur":Vector2i(2,2),
	"boss_colossus":Vector2i(3,3),
	"boss_spider_queen":Vector2i(3,3),
	"boss_tree_guardian":Vector2i(3,3),
	"boss_hydra":Vector2i(3,3),
	"boss_dragon":Vector2i(4,4)
}
const CATALOG := {
	"warrior":{"name":"Воин","sprite":0,"kind":"creature","hp":12,"ac":16,"team":"ally","category":"heroes"},
	"mage":{"name":"Маг","sprite":1,"kind":"creature","hp":8,"ac":11,"team":"ally","category":"heroes"},
	"cleric":{"name":"Жрец","sprite":2,"kind":"creature","hp":10,"ac":15,"team":"ally","category":"heroes"},
	"rogue":{"name":"Следопыт","sprite":3,"kind":"creature","hp":10,"ac":12,"team":"ally","category":"heroes"},
	"goblin":{"name":"Гоблин","sprite":4,"kind":"creature","hp":7,"ac":13,"team":"enemy","category":"humanoids"},
	"orc":{"name":"Орк","sprite":5,"kind":"creature","hp":15,"ac":13,"team":"enemy","category":"humanoids"},
	"wolf":{"name":"Волк","sprite":6,"kind":"creature","hp":11,"ac":13,"team":"enemy","category":"beasts"},
	"guard":{"name":"Стражник","sprite":7,"kind":"creature","hp":11,"ac":16,"team":"neutral","category":"villagers"},
	"chest":{"name":"Деревянный сундук","sprite":8,"kind":"object","scale":0.85,"category":"storage"},
	"table":{"name":"Прямоугольный стол","sprite":9,"kind":"object","scale":1.4,"category":"furniture"},
	"house":{"name":"Дом крестьянина","sprite":10,"kind":"object","scale":3.4,"category":"buildings"},
	"tree":{"name":"Дуб","sprite":11,"kind":"object","scale":2.4,"category":"vegetation"},
	"barrel":{"name":"Бочка","sprite":12,"kind":"object","scale":0.75,"category":"storage"},
	"well":{"name":"Колодец","sprite":13,"kind":"object","scale":1.5,"category":"decor"},
	"merchant":{"name":"Торговец","sprite":14,"kind":"creature","hp":8,"ac":10,"team":"neutral","category":"villagers"},
	"skeleton":{"name":"Скелет","sprite":15,"kind":"creature","hp":13,"ac":13,"team":"enemy","category":"undead"},
	"house_rich":{"name":"Богатый дом","sprite":0,"atlas":"build_furn","columns":4,"kind":"object","scale":3.65,"category":"buildings","region":Rect2(14,11,286,299),"margin":Rect2(21,14,42,29),"ground":[Vector2(0.5,0.8851),Vector2(0.3226,0.1003)]},
	"tavern":{"name":"Таверна","sprite":1,"atlas":"build_furn","columns":4,"kind":"object","scale":3.8,"category":"buildings","region":Rect2(319,13,305,294),"margin":Rect2(15,20,30,41),"ground":[Vector2(0.5,0.8684),Vector2(0.3369,0.0965)]},
	"forge":{"name":"Кузница","sprite":2,"atlas":"build_furn","columns":4,"kind":"object","scale":3.4,"category":"buildings","region":Rect2(640,14,313,296),"margin":Rect2(15,24,31,48),"ground":[Vector2(0.5,0.8615),Vector2(0.3367,0.0947)]},
	"cabin":{"name":"Лесная хижина","sprite":3,"atlas":"build_furn","columns":4,"kind":"object","scale":2.8,"category":"buildings","region":Rect2(990,58,260,247),"margin":Rect2(13,19,26,39),"ground":[Vector2(0.5,0.8596),Vector2(0.3364,0.0950)]},
	"windmill":{"name":"Мельница","sprite":4,"atlas":"build_furn","columns":4,"kind":"object","scale":3.8,"category":"buildings","region":Rect2(29,315,242,304),"margin":Rect2(46,15,92,30),"ground":[Vector2(0.5,0.8861),Vector2(0.2681,0.1001)]},
	"chapel":{"name":"Часовня","sprite":5,"atlas":"build_furn","columns":4,"kind":"object","scale":3.6,"category":"buildings","region":Rect2(340,313,285,308),"margin":Rect2(26,15,53,30),"ground":[Vector2(0.5,0.8867),Vector2(0.3120,0.1002)]},
	"ruined_house":{"name":"Разрушенный дом","sprite":6,"atlas":"build_furn","columns":4,"kind":"object","scale":3.6,"category":"buildings","region":Rect2(643,358,296,251),"margin":Rect2(14,37,29,74),"ground":[Vector2(0.5,0.8169),Vector2(0.3370,0.0850)]},
	"round_table":{"name":"Круглый стол","sprite":7,"atlas":"build_furn","columns":4,"kind":"object","scale":1.45,"category":"furniture","region":Rect2(969,378,272,238),"margin":Rect2(13,30,27,61),"ground":[Vector2(0.5,0.8263),Vector2(0.3366,0.0876)]},
	"banquet_table":{"name":"Пиршественный стол","sprite":8,"atlas":"build_furn","columns":4,"kind":"object","scale":2.4,"category":"furniture","region":Rect2(17,640,309,275),"margin":Rect2(15,32,30,64),"ground":[Vector2(0.5,0.8368),Vector2(0.4011,0.1000)]},
	"small_table":{"name":"Маленький стол","sprite":9,"atlas":"build_furn","columns":4,"kind":"object","scale":1.0,"category":"furniture","region":Rect2(349,663,263,252),"margin":Rect2(13,18,26,37),"ground":[Vector2(0.5,0.8639),Vector2(0.3367,0.0959)]},
	"chair":{"name":"Стул","sprite":10,"atlas":"build_furn","columns":4,"kind":"object","scale":0.95,"category":"furniture","region":Rect2(694,633,191,289),"margin":Rect2(63,14,126,28),"ground":[Vector2(0.5,0.8864),Vector2(0.2229,0.1003)]},
	"high_chair":{"name":"Резной стул","sprite":11,"atlas":"build_furn","columns":4,"kind":"object","scale":1.1,"category":"furniture","region":Rect2(1008,626,191,300),"margin":Rect2(69,15,139,30),"ground":[Vector2(0.5,0.8855),Vector2(0.2142,0.1000)]},
	"stool":{"name":"Табурет","sprite":12,"atlas":"build_furn","columns":4,"kind":"object","scale":0.7,"category":"furniture","region":Rect2(52,984,202,247),"margin":Rect2(34,12,69,24),"ground":[Vector2(0.5,0.8846),Vector2(0.2758,0.1003)]},
	"bench":{"name":"Скамья","sprite":13,"atlas":"build_furn","columns":4,"kind":"object","scale":1.4,"category":"furniture","region":Rect2(319,1002,304,212),"margin":Rect2(15,61,30,122),"ground":[Vector2(0.5,0.7484),Vector2(0.4005,0.1000)]},
	"throne":{"name":"Трон","sprite":14,"atlas":"build_furn","columns":4,"kind":"object","scale":1.55,"category":"furniture","region":Rect2(675,930,201,306),"margin":Rect2(67,15,135,30),"ground":[Vector2(0.5,0.8864),Vector2(0.2213,0.1002)]},
	"bed":{"name":"Кровать","sprite":15,"atlas":"build_furn","columns":4,"kind":"object","scale":1.7,"category":"furniture","region":Rect2(955,945,292,289),"margin":Rect2(14,16,29,32),"ground":[Vector2(0.5,0.8808),Vector2(0.3366,0.0990)]},
	"cupboard":{"name":"Шкаф","sprite":0,"atlas":"furn_veg","columns":4,"kind":"object","scale":1.7,"category":"furniture","region":Rect2(62,5,204,312),"margin":Rect2(69,15,139,31),"ground":[Vector2(0.5,0.8846),Vector2(0.2201,0.1001)]},
	"bookshelf":{"name":"Книжный шкаф","sprite":1,"atlas":"furn_veg","columns":4,"kind":"object","scale":1.7,"category":"furniture","region":Rect2(353,9,235,304),"margin":Rect2(49,15,99,30),"ground":[Vector2(0.5,0.8861),Vector2(0.2603,0.1001)]},
	"bar_counter":{"name":"Барная стойка","sprite":2,"atlas":"furn_veg","columns":4,"kind":"object","scale":2.0,"category":"furniture","region":Rect2(626,71,287,242),"margin":Rect2(14,36,28,73),"ground":[Vector2(0.5,0.8130),Vector2(0.3371,0.0845)]},
	"workbench":{"name":"Верстак","sprite":3,"atlas":"furn_veg","columns":4,"kind":"object","scale":1.6,"category":"furniture","region":Rect2(942,71,303,237),"margin":Rect2(15,48,30,96),"ground":[Vector2(0.5,0.7868),Vector2(0.3367,0.0783)]},
	"birch":{"name":"Берёза","sprite":4,"atlas":"furn_veg","columns":4,"kind":"object","scale":2.65,"category":"vegetation","region":Rect2(42,318,238,314),"margin":Rect2(53,15,107,31),"ground":[Vector2(0.5,0.9099),Vector2(0.1480,0.0801)]},
	"pine":{"name":"Сосна","sprite":5,"atlas":"furn_veg","columns":4,"kind":"object","scale":2.9,"category":"vegetation","region":Rect2(347,319,234,313),"margin":Rect2(55,15,110,31),"ground":[Vector2(0.5,0.9098),Vector2(0.1460,0.0801)]},
	"willow":{"name":"Ива","sprite":6,"atlas":"furn_veg","columns":4,"kind":"object","scale":3.1,"category":"vegetation","region":Rect2(629,327,285,302),"margin":Rect2(23,15,47,30),"ground":[Vector2(0.5,0.9108),Vector2(0.1842,0.0800)]},
	"dead_tree":{"name":"Сухое дерево","sprite":7,"atlas":"furn_veg","columns":4,"kind":"object","scale":2.4,"category":"vegetation","region":Rect2(944,322,288,309),"margin":Rect2(25,15,51,30),"ground":[Vector2(0.5,0.9119),Vector2(0.1823,0.0802)]},
	"shrub":{"name":"Куст","sprite":8,"atlas":"furn_veg","columns":4,"kind":"object","scale":1.1,"category":"vegetation","region":Rect2(19,664,281,251),"margin":Rect2(14,29,28,58),"ground":[Vector2(0.5,0.8614),Vector2(0.3365,0.0894)]},
	"flower_shrub":{"name":"Цветущий куст","sprite":9,"atlas":"furn_veg","columns":4,"kind":"object","scale":1.15,"category":"vegetation","region":Rect2(320,659,284,256),"margin":Rect2(14,28,28,56),"ground":[Vector2(0.5,0.8656),Vector2(0.3368,0.0903)]},
	"berry_shrub":{"name":"Ягодный куст","sprite":10,"atlas":"furn_veg","columns":4,"kind":"object","scale":1.1,"category":"vegetation","region":Rect2(623,661,293,252),"margin":Rect2(14,35,29,70),"ground":[Vector2(0.5,0.8470),Vector2(0.3367,0.0861)]},
	"tall_grass":{"name":"Высокая трава","sprite":11,"atlas":"furn_veg","columns":4,"kind":"object","scale":0.8,"category":"vegetation","region":Rect2(945,698,285,218),"margin":Rect2(14,47,28,95),"ground":[Vector2(0.5,0.8021),Vector2(0.3369,0.0766)]},
	"wheat":{"name":"Пшеничные колосья","sprite":12,"atlas":"furn_veg","columns":4,"kind":"object","scale":0.95,"category":"vegetation","region":Rect2(17,951,269,283),"margin":Rect2(21,14,42,28),"ground":[Vector2(0.5,0.9103),Vector2(0.3200,0.1001)]},
	"fern":{"name":"Папоротник","sprite":13,"atlas":"furn_veg","columns":4,"kind":"object","scale":0.85,"category":"vegetation","region":Rect2(315,963,296,271),"margin":Rect2(14,27,29,54),"ground":[Vector2(0.5,0.8727),Vector2(0.3370,0.0917)]},
	"wildflowers":{"name":"Полевые цветы","sprite":14,"atlas":"furn_veg","columns":4,"kind":"object","scale":0.65,"category":"vegetation","region":Rect2(624,953,293,277),"margin":Rect2(14,22,29,45),"ground":[Vector2(0.5,0.8843),Vector2(0.3367,0.0946)]},
	"mushrooms":{"name":"Грибы","sprite":15,"atlas":"furn_veg","columns":4,"kind":"object","scale":0.55,"category":"vegetation","region":Rect2(951,983,265,247),"margin":Rect2(13,22,26,44),"ground":[Vector2(0.5,0.8791),Vector2(0.3369,0.0934)]},
	"stump":{"name":"Пень","sprite":0,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.8,"category":"vegetation","region":Rect2(12,44,295,249),"margin":Rect2(14,37,29,75),"ground":[Vector2(0.5,0.8385),Vector2(0.3369,0.0845)]},
	"fallen_log":{"name":"Поваленное дерево","sprite":1,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":1.7,"category":"vegetation","region":Rect2(328,50,299,237),"margin":Rect2(14,45,29,91),"ground":[Vector2(0.5,0.8156),Vector2(0.4011,0.1000)]},
	"groundcover":{"name":"Листва","sprite":2,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.65,"category":"vegetation","region":Rect2(640,87,298,199),"margin":Rect2(14,64,29,128),"ground":[Vector2(0.5,0.5304),Vector2(0.3372,0.0669)],"flat":true},
	"iron_chest":{"name":"Железный сундук","sprite":3,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.95,"category":"storage","region":Rect2(965,45,277,248),"margin":Rect2(13,28,27,56),"ground":[Vector2(0.5,0.8380),Vector2(0.3371,0.0897)]},
	"lockbox":{"name":"Шкатулка","sprite":4,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.55,"category":"storage","region":Rect2(43,365,238,217),"margin":Rect2(11,22,23,44),"ground":[Vector2(0.5,0.8442),Vector2(0.3374,0.0915)]},
	"crate":{"name":"Ящик","sprite":5,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.85,"category":"storage","region":Rect2(341,324,267,273),"margin":Rect2(16,13,33,27),"ground":[Vector2(0.5,0.8833),Vector2(0.3293,0.1001)]},
	"sacks":{"name":"Мешки","sprite":6,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.9,"category":"storage","region":Rect2(636,340,305,252),"margin":Rect2(15,41,30,83),"ground":[Vector2(0.5,0.8057),Vector2(0.3369,0.0827)]},
	"basket":{"name":"Корзина","sprite":7,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.65,"category":"storage","region":Rect2(981,328,250,269),"margin":Rect2(22,13,45,26),"ground":[Vector2(0.5,0.8858),Vector2(0.3136,0.1003)]},
	"jar":{"name":"Кувшин","sprite":8,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":0.7,"category":"storage","region":Rect2(43,626,235,289),"margin":Rect2(41,14,82,28),"ground":[Vector2(0.5,0.8864),Vector2(0.2743,0.1003)]},
	"fountain":{"name":"Фонтан","sprite":9,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":2.0,"category":"decor","region":Rect2(331,608,285,307),"margin":Rect2(26,15,52,30),"ground":[Vector2(0.5,0.8866),Vector2(0.3129,0.1002)]},
	"statue":{"name":"Статуя рыцаря","sprite":10,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":1.85,"category":"decor","region":Rect2(702,602,174,321),"margin":Rect2(89,16,179,32),"ground":[Vector2(0.5,0.8862),Vector2(0.1058,0.0800)]},
	"wagon":{"name":"Телега","sprite":11,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":2.3,"category":"decor","region":Rect2(950,638,301,261),"margin":Rect2(15,35,30,70),"ground":[Vector2(0.5,0.8252),Vector2(0.3365,0.0867)]},
	"tent":{"name":"Палатка","sprite":12,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":2.1,"category":"decor","region":Rect2(10,944,304,282),"margin":Rect2(15,26,30,52),"ground":[Vector2(0.5,0.8532),Vector2(0.3368,0.0929)]},
	"market_stall":{"name":"Рыночный прилавок","sprite":13,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":2.25,"category":"decor","region":Rect2(329,934,290,291),"margin":Rect2(15,14,30,29),"ground":[Vector2(0.5,0.8838),Vector2(0.3353,0.1000)]},
	"signpost":{"name":"Указатель","sprite":14,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":1.2,"category":"decor","region":Rect2(695,932,191,298),"margin":Rect2(68,14,136,29),"ground":[Vector2(0.5,0.8850),Vector2(0.1253,0.0802)]},
	"stone_bench":{"name":"Каменная скамья","sprite":15,"atlas":"veg_store_decor","columns":4,"kind":"object","scale":1.3,"category":"decor","region":Rect2(953,989,302,227),"margin":Rect2(15,52,30,105),"ground":[Vector2(0.5,0.7713),Vector2(0.4002,0.1000)]},
	"trough":{"name":"Корыто","sprite":0,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.35,"category":"decor","region":Rect2(26,69,285,227),"margin":Rect2(14,43,28,86),"ground":[Vector2(0.5,0.7930),Vector2(0.3369,0.0798)]},
	"ladder":{"name":"Лестница","sprite":1,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.5,"category":"decor","region":Rect2(383,7,181,303),"margin":Rect2(76,15,152,30),"ground":[Vector2(0.5,0.8859),Vector2(0.2011,0.1001)]},
	"bridge":{"name":"Мостик","sprite":2,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":2.4,"category":"decor","region":Rect2(641,56,299,241),"margin":Rect2(14,43,29,87),"ground":[Vector2(0.5,0.7967),Vector2(0.4011,0.1000)]},
	"noticeboard":{"name":"Доска объявлений","sprite":3,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.45,"category":"decor","region":Rect2(983,7,248,304),"margin":Rect2(43,15,86,30),"ground":[Vector2(0.5,0.8861),Vector2(0.2747,0.1001)]},
	"torch":{"name":"Факел","sprite":4,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":0.95,"category":"lighting","region":Rect2(111,317,95,302),"margin":Rect2(118,15,237,30),"ground":[Vector2(0.5,0.9108),Vector2(0.0614,0.0800)]},
	"campfire":{"name":"Костёр","sprite":5,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.05,"category":"lighting","region":Rect2(340,364,265,243),"margin":Rect2(13,24,26,48),"ground":[Vector2(0.5,0.8722),Vector2(0.3369,0.0919)]},
	"brazier":{"name":"Жаровня","sprite":6,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.1,"category":"lighting","region":Rect2(693,322,186,296),"margin":Rect2(69,14,139,29),"ground":[Vector2(0.5,0.9096),Vector2(0.2118,0.1002)]},
	"lamp_post":{"name":"Фонарь на столбе","sprite":7,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.65,"category":"lighting","region":Rect2(1018,322,180,294),"margin":Rect2(71,14,143,29),"ground":[Vector2(0.5,0.9093),Vector2(0.1196,0.0801)]},
	"candles":{"name":"Свечи","sprite":8,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":0.55,"category":"lighting","region":Rect2(41,647,236,263),"margin":Rect2(26,13,53,26),"ground":[Vector2(0.5,0.9096),Vector2(0.3021,0.1001)]},
	"candelabrum":{"name":"Канделябр","sprite":9,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.0,"category":"lighting","region":Rect2(377,628,191,298),"margin":Rect2(68,14,136,29),"ground":[Vector2(0.5,0.9100),Vector2(0.2161,0.1002)]},
	"lantern":{"name":"Подвесной фонарь","sprite":10,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.55,"category":"lighting","region":Rect2(667,629,192,297),"margin":Rect2(67,14,134,29),"ground":[Vector2(0.5,0.9098),Vector2(0.1264,0.0802)]},
	"crystal_lamp":{"name":"Кристальный светильник","sprite":11,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.35,"category":"lighting","region":Rect2(1026,630,162,297),"margin":Rect2(82,14,164,29),"ground":[Vector2(0.5,0.9098),Vector2(0.1839,0.1002)]},
	"stone_wall":{"name":"Каменная стена","sprite":12,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":2.0,"category":"fortifications","region":Rect2(23,947,275,287),"margin":Rect2(20,14,40,28),"ground":[Vector2(0.5,0.8860),Vector2(0.3841,0.1002)]},
	"palisade":{"name":"Частокол","sprite":13,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":2.0,"category":"fortifications","region":Rect2(345,937,251,298),"margin":Rect2(38,14,76,29),"ground":[Vector2(0.5,0.8850),Vector2(0.3377,0.1002)]},
	"fence":{"name":"Забор","sprite":14,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":1.7,"category":"fortifications","region":Rect2(650,958,284,270),"margin":Rect2(14,21,28,42),"ground":[Vector2(0.5,0.8631),Vector2(0.4005,0.1000)]},
	"stone_gate":{"name":"Каменные ворота","sprite":15,"atlas":"decor_light_fort","columns":4,"kind":"object","scale":2.5,"category":"fortifications","region":Rect2(968,937,275,302),"margin":Rect2(28,15,57,30),"ground":[Vector2(0.5,0.8858),Vector2(0.3065,0.1001)]},
	"wood_gate":{"name":"Деревянные ворота","sprite":0,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":2.15,"category":"fortifications","region":Rect2(14,34,287,284),"margin":Rect2(14,15,28,31),"ground":[Vector2(0.5,0.8797),Vector2(0.3371,0.0992)]},
	"watchtower":{"name":"Сторожевая башня","sprite":1,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":3.5,"category":"fortifications","region":Rect2(365,8,211,311),"margin":Rect2(65,15,131,31),"ground":[Vector2(0.5,0.8844),Vector2(0.1324,0.0800)]},
	"barricade":{"name":"Баррикада","sprite":2,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.65,"category":"fortifications","region":Rect2(643,62,292,250),"margin":Rect2(14,35,29,71),"ground":[Vector2(0.5,0.8185),Vector2(0.3366,0.0857)]},
	"sandbags":{"name":"Мешки укрепления","sprite":3,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.5,"category":"fortifications","region":Rect2(946,113,303,188),"margin":Rect2(15,72,30,145),"ground":[Vector2(0.5,0.7118),Vector2(0.3367,0.0621)]},
	"spikes":{"name":"Рогатка","sprite":4,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.65,"category":"fortifications","region":Rect2(15,362,285,257),"margin":Rect2(14,28,28,56),"ground":[Vector2(0.5,0.8410),Vector2(0.3369,0.0903)]},
	"battlement":{"name":"Зубчатая стена","sprite":5,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":2.2,"category":"fortifications","region":Rect2(322,341,296,278),"margin":Rect2(14,23,29,47),"ground":[Vector2(0.5,0.8569),Vector2(0.4007,0.1000)]},
	"prison_gate":{"name":"Тюремная решётка","sprite":6,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.7,"category":"dungeons","region":Rect2(655,333,250,290),"margin":Rect2(34,14,69,29),"ground":[Vector2(0.5,0.8836),Vector2(0.2900,0.1000)]},
	"cage":{"name":"Клетка","sprite":7,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.65,"category":"dungeons","region":Rect2(977,333,247,290),"margin":Rect2(36,14,72,29),"ground":[Vector2(0.5,0.8836),Vector2(0.2865,0.1000)]},
	"sarcophagus":{"name":"Саркофаг","sprite":8,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.6,"category":"dungeons","region":Rect2(6,672,301,257),"margin":Rect2(15,37,30,74),"ground":[Vector2(0.5,0.8192),Vector2(0.3365,0.0854)]},
	"dark_altar":{"name":"Тёмный алтарь","sprite":9,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.6,"category":"dungeons","region":Rect2(324,646,294,293),"margin":Rect2(14,15,29,30),"ground":[Vector2(0.5,0.8843),Vector2(0.3368,0.0998)]},
	"spike_trap":{"name":"Ловушка с шипами","sprite":10,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.1,"category":"dungeons","region":Rect2(633,684,308,239),"margin":Rect2(15,49,30,99),"ground":[Vector2(0.5,0.7832),Vector2(0.3372,0.0778)]},
	"pressure_plate":{"name":"Нажимная плита","sprite":11,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":0.95,"category":"dungeons","region":Rect2(950,697,299,221),"margin":Rect2(14,53,29,107),"ground":[Vector2(0.5,0.5322),Vector2(0.3373,0.0741)],"flat":true},
	"chains":{"name":"Цепи","sprite":12,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.45,"category":"dungeons","region":Rect2(9,952,288,294),"margin":Rect2(17,14,35,29),"ground":[Vector2(0.5,0.8843),Vector2(0.3299,0.1001)]},
	"bones":{"name":"Груда костей","sprite":13,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":0.85,"category":"dungeons","region":Rect2(326,1015,290,219),"margin":Rect2(14,50,29,100),"ground":[Vector2(0.5,0.5343),Vector2(0.3364,0.0755)],"flat":true},
	"dungeon_stairs":{"name":"Ступени","sprite":14,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.5,"category":"dungeons","region":Rect2(641,950,292,294),"margin":Rect2(15,14,31,29),"ground":[Vector2(0.5,0.8843),Vector2(0.3345,0.1001)]},
	"dungeon_door":{"name":"Дверь подземелья","sprite":15,"atlas":"fort_dungeon","columns":4,"kind":"object","scale":1.8,"category":"dungeons","region":Rect2(970,945,252,300),"margin":Rect2(39,15,78,30),"ground":[Vector2(0.5,0.8855),Vector2(0.2825,0.1000)]},
	"boulder":{"name":"Валун","sprite":0,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.5,"category":"nature","region":Rect2(11,32,293,274),"margin":Rect2(14,24,29,48),"ground":[Vector2(0.5,0.8811),Vector2(0.3367,0.0936)]},
	"stones":{"name":"Кучка камней","sprite":1,"atlas":"nature_magic","columns":4,"kind":"object","scale":0.75,"category":"nature","region":Rect2(327,125,270,167),"margin":Rect2(13,65,27,130),"ground":[Vector2(0.5,0.7360),Vector2(0.3364,0.0619)]},
	"cliff":{"name":"Скала","sprite":2,"atlas":"nature_magic","columns":4,"kind":"object","scale":2.45,"category":"nature","region":Rect2(620,18,299,285),"margin":Rect2(14,21,29,43),"ground":[Vector2(0.5,0.8888),Vector2(0.3373,0.0956)]},
	"pond":{"name":"Пруд","sprite":3,"atlas":"nature_magic","columns":4,"kind":"object","scale":2.6,"category":"nature","region":Rect2(932,87,304,213),"margin":Rect2(15,60,30,121),"ground":[Vector2(0.5,0.5304),Vector2(0.3368,0.0701)],"flat":true},
	"stream":{"name":"Ручей","sprite":4,"atlas":"nature_magic","columns":4,"kind":"object","scale":2.65,"category":"nature","region":Rect2(8,336,292,276),"margin":Rect2(14,22,29,45),"ground":[Vector2(0.5,0.5414),Vector2(0.3366,0.0946)],"flat":true},
	"marsh":{"name":"Болотная кочка","sprite":5,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.5,"category":"nature","region":Rect2(319,327,284,285),"margin":Rect2(14,14,29,28),"ground":[Vector2(0.5,0.5455),Vector2(0.3357,0.1002)],"flat":true},
	"sand_mound":{"name":"Песчаный холм","sprite":6,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.4,"category":"nature","region":Rect2(618,420,306,174),"margin":Rect2(15,81,30,162),"ground":[Vector2(0.5,0.5259),Vector2(0.3370,0.0570)],"flat":true},
	"branch":{"name":"Ветка","sprite":7,"atlas":"nature_magic","columns":4,"kind":"object","scale":0.85,"category":"nature","region":Rect2(929,394,308,210),"margin":Rect2(15,64,30,128),"ground":[Vector2(0.5,0.7668),Vector2(0.3372,0.0683)]},
	"mossy_stone":{"name":"Камень со мхом","sprite":8,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.1,"category":"nature","region":Rect2(6,689,289,215),"margin":Rect2(14,51,28,102),"ground":[Vector2(0.5,0.7947),Vector2(0.3373,0.0746)]},
	"puddle":{"name":"Лужа","sprite":9,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.05,"category":"nature","region":Rect2(315,699,299,200),"margin":Rect2(14,64,29,128),"ground":[Vector2(0.5,0.5305),Vector2(0.3373,0.0671)],"flat":true},
	"portal":{"name":"Портал","sprite":10,"atlas":"nature_magic","columns":4,"kind":"object","scale":2.0,"category":"magic","region":Rect2(638,618,261,297),"margin":Rect2(32,14,65,29),"ground":[Vector2(0.5,0.9098),Vector2(0.2962,0.1002)]},
	"rune_circle":{"name":"Круг рун","sprite":11,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.7,"category":"magic","region":Rect2(929,701,314,212),"margin":Rect2(15,66,31,133),"ground":[Vector2(0.5,0.5293),Vector2(0.3368,0.0676)],"flat":true},
	"crystal_cluster":{"name":"Гроздь кристаллов","sprite":12,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.15,"category":"magic","region":Rect2(9,941,271,304),"margin":Rect2(31,15,63,30),"ground":[Vector2(0.5,0.9111),Vector2(0.3002,0.1001)]},
	"floating_crystal":{"name":"Кристалл на пьедестале","sprite":13,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.45,"category":"magic","region":Rect2(324,942,262,305),"margin":Rect2(36,15,73,30),"ground":[Vector2(0.5,0.9113),Vector2(0.2894,0.1001)]},
	"obelisk":{"name":"Магический обелиск","sprite":14,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.9,"category":"magic","region":Rect2(655,926,229,324),"margin":Rect2(63,16,127,32),"ground":[Vector2(0.5,0.9116),Vector2(0.1380,0.0801)]},
	"enchanted_altar":{"name":"Зачарованный алтарь","sprite":15,"atlas":"nature_magic","columns":4,"kind":"object","scale":1.65,"category":"magic","region":Rect2(935,977,304,271),"margin":Rect2(15,31,30,63),"ground":[Vector2(0.5,0.8602),Vector2(0.3368,0.0893)]},
	"cauldron":{"name":"Магический котёл","sprite":0,"atlas":"magic_extra","columns":2,"kind":"object","scale":1.2,"category":"magic","region":Rect2(108,0,443,561),"margin":Rect2(87,28,174,56),"ground":[Vector2(0.5,0.9148),Vector2(0.2657,0.1000)]},
	"ward":{"name":"Защитная печать","sprite":1,"atlas":"magic_extra","columns":2,"kind":"object","scale":1.3,"category":"magic","region":Rect2(718,70,437,500),"margin":Rect2(56,25,113,50),"ground":[Vector2(0.5,0.9141),Vector2(0.2940,0.1000)]},
	"bandit":{"name":"Разбойник","sprite":0,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":11,"ac":12,"team":"enemy","scale":1.35,"category":"humanoids","region":Rect2(102,11,208,402),"margin":Rect2(117,20,234,40),"ground":[Vector2(0.3552,0.9130),Vector2(0.1318,0.1000)]},
	"cultist":{"name":"Культист","sprite":1,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":12,"ac":12,"team":"enemy","scale":1.35,"category":"humanoids","region":Rect2(485,8,306,403),"margin":Rect2(68,20,137,40),"ground":[Vector2(0.4153,0.9131),Vector2(0.1934,0.1000)]},
	"villager":{"name":"Крестьянин","sprite":2,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":5,"ac":10,"team":"neutral","scale":1.25,"category":"villagers","region":Rect2(963,11,177,401),"margin":Rect2(132,20,264,40),"ground":[Vector2(0.3832,0.9128),Vector2(0.1200,0.1000)]},
	"bear":{"name":"Медведь","sprite":3,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":34,"ac":13,"team":"enemy","scale":2.1,"category":"beasts","region":Rect2(22,435,374,366),"margin":Rect2(18,22,37,45),"ground":[Vector2(0.5109,0.9017),Vector2(0.3640,0.1400)]},
	"boar":{"name":"Кабан","sprite":4,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":14,"ac":12,"team":"enemy","scale":1.35,"category":"beasts","region":Rect2(470,445,338,345),"margin":Rect2(20,17,41,34),"ground":[Vector2(0.5277,0.9122),Vector2(0.3567,0.1000)]},
	"zombie":{"name":"Зомби","sprite":5,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":22,"ac":8,"team":"enemy","scale":1.35,"category":"undead","region":Rect2(933,419,258,391),"margin":Rect2(86,19,172,39),"ground":[Vector2(0.3302,0.9115),Vector2(0.1680,0.1000)]},
	"ghost":{"name":"Призрак","sprite":6,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":35,"ac":12,"team":"enemy","scale":1.5,"category":"undead","region":Rect2(45,825,331,408),"margin":Rect2(58,20,117,40),"ground":[Vector2(0.4643,0.9137),Vector2(0.2069,0.1000)]},
	"giant_spider":{"name":"Гигантский паук","sprite":7,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":26,"ac":14,"team":"enemy","scale":2.15,"category":"monsters","region":Rect2(426,872,389,347),"margin":Rect2(19,40,38,80),"ground":[Vector2(0.2693,0.8643),Vector2(0.3644,0.1400)]},
	"troll":{"name":"Тролль","sprite":8,"atlas":"creatures_expansion","columns":3,"kind":"creature","hp":65,"ac":15,"team":"enemy","scale":2.3,"category":"monsters","region":Rect2(861,817,373,416),"margin":Rect2(42,20,84,41),"ground":[Vector2(0.3829,0.9125),Vector2(0.2285,0.1400)]},
	"boss_dark_knight":{"name":"Чёрный рыцарь","sprite":0,"atlas":"bosses","columns":3,"kind":"creature","hp":95,"ac":19,"team":"enemy","scale":2.2,"category":"bosses","region":Rect2(29,7,349,388),"margin":Rect2(38,19,77,38),"ground":[Vector2(0.5152,0.9134),Vector2(0.2294,0.1400)]},
	"boss_ogre":{"name":"Вождь огров","sprite":1,"atlas":"bosses","columns":3,"kind":"creature","hp":85,"ac":14,"team":"enemy","scale":2.3,"category":"bosses","region":Rect2(445,13,355,382),"margin":Rect2(32,19,65,38),"ground":[Vector2(0.5411,0.9126),Vector2(0.2367,0.1400)]},
	"boss_lich":{"name":"Король-лич","sprite":2,"atlas":"bosses","columns":3,"kind":"creature","hp":110,"ac":17,"team":"enemy","scale":2.2,"category":"bosses","region":Rect2(883,0,338,397),"margin":Rect2(49,19,98,39),"ground":[Vector2(0.5388,0.9122),Vector2(0.2171,0.1400)]},
	"boss_minotaur":{"name":"Вождь минотавров","sprite":3,"atlas":"bosses","columns":3,"kind":"creature","hp":100,"ac":16,"team":"enemy","scale":2.35,"category":"bosses","region":Rect2(36,404,359,404),"margin":Rect2(42,20,85,40),"ground":[Vector2(0.4342,0.9132),Vector2(0.2264,0.1400)]},
	"boss_colossus":{"name":"Каменный колосс","sprite":4,"atlas":"bosses","columns":3,"kind":"creature","hp":150,"ac":19,"team":"enemy","scale":3.3,"category":"bosses","region":Rect2(446,404,362,406),"margin":Rect2(42,20,84,40),"ground":[Vector2(0.5243,0.9134),Vector2(0.2273,0.1400)]},
	"boss_spider_queen":{"name":"Королева пауков","sprite":5,"atlas":"bosses","columns":3,"kind":"creature","hp":120,"ac":16,"team":"enemy","scale":3.25,"category":"bosses","region":Rect2(845,444,409,349),"margin":Rect2(20,50,40,100),"ground":[Vector2(0.5091,0.8470),Vector2(0.3644,0.1400)]},
	"boss_tree_guardian":{"name":"Древень-хранитель","sprite":6,"atlas":"bosses","columns":3,"kind":"creature","hp":140,"ac":17,"team":"enemy","scale":3.4,"category":"bosses","region":Rect2(13,812,356,418),"margin":Rect2(51,20,103,41),"ground":[Vector2(0.5299,0.9127),Vector2(0.2172,0.1400)]},
	"boss_hydra":{"name":"Трёхглавая гидра","sprite":7,"atlas":"bosses","columns":3,"kind":"creature","hp":170,"ac":18,"team":"enemy","scale":3.5,"category":"bosses","region":Rect2(420,818,412,409),"margin":Rect2(20,22,41,44),"ground":[Vector2(0.4898,0.9098),Vector2(0.3638,0.1400)]},
	"boss_dragon":{"name":"Алый дракон","sprite":8,"atlas":"bosses","columns":3,"kind":"creature","hp":230,"ac":20,"team":"enemy","scale":4.0,"category":"bosses","region":Rect2(849,811,405,415),"margin":Rect2(25,20,51,41),"ground":[Vector2(0.6055,0.9124),Vector2(0.3553,0.1400)]}
}
const OBJECT_CATEGORIES := [
	{"id":"buildings","name":"Дома","icon":"house"},
	{"id":"furniture","name":"Мебель","icon":"table"},
	{"id":"vegetation","name":"Растительность","icon":"tree"},
	{"id":"storage","name":"Хранилища","icon":"chest"},
	{"id":"decor","name":"Декорации","icon":"well"},
	{"id":"lighting","name":"Освещение","icon":"torch"},
	{"id":"fortifications","name":"Укрепления","icon":"stone_wall"},
	{"id":"dungeons","name":"Подземелья","icon":"sarcophagus"},
	{"id":"nature","name":"Природа","icon":"boulder"},
	{"id":"magic","name":"Магия","icon":"portal"},
]
const CREATURE_CATEGORIES := [
	{"id":"heroes","name":"Герои"},
	{"id":"villagers","name":"Мирные жители"},
	{"id":"humanoids","name":"Гуманоиды"},
	{"id":"beasts","name":"Звери"},
	{"id":"undead","name":"Нежить"},
	{"id":"monsters","name":"Монстры"},
	{"id":"bosses","name":"Боссы"},
]
const TEAMS := ["ally","enemy","neutral"]
const CLASS_ASSET := {"warrior":"warrior","mage":"mage","rogue":"rogue","cleric":"cleric","ranger":"rogue","paladin":"warrior"}
const MAP_FILE := "user://world_maps/last_map.cfg"
const PREPARED_MAP_FILE := "user://world_maps/prepared_map.cfg"
const MAX_SPAWNS := 7

static func empty() -> Dictionary:
	return {"entities":{},"journal":[],"width":WIDTH,"height":HEIGHT,"fog":{},"quests":[],"spawns":{},"clock":480}

static func dimensions(state: Dictionary) -> Vector2i:
	return Vector2i(clampi(int(state.get("width",WIDTH)),MIN_MAP,MAX_MAP),clampi(int(state.get("height",HEIGHT)),MIN_MAP,MAX_MAP))

static func spawn_point(state: Dictionary,slot: int,cell: Vector2i) -> bool:
	if slot<1 or slot>MAX_SPAWNS:
		return false
	var points: Dictionary = state.get("spawns",{})
	if cell==Vector2i(-1,-1):
		points.erase(slot)
	else:
		if not valid_cell(cell,state) or not area_free(state,cell,Vector2i.ONE):
			return false
		for other in points:
			if int(other)!=slot and points[other]==cell:
				return false
		points[slot] = cell
	state["spawns"] = points
	return true

static func clean_spawns(state: Dictionary,raw: Variant) -> Dictionary:
	var points := {}
	if raw is Dictionary:
		for key in raw:
			if key is int and key>=1 and key<=MAX_SPAWNS and raw[key] is Vector2i and valid_cell(raw[key],state) and not points.values().has(raw[key]):
				points[key] = raw[key]
	return points

static func valid_cell(cell: Vector2i,state: Dictionary = {}) -> bool:
	var dims := dimensions(state)
	return cell.x >= 0 and cell.x < dims.x and cell.y >= 0 and cell.y < dims.y

# Fog is stored as a sparse dictionary of cell coordinates, compatible with
# Godot RPC and ConfigFile. Only the master may change this board layer.
static func fog_area(state: Dictionary,a: Vector2i,b: Vector2i,dark: bool) -> bool:
	var dims := dimensions(state)
	var lo := Vector2i(mini(a.x,b.x),mini(a.y,b.y)).clamp(Vector2i.ZERO,dims-Vector2i.ONE)
	var hi := Vector2i(maxi(a.x,b.x),maxi(a.y,b.y)).clamp(Vector2i.ZERO,dims-Vector2i.ONE)
	var fog: Dictionary = state.get("fog",{})
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var cell := Vector2i(x,y)
			if dark:
				fog[cell] = true
			else:
				fog.erase(cell)
	state["fog"] = fog
	return true

static func fogged(state: Dictionary,cell: Vector2i) -> bool:
	return state.get("fog",{}).has(cell)

# Personal vision for players; viewer 0 is the master overview.
# Fog remains painted on the map; leaving the radius hides it again.
const VISION_RADIUS := 3

static func obscured(state: Dictionary,cell: Vector2i,viewer: int = 0) -> bool:
	if not fogged(state,cell):
		return false
	for e in state.get("entities",{}).values():
		if not e.get("player",false) or e.get("hidden",false) or int(e.get("hp",0))<=0 or (viewer>0 and int(e.get("owner",0))!=viewer):
			continue
		var center := Vector2(e["cell"])+(Vector2(footprint(e))-Vector2.ONE)*0.5
		if center.distance_squared_to(Vector2(cell))<=float(VISION_RADIUS*VISION_RADIUS):
			return false
	return true

# Display positions can be interpolated during a walk. This lets cloud edges
# follow moving figures, while the host's snapshots use authoritative cells.
static func obscured_cells(state: Dictionary,positions: Dictionary = {},viewer: int = 0) -> Dictionary:
	var cells: Dictionary = state.get("fog",{}).duplicate()
	if cells.is_empty():
		return cells
	for id in state.get("entities",{}):
		var e: Dictionary = state["entities"][id]
		if not e.get("player",false) or e.get("hidden",false) or int(e.get("hp",0))<=0 or (viewer>0 and int(e.get("owner",0))!=viewer):
			continue
		var center := Vector2(positions.get(id,Vector2(e["cell"])))+(Vector2(footprint(e))-Vector2.ONE)*0.5
		var lo := Vector2i(floori(center.x)-VISION_RADIUS,floori(center.y)-VISION_RADIUS)
		var hi := Vector2i(ceili(center.x)+VISION_RADIUS,ceili(center.y)+VISION_RADIUS)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var cell := Vector2i(x,y)
				if center.distance_squared_to(Vector2(cell))<=float(VISION_RADIUS*VISION_RADIUS):
					cells.erase(cell)
	return cells

static func clean_fog(state: Dictionary,raw: Variant) -> Dictionary:
	var result := {}
	if raw is Dictionary:
		for key in raw:
			if key is Vector2i and valid_cell(key,state) and raw[key] == true:
				result[key] = true
	return result

static func default_footprint(asset: String) -> Vector2i:
	return LARGE_FOOTPRINTS.get(asset,Vector2i.ONE)

static func base_footprint(e: Dictionary) -> Vector2i:
	var value: Variant = e.get("footprint",default_footprint(str(e.get("asset",""))))
	if value is Vector2i:
		return Vector2i(clampi(value.x,1,MAX_FOOTPRINT),clampi(value.y,1,MAX_FOOTPRINT))
	return Vector2i.ONE

static func footprint(e: Dictionary) -> Vector2i:
	var result := base_footprint(e)
	if e.get("kind","") == "object" and posmod(roundi(float(e.get("rotation",0))/90.0),2) == 1:
		return Vector2i(result.y,result.x)
	return result

static func occupied_rect(e: Dictionary) -> Rect2i:
	return Rect2i(e.get("cell",Vector2i.ZERO),footprint(e))

static func area_free(state: Dictionary,cell: Vector2i,extent: Vector2i,except: String = "") -> bool:
	var dims := dimensions(state)
	var area := Rect2i(cell,extent)
	if extent.x < 1 or extent.y < 1 or cell.x < 0 or cell.y < 0 or area.end.x > dims.x or area.end.y > dims.y:
		return false
	for id in state["entities"]:
		if str(id) != except and occupied_rect(state["entities"][id]).intersects(area):
			return false
	return true

static func cell_free(state: Dictionary,cell: Vector2i,except: String = "") -> bool:
	return area_free(state,cell,Vector2i.ONE,except)

# Find a nearby free top-left cell (used for duplication and old-map migration).
static func nearest_free(state: Dictionary,origin: Vector2i,extent: Vector2i) -> Vector2i:
	var dims := dimensions(state)
	var start := Vector2i(clampi(origin.x,0,maxi(0,dims.x-extent.x)),clampi(origin.y,0,maxi(0,dims.y-extent.y)))
	if area_free(state,start,extent):
		return start
	for radius in range(1,maxi(dims.x,dims.y)+1):
		for dy in range(-radius,radius+1):
			for dx in range(-radius,radius+1):
				if maxi(absi(dx),absi(dy)) != radius:
					continue
				var candidate := start+Vector2i(dx,dy)
				if area_free(state,candidate,extent):
					return candidate
	return Vector2i(-1,-1)

# Resizing never deletes objects: reject sizes that would clip any footprint.
static func resize_map(state: Dictionary,width: int,height: int) -> bool:
	if width < MIN_MAP or width > MAX_MAP or height < MIN_MAP or height > MAX_MAP:
		return false
	for e in state["entities"].values():
		var rect := occupied_rect(e)
		if rect.position.x < 0 or rect.position.y < 0 or rect.end.x > width or rect.end.y > height:
			return false
	state["width"] = width
	state["height"] = height
	state["fog"] = clean_fog(state,state.get("fog",{}))
	state["spawns"] = clean_spawns(state,state.get("spawns",{}))
	return true

static func entity(asset: String, cell: Vector2i) -> Dictionary:
	if not CATALOG.has(asset) or cell.x < 0 or cell.y < 0 or cell.x >= MAX_MAP or cell.y >= MAX_MAP:
		return {}
	var definition: Dictionary = CATALOG[asset]
	var result := {"asset":asset,"kind":definition["kind"],"name":definition["name"],"cell":cell,"owner":0,"player":false,
		"hidden":false,"rotation":0,"facing":1,"footprint":default_footprint(asset),"scale":float(definition.get("scale",1.35)),"team":definition.get("team","neutral"),
		"hp":int(definition.get("hp",0)),"max_hp":int(definition.get("hp",0)),"ac":int(definition.get("ac",0))}
	if asset in Chest.ASSETS:
		result["chest"] = Chest.empty()
	return result

static func from_players(players: Dictionary) -> Dictionary:
	var state := empty()
	state["width"] = NEW_WIDTH
	state["height"] = NEW_HEIGHT
	var index := 0
	for peer_id in players:
		var player: Dictionary = players[peer_id]
		var profile: Dictionary = player.get("character",{})
		if int(peer_id) <= 1 or profile.is_empty():
			continue
		var cell := Vector2i(9+index%4,8+floori(float(index)/4.0))
		var e := entity(CLASS_ASSET.get(profile["class"],"warrior"),cell)
		e["name"] = profile["name"]
		e["class"] = profile["class"]
		e["xp"] = clampi(int(profile.get("xp",Progress.threshold(int(profile.get("level",1))))),0,Progress.MAX_XP)
		e["advance"] = Progress.advance(profile,Progress.level_for(e["xp"]))
		e["level"] = int(e["advance"]["level"])
		e["speed"] = int(profile.get("speed",30))
		e["loot"] = {}
		e["inventory"]=Inventory.from_profile(profile)
		e["inventory"]["layout"]=Items.layout(e["inventory"])
		e["dex_mod"] = floori((float(profile.get("attributes",{}).get("dexterity",10))-10.0)/2.0)
		e["int_mod"] = floori((float(profile.get("attributes",{}).get("intelligence",10))-10.0)/2.0)
		e["attributes"] = profile.get("attributes",{}).duplicate(true)
		e["owner"] = int(peer_id)
		e["player"] = true
		e["team"] = "ally"
		e["hp"] = int(profile["hp"])
		e["max_hp"] = int(profile["max_hp"])
		e["ac"] = int(profile["ac"])
		Magic.ensure(e)
		Rest.restore_resources(e,profile)
		state["entities"]["hero_%d" % int(peer_id)] = e
		index += 1
	# Initial scenery is fully editable, not baked into the background.
	for entry in [["house",Vector2i(5,5)],["table",Vector2i(12,5)],["chest",Vector2i(15,8)],["tree",Vector2i(18,4)],["well",Vector2i(19,10)],["barrel",Vector2i(8,7)]]:
		spawn(state,entry[0],entry[1])
	append_log(state,"Мастер открыл приключение.")
	return state

static func _insert(state: Dictionary,e: Dictionary) -> String:
	if state["entities"].size() >= MAX_ENTITIES or not area_free(state,e["cell"],footprint(e)):
		return ""
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	if id.is_empty() or state["entities"].has(id):
		return ""
	state["entities"][id] = e
	return id

static func spawn(state: Dictionary,asset: String,cell: Vector2i) -> String:
	var e := entity(asset,cell)
	return "" if e.is_empty() else _insert(state,e)

# Cardinal routes for exploration; no turn-based speed cap outside combat.
# The same algorithm is used for the player's preview and server validation.
static func player_route(state: Dictionary,id: String,goal: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var e: Dictionary = state["entities"].get(id,{})
	if e.is_empty() or not e.get("player",false) or int(e["hp"])<=0 or e.get("hidden",false):
		return result
	var start: Vector2i = e["cell"]
	var extent := footprint(e)
	var dims := dimensions(state)
	if start==goal or not valid_cell(goal,state):
		return result
	var blocked: Dictionary = {} # Fog is not a physical obstacle.
	for other in state["entities"]:
		if str(other)==id:
			continue
		var rect := occupied_rect(state["entities"][other])
		for y in range(rect.position.y,rect.end.y):
			for x in range(rect.position.x,rect.end.x):
				blocked[Vector2i(x,y)] = true
	if goal.x+extent.x>dims.x or goal.y+extent.y>dims.y:
		return result
	for y in range(goal.y,goal.y+extent.y):
		for x in range(goal.x,goal.x+extent.x):
			if blocked.has(Vector2i(x,y)):
				return result
	var frontier: Array[Vector2i] = [start]
	var previous := {start:start}
	var cursor := 0
	while cursor<frontier.size():
		var current := frontier[cursor]
		cursor += 1
		if current==goal:
			var at := goal
			while at!=start:
				result.push_front(at)
				at = previous[at]
				if result.size()>200:
					return []
			return result
		for delta in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
			var next: Vector2i = current+delta
			if previous.has(next) or next.x<0 or next.y<0 or next.x+extent.x>dims.x or next.y+extent.y>dims.y:
				continue
			var passable := true
			for y in range(next.y,next.y+extent.y):
				for x in range(next.x,next.x+extent.x):
					if blocked.has(Vector2i(x,y)):
						passable = false
			if passable:
				previous[next] = current
				frontier.append(next)
	return result

static func cell_distance(a: Dictionary,b: Dictionary) -> int:
	var ra := occupied_rect(a)
	var rb := occupied_rect(b)
	var dx := maxi(0,maxi(ra.position.x-rb.end.x+1,rb.position.x-ra.end.x+1))
	var dy := maxi(0,maxi(ra.position.y-rb.end.y+1,rb.position.y-ra.end.y+1))
	return maxi(dx,dy)

static func can_interact(state: Dictionary,actor: int,target: String,max_range: int = 1) -> bool:
	var hero: Dictionary = state["entities"].get("hero_%d" % actor,{})
	var e: Dictionary = state["entities"].get(target,{})
	return not hero.is_empty() and not e.is_empty() and int(hero.get("owner",0))==actor and int(hero.get("hp",0))>0 and target!="hero_%d"%actor and not e.get("hidden",false) and not obscured(state,e["cell"],actor) and not obscured(state,hero["cell"],actor) and cell_distance(hero,e)<=max_range

static func interaction(state: Dictionary,actor: int,target: String) -> bool:
	if not can_interact(state,actor,target):
		return false
	var hero: Dictionary = state["entities"]["hero_%d"%actor]
	var e: Dictionary = state["entities"][target]
	append_log(state,"%s хочет взаимодействовать: %s. Решение за мастером." % [hero["name"],e["name"]])
	return true

static func edit_dialogue(state: Dictionary,id: String,raw: Dictionary) -> bool:
	var e: Dictionary = state.get("entities",{}).get(id,{})
	if e.get("kind")!="creature" or e.get("player",false):
		return false
	var config := NPC.clean(raw)
	if not NPC.valid(config) or (raw.get("enabled",false) and not config["enabled"]):
		return false
	# Existing issued quests stay issued until a different graph is saved.
	var previous: Dictionary = e.get("dialogue",{})
	if previous.get("nodes",[])==config["nodes"]:
		config["issued"] = previous.get("issued",{}).duplicate(true)
	e["dialogue"] = config
	var sessions: Dictionary = state.get("npc_sessions",{})
	for actor in sessions.keys():
		if sessions[actor].get("target")==id:
			sessions.erase(actor)
	return true

static func npc_action(state: Dictionary,actor: int,id: String,op: String,value: String = "") -> Dictionary:
	var denied := {"ok":false,"message":"Разговор недоступен. Подойдите к NPC."}
	if actor>1 and op=="end":
		var old_sessions: Dictionary = state.get("npc_sessions",{})
		if old_sessions.get(actor,{}).get("target")==id:
			old_sessions.erase(actor)
		return {"ok":true,"ended":true}
	if actor<=1 or state.get("combat",{}).get("active",false) or not can_interact(state,actor,id):
		return denied
	var e: Dictionary = state["entities"][id]
	var cfg: Dictionary = e.get("dialogue",{})
	if not cfg.get("enabled",false):
		return denied
	var sessions: Dictionary = state.get("npc_sessions",{})
	var current: Dictionary = sessions.get(actor,{})
	if op=="start":
		current = {"target":id,"node":1,"player_line":"","reply":""}
	elif current.get("target")!=id or not int(current.get("node",0)) in range(1,NPC.MAX_NODES+1):
		return denied
	elif op=="choose":
		var node: Dictionary = cfg["nodes"][int(current["node"])-1]
		if not value.is_valid_int() or int(value)<0 or int(value)>=node["options"].size():
			return denied
		var option: Dictionary = node["options"][int(value)]
		current["player_line"] = option["text"]
		current["reply"] = ""
		current["node"] = int(option["next"])
		if current["node"]==0:
			sessions.erase(actor)
			return {"ok":true,"ended":true,"message":"Разговор завершён."}
	elif op=="say":
		if value.strip_edges().is_empty():
			return denied
		current["player_line"] = value.strip_edges().left(240)
		current["reply"] = ""
	elif op!="start":
		return denied
	sessions[actor] = current
	state["npc_sessions"] = sessions
	if op in ["start","choose"]:
		var number := int(current["node"])
		var n: Dictionary = cfg["nodes"][number-1]
		if not str(n["quest"]).is_empty() and not cfg["issued"].has(number):
			if quest_command(state,"add","",n["quest"],n["description"]):
				cfg["issued"][number] = true
	return npc_view(state,actor,id)

static func npc_view(state: Dictionary,actor: int,id: String) -> Dictionary:
	var current: Dictionary = state.get("npc_sessions",{}).get(actor,{})
	if current.get("target")!=id or not can_interact(state,actor,id) or state.get("combat",{}).get("active",false):
		return {"ok":false,"message":"Разговор завершён."}
	var e: Dictionary = state["entities"][id]
	var cfg: Dictionary = e.get("dialogue",{})
	var index := int(current.get("node",0))-1
	if not cfg.get("enabled",false) or index<0 or index>=cfg["nodes"].size():
		return {"ok":false,"message":"Разговор завершён."}
	var node: Dictionary = cfg["nodes"][index]
	var options: Array[String] = []
	for option in node["options"]:
		options.append(str(option["text"]))
	return {"ok":true,"name":e["name"],"text":node["text"],"options":options,"reply":current.get("reply",""),"player_line":current.get("player_line","")}

static func npc_reply(state: Dictionary,actor: int,id: String,reply: String) -> Dictionary:
	var result := npc_view(state,actor,id)
	if not result.get("ok",false) or reply.strip_edges().is_empty():
		return {"ok":false,"message":"Игрок уже закончил разговор."}
	state["npc_sessions"][actor]["reply"] = reply.strip_edges().left(480)
	return npc_view(state,actor,id)

static func chest_command(state: Dictionary,actor: int,id: String,op: String,args: Dictionary = {}) -> Dictionary:
	var denied := {"ok":false,"message":"Действие недоступно."}
	if state.get("combat",{}).get("active",false) or id.length()>96:
		return denied
	var e: Dictionary = state.get("entities",{}).get(id,{})
	if not e.get("asset","") in Chest.ASSETS:
		return denied
	var data: Dictionary = e.get("chest",Chest.empty())
	e["chest"] = data
	if actor==1:
		match op:
			"configure":
				if not args.get("locked") is bool or not args.get("dc") is int or int(args["dc"])<1 or int(args["dc"])>30:
					return denied
				data["locked"] = args["locked"]
				data["opened"] = false
				data["dc"] = args["dc"]
				data["attempted"] = {}
			"add":
				if not Chest.add(data["items"],args):
					return {"ok":false,"message":"Не удалось добавить: проверьте название, количество и свободные места."}
			"remove":
				if not args.get("item") is String or not data["items"].erase(args["item"]):
					return denied
			_:
				return denied
		return {"ok":true,"message":"Сундук обновлён."}
	if actor<=1 or not can_interact(state,actor,id):
		return {"ok":false,"message":"Подойдите к сундуку на соседнюю клетку."}
	var hero: Dictionary = state["entities"]["hero_%d"%actor]
	match op:
		"open":
			if data["locked"]:
				return {"ok":false,"message":"Замок закрыт. Попробуйте взломать."}
			if not data["opened"]:
				data["opened"] = true
				append_log(state,"%s открывает сундук."%hero["name"])
			return {"ok":true,"message":"Сундук открыт."}
		"pick":
			if not data["locked"] or data["attempted"].has(actor):
				return {"ok":false,"message":"Повторная попытка требует разрешения мастера."}
			data["attempted"][actor] = true
			var face := randi_range(1,20)
			var mod := int(hero.get("dex_mod",0))
			var dc := int(data["dc"])
			var passed := face+mod>=dc
			if passed:
				data["locked"] = false
				data["opened"] = true
			append_log(state,"%s: взлом %d %+d = %d / СЛ %d — %s."%[hero["name"],face,mod,face+mod,dc,"успех" if passed else "неудача"])
			return {"ok":true,"passed":passed,"face":face,"mod":mod,"dc":dc,"message":"Замок открыт!" if passed else "Замок не поддался."}
		"take":
			if not data["opened"] or data["locked"] or not args.get("item") is String or not data["items"].has(args["item"]):
				return denied
			var item: Dictionary = data["items"][args["item"]]
			var loot: Dictionary = hero.get("loot",{})
			if not Chest.add(loot,item,80):
				return {"ok":false,"message":"Нет места в сумке добычи."}
			hero["loot"] = loot
			if hero.has("inventory"): hero["inventory"]["layout"]=Items.layout(hero["inventory"],loot)
			data["items"].erase(args["item"])
			append_log(state,"%s забирает: %s × %d."%[hero["name"],item["name"],item["qty"]])
			return {"ok":true,"message":"Добыча получена: %s × %d."%[item["name"],item["qty"]]}
	return denied

static func roll_exploration(state: Dictionary,actor: int,sides: int,count: int,modifier: int) -> bool:
	var hero: Dictionary = state["entities"].get("hero_%d"%actor,{})
	if hero.is_empty() or int(hero.get("owner",0))!=actor or sides not in [4,6,8,10,12,20,100] or count<1 or count>10 or absi(modifier)>30:
		return false
	var batch:=DamageDice.roll(count,sides,modifier)
	var values: Array=batch["values"]
	var total:=int(batch["total"])
	var roll := {"id":Crypto.new().generate_random_bytes(8).hex_encode(),"actor":actor,"sides":sides,"count":count,"modifier":modifier,"values":values,"total":total,"name":hero["name"]}
	state["last_roll"] = roll
	var faces := PackedStringArray()
	for value in values:
		faces.append(str(value))
	append_log(state,"%s: %dd%d [%s] %+d = %d" % [hero["name"],count,sides,", ".join(faces),modifier,total])
	return true

# Only the host calls this mutator; quests are session data, not map scenery.
static func quest_command(state: Dictionary,op: String,id: String,title: String = "",description: String = "") -> bool:
	var list: Array = state.get("quests",[])
	if op=="add":
		title = title.strip_edges().replace("\n"," ").left(96)
		description = description.strip_edges().left(480)
		if title.is_empty() or list.size()>=32:
			return false
		list.append({"id":Crypto.new().generate_random_bytes(8).hex_encode(),"title":title,"description":description,"done":false})
		append_log(state,"Новое задание: "+title)
	else:
		var found := false
		for i in range(list.size()):
			var q: Dictionary = list[i]
			if q["id"]!=id:
				continue
			if op=="toggle":
				q["done"] = not q["done"]
				append_log(state,("Задание выполнено: " if q["done"] else "Задание снова активно: ")+q["title"])
			elif op=="delete":
				list.remove_at(i)
			else:
				return false
			found = true
			break
		if not found:
			return false
	state["quests"] = list
	return true

static func move(state: Dictionary, id: String, cell: Vector2i, actor: int) -> bool:
	if not state["entities"].has(id):
		return false
	var e: Dictionary = state["entities"][id]
	if not area_free(state,cell,footprint(e),id):
		return false
	if actor != 1 and (not e["player"] or int(e["owner"]) != actor or e["hidden"] or int(e["hp"]) <= 0):
		return false
	if e["cell"] == cell:
		return false
	if e.get("player",false) and actor!=1 and Rest.active(e): return false
	var old_cell: Vector2i = e["cell"]
	if actor != 1:
		var route := player_route(state,id,cell)
		if route.is_empty():
			return false
		e["route"] = route
		e["route_start"] = old_cell
	else:
		e.erase("route")
		e.erase("route_start")
	if e["kind"] == "creature" and cell.x != old_cell.x:
		e["facing"] = 1 if cell.x > old_cell.x else -1
	if e.get("player",false):
		if Rest.active(e): Rest.interrupt(state,e,"перемещение мастером")
		Rest.leave_recovery(e)
	e["cell"] = cell
	return true

static func remove(state: Dictionary, id: String) -> bool:
	if not state["entities"].has(id) or state["entities"][id]["player"]:
		return false
	return state["entities"].erase(id)

static func duplicate_entity(state: Dictionary,id: String) -> String:
	if not state["entities"].has(id) or state["entities"][id]["player"] or state["entities"].size() >= MAX_ENTITIES:
		return ""
	var previous: Dictionary = state["entities"][id]
	var origin: Vector2i = previous["cell"]
	var extent := footprint(previous)
	var cell := nearest_free(state,origin+Vector2i(extent.x,0),extent)
	if cell.x < 0:
		return ""
	var copy := previous.duplicate(true)
	copy["cell"] = cell
	if copy.has("chest"):
		copy["chest"]["attempted"] = {}
	if copy.has("dialogue"):
		copy["dialogue"]["issued"] = {}
	return _insert(state,copy)

# Changes are transactional: geometry changes cannot overlap neighbouring objects.
static func update(state: Dictionary, id: String, changes: Dictionary) -> bool:
	if not state["entities"].has(id):
		return false
	var e: Dictionary = state["entities"][id].duplicate(true)
	for key in changes:
		var value: Variant = changes[key]
		match key:
			"name":
				if value is String and not value.strip_edges().is_empty():
					e[key] = value.strip_edges().left(40)
			"hidden":
				# Player characters remain visible to their owners.
				if value is bool and not e["player"]:
					e[key] = value
			"facing":
				if value is int and value in [-1,1] and e["kind"] in ["creature","object"]:
					e[key] = value
			"footprint":
				if value is Vector2i and value.x >= 1 and value.y >= 1 and value.x <= MAX_FOOTPRINT and value.y <= MAX_FOOTPRINT:
					e[key] = value
				else:
					return false
			"rotation":
				if value is int and e["kind"] == "object":
					e[key] = posmod(value,360)
			"scale":
				if (value is float or value is int) and is_finite(float(value)):
					e[key] = clampf(float(value),0.5,4.0)
			"team":
				if value is String and TEAMS.has(value) and not e["player"] and e["kind"] == "creature":
					e[key] = value
			"hp":
				if value is int and e["kind"] == "creature":
					e[key] = clampi(value,0,int(e["max_hp"]))
			"max_hp":
				if value is int and e["kind"] == "creature":
					e[key] = clampi(value,1,9999)
					e["hp"] = mini(int(e["hp"]),int(e["max_hp"]))
			"ac":
				if value is int and e["kind"] == "creature":
					e[key] = clampi(value,0,100)
	if not area_free(state,e["cell"],footprint(e),id):
		return false
	if e.get("player",false) and int(e["hp"])<int(state["entities"][id]["hp"]): Rest.interrupt(state,e,"получен урон")
	state["entities"][id] = e
	return true

static func append_log(state: Dictionary, text: String) -> void:
	var line := text.strip_edges().replace("\n"," ").left(300)
	if line.is_empty():
		return
	state["journal"].append(line)
	while state["journal"].size() > 40:
		state["journal"].pop_front()

static func visible_state(state: Dictionary, master: bool, viewer: int = 0) -> Dictionary:
	var result := empty()
	result["clock"]=Rest.clock(state)
	if master:
		result["spawns"] = state.get("spawns",{}).duplicate()
	result["width"] = dimensions(state).x
	result["height"] = dimensions(state).y
	result["fog"] = state.get("fog",{}).duplicate()
	result["quests"] = state.get("quests",[]).duplicate(true)
	result["party"] = {}
	if state.has("last_roll"):
		result["last_roll"] = state["last_roll"].duplicate(true)
	for id in state["entities"]:
		var e: Dictionary = state["entities"][id]
		var encounter: Dictionary = state.get("combat",{})
		var in_battle: bool = bool(encounter.get("active",false)) and encounter.get("fighters",{}).has(id)
		# The party sidebar receives stats, never a hidden ally's location or route.
		if e.get("player",false):
			var member := {}
			for key in ["name","owner","asset","hp","max_hp","class","level","xp","ac","player","offline"]:
				if e.has(key):
					member[key] = e[key]
			result["party"][id] = member
		var own: bool = e.get("player",false) and (viewer==0 or int(e.get("owner",0))==viewer)
		if master or own or (not e["hidden"] and (not obscured(state,e["cell"],viewer) or in_battle)):
			var entity_copy := e.duplicate(true)
			if not master:
				if e.has("dialogue"):
					entity_copy["has_dialogue"] = bool(e["dialogue"].get("enabled",false))
					entity_copy.erase("dialogue")
				if e.get("asset","") in Chest.ASSETS:
					entity_copy["chest"] = Chest.view(e.get("chest",Chest.empty()),viewer,viewer>1 and can_interact(state,viewer,id))
				if e.get("player",false) and int(e.get("owner",0))!=viewer:
					entity_copy.erase("loot")
					entity_copy.erase("inventory")
			result["entities"][id] = entity_copy
	result["journal"] = state["journal"].duplicate()
	if state.has("combat"):
		result["combat"] = state["combat"].duplicate(true)
	return result

static func save_map(state: Dictionary,path: String = MAP_FILE) -> Error:
	if path==PREPARED_MAP_FILE:
		for point in state.get("spawns",{}).values():
			if not area_free(state,point,Vector2i.ONE):
				return ERR_INVALID_DATA
	var folder := ProjectSettings.globalize_path("user://world_maps")
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error != OK and error != ERR_ALREADY_EXISTS:
		return error
	var entities: Array[Dictionary] = []
	for id in state["entities"]:
		var e: Dictionary = state["entities"][id]
		if not e["player"]:
			entities.append(e.duplicate(true))
	var config := ConfigFile.new()
	config.set_value("map","version",4)
	config.set_value("map","spawns",state.get("spawns",{}))
	config.set_value("map","fog",state.get("fog",{}))
	config.set_value("map","width",dimensions(state).x)
	config.set_value("map","height",dimensions(state).y)
	config.set_value("map","entities",entities)
	error = config.save(path+".tmp")
	if error != OK:
		return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))

static func load_map(state: Dictionary,path: String = MAP_FILE,spawn_heroes: bool = false) -> bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return false
	var length := file.get_length()
	file.close()
	if length > 5*1024*1024:
		return false
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return false
	var version: Variant = config.get_value("map","version",0)
	if version not in [1,2,3,4]:
		return false
	var raw: Variant = config.get_value("map","entities",[])
	if not raw is Array or raw.size() > MAX_ENTITIES:
		return false
	var width: Variant = config.get_value("map","width",WIDTH)
	var height: Variant = config.get_value("map","height",HEIGHT)
	if not width is int or not height is int or width < MIN_MAP or width > MAX_MAP or height < MIN_MAP or height > MAX_MAP:
		return false
	var next := empty()
	next["width"] = width
	next["height"] = height
	next["journal"] = state["journal"].duplicate()
	for id in state["entities"]:
		if state["entities"][id]["player"] and not spawn_heroes:
			var hero: Dictionary = state["entities"][id].duplicate(true)
			var cell := nearest_free(next,hero["cell"],footprint(hero))
			if cell.x < 0:
				return false
			hero["cell"] = cell
			next["entities"][id] = hero
	for value in raw:
		if not value is Dictionary or not value.get("asset") is String or not value.get("cell") is Vector2i or not CATALOG.has(value["asset"]):
			return false
		var cell: Vector2i = value["cell"]
		if not valid_cell(cell,next):
			return false
		var e := entity(value["asset"],cell)
		if e.is_empty():
			return false
		if e.has("chest"):
			e["chest"] = Chest.clean(value.get("chest",{}))
		if e["kind"]=="creature" and value.has("dialogue"):
			var dialogue := NPC.clean(value["dialogue"])
			if NPC.valid(dialogue):
				e["dialogue"] = dialogue
		var raw_size: Variant = value.get("footprint",default_footprint(value["asset"]))
		if not raw_size is Vector2i or raw_size.x < 1 or raw_size.y < 1 or raw_size.x > MAX_FOOTPRINT or raw_size.y > MAX_FOOTPRINT:
			return false
		e["footprint"] = raw_size
		if e["kind"] == "object" and value.get("rotation",0) is int:
			e["rotation"] = posmod(value.get("rotation",0),360)
		# Legacy layouts/occupied hero cells can require moving a larger new footprint.
		cell = nearest_free(next,cell,footprint(e))
		if cell.x < 0:
			return false
		e["cell"] = cell
		var id := _insert(next,e)
		if id.is_empty():
			return false
		if not update(next,id,{"name":value.get("name",""),"hidden":value.get("hidden",false),"rotation":e["rotation"],"facing":value.get("facing",1),"scale":value.get("scale",e["scale"]),"team":value.get("team","neutral"),"max_hp":value.get("max_hp",1),"ac":value.get("ac",0),"hp":value.get("hp",0)}):
			return false
	next["spawns"] = clean_spawns(next,config.get_value("map","spawns",{}))
	if spawn_heroes:
		var heroes: Array = []
		for id in state["entities"]:
			if state["entities"][id]["player"]:
				heroes.append(id)
		# Place explicitly marked heroes first, so default locations cannot steal slots.
		for pass_index in [0,1]:
			for i in range(heroes.size()):
				var marked: bool = next["spawns"].has(i+1)
				if marked!=(pass_index==0):
					continue
				var id: String = heroes[i]
				var hero: Dictionary = state["entities"][id].duplicate(true)
				var origin: Vector2i = next["spawns"].get(i+1,Vector2i(9+i%4,8+floori(float(i)/4.0)))
				var chosen := origin if marked and area_free(next,origin,footprint(hero)) else (Vector2i(-1,-1) if marked else nearest_free(next,origin,footprint(hero)))
				if chosen.x<0:
					return false
				hero["cell"] = chosen
				hero.erase("route")
				hero.erase("route_start")
				next["entities"][id] = hero
	state["entities"] = next["entities"]
	state["npc_sessions"] = {}
	state["spawns"] = next["spawns"]
	state["width"] = width
	state["height"] = height
	state["fog"] = clean_fog(state,config.get_value("map","fog",{}))
	return true


# Only called by the host or offline master. Per-hero amount; "all" awards each member.
static func award_xp(state: Dictionary,id: String,amount: int) -> bool:
	if amount<1 or amount>1000000 or state.get("combat",{}).get("active",false): return false
	var changed:=false
	for key in state.get("entities",{}):
		var e: Dictionary=state["entities"][key]
		if not e.get("player",false) or (key!=id and id!="all"): continue
		var old:=int(e.get("xp",Progress.threshold(int(e.get("level",1)))))
		var previous_level:=int(e.get("level",1))
		var total:=mini(Progress.MAX_XP,old+amount)
		if total==old: continue
		e["xp"]=total
		var note: String="%s получил +%d XP."%[e["name"],total-old]
		if Progress.level_for(total)>previous_level: note+=" Доступно повышение уровня!"
		append_log(state,note)
		changed=true
	return changed


static func level_up(state: Dictionary,actor: int,op: String,args: Dictionary) -> bool:
	if actor<=1 or state.get("combat",{}).get("active",false): return false
	var e: Dictionary=state.get("entities",{}).get("hero_%d"%actor,{})
	if int(e.get("owner",0))!=actor or Rest.active(e): return false
	if not Advancement.apply(e,op,args): return false
	if op=="confirm": append_log(state,"%s достиг уровня %d!"%[e["name"],e["level"]])
	return true


static func inventory_command(state: Dictionary,actor: int,op: String,args: Dictionary) -> Dictionary:
	if actor<=1 or state.get("combat",{}).get("active",false) or args.size()>3:
		return {"ok":false,"message":"Снаряжение можно менять вне боя."}
	var hero: Dictionary=state.get("entities",{}).get("hero_%d"%actor,{})
	if int(hero.get("owner",0))!=actor: return {"ok":false,"message":"Это не ваш персонаж."}
	var result:=Items.action(hero,op,args)
	if result.get("ok",false) and op=="use": append_log(state,"%s: %s"%[hero["name"],result["message"]])
	return result
