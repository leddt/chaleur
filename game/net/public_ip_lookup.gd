extends HTTPRequest
## Looks up this machine's public IPv4 (api.ipify.org, https then http).
## A child of the Net node; only used when hosting directly.

const IpHints := preload("res://net/ip_hints.gd")

## The lookup ended: [param ip] is "" when it failed.
signal found(ip: String)

var _fallback := false


func _ready() -> void:
	timeout = 5.0
	request_completed.connect(_on_completed)


func start() -> void:
	cancel_request()
	_fallback = false
	if request(IpHints.PUBLIC_IP_URL) != OK:
		_fallback = true
		if request(IpHints.PUBLIC_IP_URL_FALLBACK) != OK:
			found.emit("")


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var ip := IpHints.parse_public_ip(result, code, body)
	if ip == "" and not _fallback:
		_fallback = true
		if request(IpHints.PUBLIC_IP_URL_FALLBACK) == OK:
			return
	found.emit(ip)
