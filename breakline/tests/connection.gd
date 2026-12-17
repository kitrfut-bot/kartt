extends Node

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("FAIL: ", label)
		failures += 1
	else:
		print("PASS: ", label)

func _ready() -> void:
	Net.set_process(false)
	Net.connect_to("https://" + Net.RACING_HOST + "/", 443)
	check(not Net.connecting and not Net.online, "racing service is not a game destination")
	Net.connect_to("https://localhost/", 28772)
	var deadline: int = Net._wake_until
	check(Net.host == "wss://localhost" and Net.connecting, "Render URL normalization")
	check(deadline - Time.get_ticks_msec() > 89000, "90-second initial wake budget")
	Net._disconnected()
	check(Net.connecting and Net._retry_at > 0, "retry an early cold-start refusal")
	Net._retry_at = 1
	Net._process(0)
	check(Net._wake_until == deadline and Net._deadline == deadline, "retries cannot extend wake budget")
	Net._wake_until = 1
	Net._deadline = 1
	Net._process(0)
	check(not Net.online and not Net.connecting and Net._retry_at == 0, "clear pending connection on expiry")
	get_tree().quit(1 if failures else 0)
