class_name Web
extends RefCounted
## The game in a browser: what is different there. The page that shows it is web/shell.html.

## Where the page's own server passes the friends server on, next to the game's folder.
const FRIENDS_PATH := "/redline/net"


static func on() -> bool:
	return OS.has_feature("web")


## The friends server behind the page the game runs on. ("https:", "my.server:8443") -> "wss://my.server:8443/redline/net"
static func friends_url(protocol: String, host: String) -> String:
	return ("wss://" if protocol == "https:" else "ws://") + host + FRIENDS_PATH if host != "" else ""


static func friends_address() -> String:
	if not on():
		return ""
	return friends_url(str(JavaScriptBridge.eval("window.location.protocol", true)), str(JavaScriptBridge.eval("window.location.host", true)))
