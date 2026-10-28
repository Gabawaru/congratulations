extends RefCounted
# Smoke tests: the project boots with its autoloads.


func test_catalog_autoload_exists() -> String:
	if Engine.get_main_loop().root.has_node("Catalog"):
		return ""
	return "autoload Catalog is missing"
