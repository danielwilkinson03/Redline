extends UiScreen
## How much the public likes the team, and what fans, the press and sponsors have been saying.


func build() -> void:
	header("Popularity")
	fixed(SeasonPage.subtitle(data.subtitle))
	var p := page(28)
	p.add_child(Dial.make(data.value, data.badge))
	var rank := Ui.text(data.rank, "strong")
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(rank)
	p.add_child(Ui.text("Popular teams get bigger offers from sponsors, and drivers ask them for less. Beat what people expect of you and more of them will like you.", "body", Look.MUTED))
	p.add_child(SeasonPage.band("What people are saying"))
	if data.posts.is_empty():
		p.add_child(Ui.text("Nobody has said anything yet. They will after your first race.", "body", Look.MUTED))
	for post: Dictionary in data.posts:
		p.add_child(Letter.make(post, Ui.text("Likes you more" if post.good else "Likes you less", "small", Look.GAIN if post.good else Look.LIMIT)))


## The badge inside a ring that fills with popularity, and the number below.
class Dial:
	extends Control

	var value := 0

	static func make(percent: int, badge: Dictionary) -> Dial:
		var d := Dial.new()
		d.value = percent
		d.custom_minimum_size.y = 480
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var words := Ui.col([TeamBadge.make(badge, Look.accent, 220), Ui.text("%d%%" % percent, "title")], 0)
		(words.get_child(1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		d.add_child(words)
		return d

	func _draw() -> void:
		var from := deg_to_rad(130.0)
		var to := deg_to_rad(410.0)
		draw_arc(size / 2.0, 220.0, from, to, 96, Look.LINE, 20.0, true)
		if value > 0:
			draw_arc(size / 2.0, 220.0, from, lerpf(from, to, value / 100.0), 96, Look.lit(Look.accent), 20.0, true)
