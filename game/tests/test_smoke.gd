extends RefCounted
# Smoke tests: the project boots with its autoloads.


func test_catalog_autoload_exists() -> String:
	if Engine.get_main_loop().root.has_node("Catalog"):
		return ""
	return "autoload Catalog is missing"


# Intel UHD 630: Forward+ ran the restaurant at 32-38 FPS, Compatibility at a steady 60.
func test_project_uses_compatibility_renderer() -> String:
	var method: String = ProjectSettings.get_setting("rendering/renderer/rendering_method")
	return "" if method == "gl_compatibility" else "renderer should be gl_compatibility, is %s" % method
