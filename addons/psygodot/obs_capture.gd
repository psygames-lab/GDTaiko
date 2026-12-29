extends CanvasLayer
## Optional real-time A/V companion. The runtime owns the event clock.
var folder := ""
var state := ""
var problem := ""
var worker := -1
var runtime: Node
var bars := HBoxContainer.new()
var beep := AudioStreamPlayer.new()

func _ready() -> void:
	layer = 120
	add_child(bars)
	bars.add_theme_constant_override("separation", 0)
	bars.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for color in [Color.MAGENTA, Color.LIME, Color.MAGENTA]:
		var bar := ColorRect.new()
		bar.color = color
		bar.custom_minimum_size = Vector2(36, 30)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(bar)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.hide()
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 48000
	var samples := PackedByteArray()
	samples.resize(4800 * 2)
	for i in 4800:
		samples.encode_s16(i * 2, roundi(4500 * sin(TAU * 1000 * i / 48000.0) * minf(1, mini(i, 4799-i) / 120.0)))
	tone.data = samples
	beep.stream = tone
	add_child(beep)

func _flag(name: String) -> void:
	var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
	if file:
		file.store_string("1")

func start(owner_runtime: Node, context: Dictionary) -> bool:
	runtime = owner_runtime
	folder = ProjectSettings.globalize_path(context.output_dir)
	state = "starting"
	var script := OS.get_environment("PSYGODOT_CAPTURE_HELPER")
	if script.is_empty():
		script = ProjectSettings.globalize_path("res://addons/psygodot/capture/record.py")
		if OS.has_feature("template"):
			script = OS.get_executable_path().get_base_dir().path_join("capture/record.py")
	var python := OS.get_environment("PSYGODOT_PYTHON")
	if python.is_empty():
		python = "py" if OS.get_name() == "Windows" else "python3"
	worker = OS.create_process(python, [script, folder, context.session_id, str(OS.get_process_id())])
	var deadline := Time.get_ticks_msec() + 30000
	while worker > 0 and not FileAccess.file_exists(folder.path_join("capture.ready")):
		if not OS.is_process_running(worker) or Time.get_ticks_msec() >= deadline:
			break
		await get_tree().create_timer(0.05).timeout
	if not FileAccess.file_exists(folder.path_join("capture.ready")):
		_flag("capture.stop")
		problem = "OBS 无法开始录制，请检查 OBS 连接和 Python 依赖。"
		if FileAccess.file_exists(folder.path_join("media.json")):
			var report = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("media.json")))
			if report is Dictionary:
				problem += " " + str(report.get("error", ""))
		state = "failed"
		return false
	# Windows per-application loopback can take several seconds to attach.
	await get_tree().create_timer(3.5).timeout
	await marker("start")
	state = "recording"
	return true

func marker(label: String) -> void:
	bars.show()
	beep.play()
	var code := 241 if label == "start" else (242 if label == "end" else 243)
	var row: Dictionary = runtime.log_event("media", "sync_pulse", {"label":label, "code":code})
	runtime.send_trigger(row, code)
	await get_tree().create_timer(0.20).timeout
	bars.hide()
	await get_tree().create_timer(0.20).timeout

func finish() -> void:
	if state != "recording":
		return
	state = "stopping"
	await marker("end")
	_flag("capture.stop")
	# Release OBS before the next game starts. Offline analysis can overlap.
	var deadline := Time.get_ticks_msec() + 15000
	while not FileAccess.file_exists(folder.path_join("capture.stopped")) and OS.is_process_running(worker) and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(0.05).timeout
	state = "closed"

func _exit_tree() -> void:
	if state in ["starting", "recording", "stopping"]:
		_flag("capture.stop")
