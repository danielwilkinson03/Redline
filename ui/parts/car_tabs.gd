class_name CarTabs
extends HBoxContainer
## Switches between the player's two cars. put() updates the words in place, so
## a live race never rebuilds a button while a thumb is on it.
## cars: [{car_id, name, color, big, note, tire?}]

signal picked(car_id: String)

var chosen := ""
var _cars: Array = []
var _parts := {}


static func make(cars: Array, current: String) -> CarTabs:
	var t := CarTabs.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_constant_override("separation", 16)
	t._cars = cars
	t.chosen = current
	t._build()
	return t


func put(cars: Array) -> void:
	if cars.size() != _cars.size():
		_cars = cars
		_build()
		return
	_cars = cars
	for car: Dictionary in cars:
		_write(car)


func choose(car_id: String) -> void:
	if car_id != chosen:
		chosen = car_id
		_build.call_deferred()


func _build() -> void:
	Ui.clear(self)
	_parts.clear()
	for car: Dictionary in _cars:
		var on: bool = car.car_id == chosen
		var ribbon := ColorRect.new()
		ribbon.color = Look.col(car.get("color"))
		ribbon.custom_minimum_size.x = 16
		ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var driver := Ui.text("", "strong")
		driver.autowrap_mode = TextServer.AUTOWRAP_OFF
		driver.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var note := Ui.text("", "small", Look.CREAM if on else Look.MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_OFF
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var big := Ui.text("", "head", Look.CREAM, false)
		var inside := Ui.row([ribbon, Ui.col([driver, note], 0), big], 24)
		var tap := Tap.make(inside, "chosen" if on else "plain", car.name)
		tap.custom_minimum_size.x = 10
		tap.tapped.connect(func() -> void:
			if car.car_id != chosen:
				choose(car.car_id)
				picked.emit(car.car_id))
		add_child(tap)
		_parts[car.car_id] = [driver, note, big]
		_write(car)


func _write(car: Dictionary) -> void:
	if not _parts.has(car.car_id):
		return
	var p: Array = _parts[car.car_id]
	p[0].text = car.name
	p[1].text = car.get("note", "")
	p[1].visible = p[1].text != ""
	p[2].text = car.get("big", "")
	p[2].visible = p[2].text != ""
