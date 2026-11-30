extends Button
## Карточка сундука. Перетаскивание рисует сам сундук (призрак под мышью),
## здесь только данные предмета.

var item_id := ""
var from_left := true
var amount := 1
var title_text := ""
var slot_index := -1
var chest: Node
