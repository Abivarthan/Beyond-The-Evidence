extends Control
## Lightweight Breaking News Broadcast UI shown after solving a case or inspecting a town TV.
## Uses placeholder suspect portrait banner and case_data localized templates with {arrested} & {victim}.

signal news_closed()

@onready var ticker_label: Label = $CenterBox/NewsPanel/Margin/VBox/TickerBanner/TickerLabel
@onready var portrait_tex: TextureRect = $CenterBox/NewsPanel/Margin/VBox/BodyRow/PortraitPanel/PortraitVBox/PortraitTexture
@onready var portrait_badge: Label = $CenterBox/NewsPanel/Margin/VBox/BodyRow/PortraitPanel/PortraitVBox/PortraitLabel
@onready var headline_label: Label = $CenterBox/NewsPanel/Margin/VBox/BodyRow/TextVBox/HeadlineLabel
@onready var body_label: Label = $CenterBox/NewsPanel/Margin/VBox/BodyRow/TextVBox/BodyLabel
@onready var footer_label: Label = $CenterBox/NewsPanel/Margin/VBox/FooterLabel
@onready var close_btn: Button = $CenterBox/NewsPanel/Margin/VBox/BtnRow/CloseButton

var _news_data: Dictionary = {}


func _ready() -> void:
	visible = false
	close_btn.pressed.connect(close_news)
	LocalizationManager.language_changed.connect(func(_l):
		if visible:
			_refresh_texts()
	)


func open_news(news_payload: Dictionary) -> void:
	_news_data = news_payload.duplicate(true)
	visible = true
	_refresh_texts()


func close_news() -> void:
	if not visible:
		return
	visible = false
	news_closed.emit()


func _refresh_texts() -> void:
	ticker_label.text = tr("NEWS_TICKER_BANNER")
	close_btn.text = tr("UI_CLOSE")

	var arrested_key: String = str(_news_data.get("arrested_name_key", ""))
	var victim_key: String = str(_news_data.get("victim_name_key", ""))
	var arrested_name: String = tr(arrested_key) if not arrested_key.is_empty() else str(_news_data.get("arrested_fallback", ""))
	var victim_name: String = tr(victim_key) if not victim_key.is_empty() else str(_news_data.get("victim_fallback", ""))

	portrait_badge.text = "[%s]\n%s" % [tr("NEWS_ARRESTED_TAG"), arrested_name]
	if portrait_tex:
		var p_path: String = CharacterRigHelper.get_portrait_path(arrested_key + " " + arrested_name)
		portrait_tex.texture = ResourceLoader.load(p_path) as Texture2D if ResourceLoader.exists(p_path) else null
		portrait_tex.visible = portrait_tex.texture != null

	var headline_key: String = str(_news_data.get("headline_key", "C001_NEWS_HEADLINE"))
	var body_key: String = str(_news_data.get("body_key", "C001_NEWS_BODY"))

	headline_label.text = tr(headline_key).replace("{arrested}", arrested_name).replace("{victim}", victim_name)
	body_label.text = tr(body_key).replace("{arrested}", arrested_name).replace("{victim}", victim_name)
	footer_label.text = tr("NEWS_CHANNEL_FOOTER")
