class_name SafeFile
extends RefCounted
## Saves that survive a crash or a full disk: the new text is written and checked beside the old file, and only
## then takes its place.

## Tests: at most this many characters reach the disk (-1 = all).
static var test_limit := -1


static func write(path: String, text: String) -> Error:
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text if test_limit < 0 else text.left(test_limit))
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK or FileAccess.get_file_as_string(tmp) != text:
		DirAccess.remove_absolute(tmp)
		return err if err != OK else ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		err = DirAccess.rename_absolute(path, bak)
		if err != OK:
			return err
	err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		DirAccess.rename_absolute(bak, path)
		return err
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	return OK


## Whether there is a save at `path`; a crash inside write() is put right first.
static func exists(path: String) -> bool:
	if not FileAccess.file_exists(path):
		for e in [".tmp", ".bak"]:
			if FileAccess.file_exists(path + e):
				DirAccess.rename_absolute(path + e, path)
				break
	if FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")
	return FileAccess.file_exists(path)
