extends RefCounted
class_name SongEntry

const SongCourse := preload("res://scripts/song/song_course.gd")

var title: String = ""
var subtitle: String = ""
var genre: String = ""
var maker: String = ""
var folder_path: String = ""
var preview_audio_path: String = ""
var preview_start_sec: float = 0.0
var gogo_preview_sec: float = 0.0
var cover_path: String = ""
var courses: Array[SongCourse] = []


func preview_position(duration: float) -> float:
	if preview_start_sec > 0.0 and preview_start_sec < duration:
		return preview_start_sec
	if gogo_preview_sec > 0.0 and gogo_preview_sec <= duration - 12.0:
		return gogo_preview_sec
	return clampf(duration * 0.35, 0.0, maxf(0.0, duration - 12.0))


func best_course(course_name: String) -> SongCourse:
	for course in courses:
		if course.course.to_lower() == course_name.to_lower():
			return course
	return null
