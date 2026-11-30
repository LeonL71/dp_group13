## Writes recorded telemetry to a CSV file.
##
## The recorder produces the text (`TelemetryRecorder.to_csv()`); this class only
## puts it on disk, so the simulation itself performs no file I/O.
class_name TelemetryExporter
extends RefCounted


## Writes `csv` to `<directory>/<file_name>.csv`. Returns the path, or an empty
## string when the file could not be written.
static func write_csv(csv: String, file_name: String = "telemetry", directory: String = ProgramStore.DEFAULT_DIRECTORY) -> String:
	if not ProgramStore.ensure_directory(directory):
		return ""
	var path := directory.path_join(file_name + ".csv")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(csv)
	file.close()
	return path
