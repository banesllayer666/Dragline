class_name SafeFile
extends RefCounted
## Saves that survive a crash: the new text is written beside the old file, then takes its place.


static func write(path: String, text: String) -> Error:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(path):
		var err := DirAccess.remove_absolute(path)
		if err != OK:
			return err
	return DirAccess.rename_absolute(path + ".tmp", path)


## Whether there is a save at `path`; a crash between the two steps of write() is put right first.
static func exists(path: String) -> bool:
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".tmp"):
		DirAccess.rename_absolute(path + ".tmp", path)
	return FileAccess.file_exists(path)
